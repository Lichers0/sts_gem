# lib/sts_voice/protocol/handler.rb
module StsVoice
  module Protocol
    class Handler
      attr_reader :session, :pipeline

      def initialize(session_id:, language:, broadcaster:)
        @broadcaster = broadcaster
        @session = Session::Manager.find_or_create(
          session_id,
          language: language
        )
        @pipeline = Pipeline::Orchestrator.new(
          session: @session,
          broadcaster: broadcaster
        )
      end

      def stream_name
        "voice:#{@session.id}"
      end

      def start
        @broadcaster.call(:session_ready, {
          session_id: @session.id,
          state: @session.current_state,
          language: @session.language,
          vad_config: {
            silence_duration: StsVoice.configuration.silence_duration
          }
        })
      end

      def stop
        @pipeline.cancel_all!
        Session::Manager.remove(@session.id)
      end

      def handle_audio(base64_or_binary)
        audio = decode_audio(base64_or_binary)
        Rails.logger.info "[Handler] handle_audio called, audio size: #{audio.bytesize}, state: #{@session.current_state}"

        case @session.current_state
        when :idle
          @session.state_machine.trigger(:voice_started)
          Rails.logger.info "[Handler] Triggered voice_started, new state: #{@session.current_state}"
        when :processing, :speaking
          Rails.logger.info "[Handler] Audio during #{@session.current_state} - will trigger interrupt"
        end

        @pipeline.process_audio_chunk(audio)
      end

      def finalize_speech
        Rails.logger.info "[Handler] finalize_speech called, state: #{@session.current_state}"
        @pipeline.finalize_speech
      end

      def barge_in
        @pipeline.barge_in!
      end

      def set_language(language)
        @session.language = language
        @broadcaster.call(:language_changed, { language: language })
      end

      private

      def decode_audio(data)
        if data.is_a?(String) && data.match?(/\A[A-Za-z0-9+\/\n]+=*\z/)
          Base64.decode64(data)
        else
          data
        end
      end
    end
  end
end
