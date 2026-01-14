# frozen_string_literal: true

module StsBridge
  module Protocol
    class Handler
      attr_reader :session, :orchestrator

      # Create a new protocol handler
      #
      # @param session_id [String] Session identifier
      # @param language [String] Language code (default from config)
      # @param broadcaster [Proc] Callback for events (event, payload)
      # @param stt [Object, nil] STT provider (nil = use default from config)
      # @param llm [Object, nil] LLM provider (nil = use default from config)
      # @param tts [Object, nil] TTS provider (nil = use default from config)
      # @param barge_in [Boolean] Enable barge-in handling (default: true)
      # @param options [Hash] Additional options for orchestrator
      def initialize(session_id:, language: nil, broadcaster:, stt: nil, llm: nil, tts: nil, barge_in: true, options: {})
        @broadcaster = broadcaster

        @session = Session::Manager.find_or_create(
          session_id,
          language: language || StsBridge.config.default_language
        )

        # Use provided providers or create from config
        stt_provider = stt || create_default_provider(:stt)
        llm_provider = llm || create_default_provider(:llm)
        tts_provider = tts || create_default_provider(:tts)

        # Create barge-in handler if enabled
        barge_in_handler = barge_in ? BargeInHandler.new(session: @session) : nil

        @orchestrator = Orchestrator.new(
          session: @session,
          broadcaster: broadcaster,
          stt: stt_provider,
          llm: llm_provider,
          tts: tts_provider,
          barge_in_handler: barge_in_handler,
          options: options
        )
      end

      # Stream name for ActionCable
      # @return [String]
      def stream_name
        "voice:#{@session.id}"
      end

      # Start session - call after subscribing
      def start
        @broadcaster.call(:session_ready, {
          session_id: @session.id,
          state: @session.current_state,
          language: @session.language,
          mode: @orchestrator.mode
        })
      end

      # Stop session - call on unsubscribe
      def stop
        @orchestrator.cancel_all!
        Session::Manager.remove(@session.id)
      end

      # Handle incoming audio data
      # @param base64_or_binary [String] Audio data (base64 encoded or binary)
      def handle_audio(base64_or_binary)
        audio = decode_audio(base64_or_binary)
        log_debug "handle_audio called, audio size: #{audio.bytesize}, state: #{@session.current_state}"

        case @session.current_state
        when :idle
          @session.state_machine.trigger(:voice_started)
          log_debug "Triggered voice_started, new state: #{@session.current_state}"
        when :processing, :speaking
          log_debug "Audio during #{@session.current_state} - will trigger interrupt"
        end

        @orchestrator.process_audio(audio)
      end

      # Finalize speech input
      def finalize_speech
        log_debug "finalize_speech called, state: #{@session.current_state}"
        @orchestrator.finalize_speech
      end

      # Trigger barge-in
      def barge_in
        @orchestrator.barge_in!
      end

      # Speak text directly
      # @param text [String] Text to speak
      def speak(text)
        @orchestrator.speak(text)
      end

      # Generate response from text prompt
      # @param prompt [String] User prompt
      def generate(prompt)
        @orchestrator.generate(prompt)
      end

      # Set session language
      # @param language [String] Language code
      def set_language(language)
        @session.language = language
        @broadcaster.call(:language_changed, { language: language })
      end

      private

      def create_default_provider(type)
        case type
        when :stt
          StsBridge.config.stt_provider.new
        when :llm
          StsBridge.config.llm_provider.new
        when :tts
          StsBridge.config.tts_provider.new
        end
      rescue => e
        log_warn "Could not create default #{type} provider: #{e.message}"
        nil
      end

      def decode_audio(data)
        if data.is_a?(String) && data.match?(/\A[A-Za-z0-9+\/\n]+=*\z/)
          Base64.decode64(data)
        else
          data
        end
      end

      def log_debug(message)
        StsBridge.logger&.debug("[Handler] #{message}")
      end

      def log_warn(message)
        StsBridge.logger&.warn("[Handler] #{message}")
      end
    end
  end
end
