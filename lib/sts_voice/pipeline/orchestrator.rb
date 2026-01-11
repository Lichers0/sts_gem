# lib/sts_voice/pipeline/orchestrator.rb
module StsVoice
  module Pipeline
    class Orchestrator
      attr_reader :session, :state_machine, :broadcaster, :current_response

      def initialize(session:, broadcaster:)
        @session = session
        @state_machine = session.state_machine
        @broadcaster = broadcaster
        @cancelled = false
        @current_response = ""
        @sentences = []
        @pending_transcript = nil
        @interrupted_during_processing = false

        @stt = StsVoice.config.stt_provider.new
        @llm = StsVoice.config.llm_provider.new
        @tts = StsVoice.config.tts_provider.new

        @barge_in_handler = BargeInHandler.new(
          session: session,
          orchestrator: self,
          broadcaster: broadcaster
        )

        setup_callbacks
      end

      def process_audio_chunk(chunk)
        Rails.logger.info "[Orchestrator] process_audio_chunk, state: #{state_machine.state}, chunk size: #{chunk.bytesize}"

        if state_machine.listening?
          @stt_handle ||= @stt.start_stream(language: session.language)
          @stt.push_audio(@stt_handle, chunk)
          Rails.logger.info "[Orchestrator] Pushed audio chunk to STT"
        elsif state_machine.processing? || state_machine.speaking?
          handle_interrupt_audio(chunk)
        else
          Rails.logger.warn "[Orchestrator] Ignoring chunk - unexpected state (state: #{state_machine.state})"
        end
      end

      def finalize_speech
        Rails.logger.info "[Orchestrator] finalize_speech called, stt_handle: #{@stt_handle.present?}"
        unless @stt_handle
          Rails.logger.warn "[Orchestrator] No STT handle, returning early"
          return
        end

        Rails.logger.info "[Orchestrator] Calling STT finalize..."
        transcript = @stt.finalize(@stt_handle)
        @stt_handle = nil

        Rails.logger.info "[Orchestrator] Transcript: '#{transcript}'"
        if transcript.strip.empty?
          Rails.logger.warn "[Orchestrator] Empty transcript, returning"
          return
        end

        # Check if we need to merge with pending transcript
        if @pending_transcript.present?
          transcript = "#{@pending_transcript} #{transcript}"
          @pending_transcript = nil
          Rails.logger.info "[Orchestrator] Merged with pending, final: '#{transcript}'"
        end

        broadcaster.call(:user_message, { text: transcript })
        session.add_message(role: :user, content: transcript)

        state_machine.trigger(:end_of_speech)
        generate_response
      end

      def barge_in!
        @barge_in_handler.interrupt!
      end

      def interrupt_for_new_question!
        Rails.logger.info "[Orchestrator] interrupt_for_new_question!, state: #{state_machine.state}"

        if state_machine.processing?
          # Save pending transcript to merge with new question
          last_user_msg = session.last_user_message
          if last_user_msg
            @pending_transcript = last_user_msg[:content]
            # Remove the pending message from history (will be re-added merged)
            session.remove_last_user_message!
            Rails.logger.info "[Orchestrator] Saved pending transcript: '#{@pending_transcript}'"
          end
          @interrupted_during_processing = true
        end

        cancel_all!
        @llm.cancel!
        state_machine.trigger(:barge_in)

        broadcaster.call(:generation_stopped, {
          interrupted: true,
          during_processing: @interrupted_during_processing
        })

        @interrupted_during_processing = false
      end

      def cancel_all!
        @cancelled = true
        @tts.cancel!
      end

      private

      def handle_interrupt_audio(chunk)
        Rails.logger.info "[Orchestrator] handle_interrupt_audio during #{state_machine.state}"

        # First chunk triggers interrupt
        unless @stt_handle
          interrupt_for_new_question!
          @stt_handle = @stt.start_stream(language: session.language)
        end

        @stt.push_audio(@stt_handle, chunk)
        Rails.logger.info "[Orchestrator] Pushed interrupt audio chunk to STT"
      end

      def setup_callbacks
        @stt.on_partial do |text|
          broadcaster.call(:transcript_partial, { text: text })
        end
      end

      def generate_response
        @cancelled = false
        @current_response = ""
        @sentences = []

        collect_full_response

        session.add_message(role: :assistant, content: @current_response)
        broadcaster.call(:assistant_message, { text: @current_response })

        speak_response

        state_machine.trigger(:audio_ended) unless @cancelled
      end

      def collect_full_response
        sentence_buffer = ""

        messages = build_messages_with_context

        @llm.stream_completion(
          messages: messages,
          on_chunk: ->(chunk) {
            return if @cancelled

            @current_response += chunk
            sentence_buffer += chunk

            while sentence_buffer =~ /(?<=[.!?])\s+/
              parts = sentence_buffer.split(/(?<=[.!?])\s+/, 2)
              sentence = parts[0]
              sentence_buffer = parts[1] || ""
              @sentences << sentence.strip unless sentence.strip.empty?
            end
          }
        )

        @sentences << sentence_buffer.strip unless sentence_buffer.strip.empty?
      end

      def build_messages_with_context
        messages = session.messages.dup
        context_msg = @barge_in_handler.build_context_message
        messages << context_msg if context_msg
        messages
      end

      MIN_TTS_WORDS = 6

      def speak_response
        return if @sentences.empty?

        state_machine.trigger(:first_audio)

        buffer = []
        word_count = 0

        @sentences.each_with_index do |sentence, idx|
          break if @cancelled

          buffer << sentence
          word_count += sentence.split.size
          is_last = (idx == @sentences.size - 1)

          if word_count >= MIN_TTS_WORDS || is_last
            speak_chunk(buffer.join(" "))
            buffer = []
            word_count = 0
          end
        end
      end

      def speak_chunk(text)
        @tts.synthesize(
          text: text,
          voice: session.voice,
          language: session.language
        ).each do |audio_chunk|
          break if @cancelled
          broadcaster.call(:audio_chunk, audio_chunk)
        end
      end
    end
  end
end
