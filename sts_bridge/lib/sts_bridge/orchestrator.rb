# frozen_string_literal: true

module StsBridge
  class Orchestrator
    attr_reader :session, :current_response

    # Composable orchestrator for voice processing
    #
    # @param session [StsBridge::Session::State] Session state (required)
    # @param broadcaster [Proc, nil] Callback for events (event, payload)
    # @param stt [Object, nil] Speech-to-text provider (nil = disabled)
    # @param llm [Object, nil] Language model provider (nil = disabled)
    # @param tts [Object, nil] Text-to-speech provider (nil = disabled)
    # @param barge_in_handler [StsBridge::BargeInHandler, nil] Barge-in handler (nil = disabled)
    # @param options [Hash] Additional options
    # @option options [Integer] :min_tts_words Minimum words before TTS (default: 6)
    # @option options [Boolean] :threaded Run generation in background thread (default: true)
    def initialize(session:, broadcaster: nil, stt: nil, llm: nil, tts: nil, barge_in_handler: nil, options: {})
      @session = session
      @broadcaster = broadcaster
      @stt = stt
      @llm = llm
      @tts = tts
      @barge_in_handler = barge_in_handler
      @options = default_options.merge(options)

      @cancelled = false
      @current_response = ""
      @sentences = []
      @stt_handle = nil
      @generation_thread = nil
      @mutex = Mutex.new

      # Link barge_in_handler to this orchestrator
      @barge_in_handler&.orchestrator = self

      setup_callbacks
    end

    # Determine current mode based on available providers
    # @return [Symbol] :voice_to_voice, :voice_to_text, :transcribe_only, :speak_only, :text_to_voice, :none
    def mode
      if @stt && @llm && @tts
        :voice_to_voice
      elsif @stt && @llm
        :voice_to_text
      elsif @stt
        :transcribe_only
      elsif @llm && @tts
        :text_to_voice
      elsif @tts
        :speak_only
      else
        :none
      end
    end

    # Process incoming audio chunk
    # @param chunk [String] Binary audio data
    # @raise [MissingProviderError] if STT provider not configured
    def process_audio(chunk)
      require_provider!(:stt, "process_audio")

      state_machine = @session.state_machine

      if state_machine&.listening?
        @stt_handle ||= @stt.start_stream(language: @session.language)
        @stt.push_audio(@stt_handle, chunk)
        log_debug "Pushed audio chunk to STT"
      elsif state_machine&.processing? || state_machine&.speaking?
        handle_interrupt_audio(chunk)
      elsif state_machine.nil?
        # No state machine - just push audio
        @stt_handle ||= @stt.start_stream(language: @session.language)
        @stt.push_audio(@stt_handle, chunk)
      else
        log_warn "Ignoring chunk - unexpected state: #{state_machine.state}"
      end
    end

    # Finalize speech and start processing
    # @raise [MissingProviderError] if STT provider not configured
    def finalize_speech
      require_provider!(:stt, "finalize_speech")

      unless @stt_handle
        log_warn "No STT handle, returning early"
        return
      end

      transcript = @stt.finalize(@stt_handle)
      @stt_handle = nil

      if transcript.nil? || transcript.strip.empty?
        log_warn "Empty transcript, returning"
        @session.state_machine&.trigger(:silence_timeout)
        return
      end

      emit(:user_message, { text: transcript })
      @session.add_message(role: :user, content: transcript)
      @session.state_machine&.trigger(:end_of_speech)

      # If LLM available, generate response
      if @llm
        if @options[:threaded]
          @generation_thread = Thread.new do
            generate_response
          rescue => e
            log_error "Generation error: #{e.message}"
            @session.state_machine&.trigger(:error)
          end
        else
          generate_response
        end
      end
    end

    # Speak text directly (for speak_only mode)
    # @param text [String] Text to speak
    # @raise [MissingProviderError] if TTS provider not configured
    def speak(text)
      require_provider!(:tts, "speak")

      @session.state_machine&.trigger(:first_audio)

      @tts.synthesize(
        text: text,
        voice: @session.voice,
        language: @session.language
      ).each do |audio_chunk|
        break if @cancelled
        emit(:audio_chunk, audio_chunk)
      end

      @session.state_machine&.trigger(:audio_ended) unless @cancelled
    end

    # Generate LLM response from prompt (for text_to_voice mode)
    # @param prompt [String] User prompt
    # @raise [MissingProviderError] if LLM provider not configured
    def generate(prompt)
      require_provider!(:llm, "generate")

      @session.add_message(role: :user, content: prompt)
      emit(:user_message, { text: prompt })

      @session.state_machine&.trigger(:end_of_speech)

      if @options[:threaded]
        @generation_thread = Thread.new do
          generate_response
        rescue => e
          log_error "Generation error: #{e.message}"
          @session.state_machine&.trigger(:error)
        end
      else
        generate_response
      end
    end

    # Trigger barge-in (interrupt current processing/speaking)
    # @return [Boolean] true if interrupt was triggered
    def barge_in!
      if @barge_in_handler
        @barge_in_handler.interrupt!(broadcaster: @broadcaster)
      else
        # Basic interrupt without handler
        cancel_all!
        @session.state_machine&.trigger(:barge_in)
        emit(:generation_stopped, { interrupted: true })
        true
      end
    end

    # Cancel all ongoing operations
    def cancel_all!
      @cancelled = true
      @llm&.cancel!
      @tts&.cancel!
    end

    private

    def default_options
      {
        min_tts_words: 6,
        threaded: true
      }
    end

    def require_provider!(provider_type, method_name)
      provider = instance_variable_get("@#{provider_type}")
      return if provider

      raise MissingProviderError,
            "#{provider_type.to_s.upcase} provider required for #{method_name}"
    end

    def handle_interrupt_audio(chunk)
      log_debug "Audio during #{@session.state_machine&.state} - handling interrupt"

      unless @stt_handle
        interrupt_for_new_question!
        @stt_handle = @stt.start_stream(language: @session.language)
      end

      @stt.push_audio(@stt_handle, chunk)
    end

    def interrupt_for_new_question!
      was_processing = @session.state_machine&.processing?

      cancel_all!
      @session.state_machine&.trigger(:barge_in)

      emit(:generation_stopped, {
        interrupted: true,
        during_processing: was_processing
      })
    end

    def setup_callbacks
      return unless @stt

      @stt.on_partial do |text|
        emit(:transcript_partial, { text: text })
      end
    end

    def generate_response
      @cancelled = false
      @current_response = ""
      @sentences = []

      collect_full_response

      @session.add_message(role: :assistant, content: @current_response)
      emit(:assistant_message, { text: @current_response })

      speak_response if @tts

      @session.state_machine&.trigger(:audio_ended) unless @cancelled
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
      messages = @session.messages.map do |m|
        { role: m[:role].to_s, content: m[:content] }
      end

      if @barge_in_handler
        context_msg = @barge_in_handler.build_context_message
        messages << { role: context_msg[:role].to_s, content: context_msg[:content] } if context_msg
      end

      messages
    end

    def speak_response
      return if @sentences.empty?

      @session.state_machine&.trigger(:first_audio)

      buffer = []
      word_count = 0
      min_words = @options[:min_tts_words]

      @sentences.each_with_index do |sentence, idx|
        break if @cancelled

        buffer << sentence
        word_count += sentence.split.size
        is_last = (idx == @sentences.size - 1)

        if word_count >= min_words || is_last
          speak_chunk(buffer.join(" "))
          buffer = []
          word_count = 0
        end
      end
    end

    def speak_chunk(text)
      @tts.synthesize(
        text: text,
        voice: @session.voice,
        language: @session.language
      ).each do |audio_chunk|
        break if @cancelled
        emit(:audio_chunk, audio_chunk)
      end
    end

    def emit(event, payload)
      @broadcaster&.call(event, payload)
    end

    def log_debug(message)
      StsBridge.logger&.debug("[Orchestrator] #{message}")
    end

    def log_warn(message)
      StsBridge.logger&.warn("[Orchestrator] #{message}")
    end

    def log_error(message)
      StsBridge.logger&.error("[Orchestrator] #{message}")
    end
  end
end
