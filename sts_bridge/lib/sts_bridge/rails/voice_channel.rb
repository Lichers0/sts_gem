# frozen_string_literal: true

module StsBridge
  module Rails
    # Base VoiceChannel for ActionCable integration
    # Inherit from this class in your application:
    #
    #   class VoiceChannel < StsBridge::Rails::VoiceChannel
    #   end
    #
    # Or customize:
    #
    #   class VoiceChannel < StsBridge::Rails::VoiceChannel
    #     def subscribed
    #       super
    #       # your custom logic
    #     end
    #   end
    #
    class VoiceChannel < ActionCable::Channel::Base
      # Override to customize session_id extraction
      # @return [String] Session identifier
      def session_id
        params[:session_id] || SecureRandom.uuid
      end

      # Override to customize language
      # @return [String] Language code
      def language
        params[:language] || StsBridge.config.default_language
      end

      # Override to customize STT provider
      # @return [Object, nil] STT provider or nil for default
      def stt_provider
        nil
      end

      # Override to customize LLM provider
      # @return [Object, nil] LLM provider or nil for default
      def llm_provider
        nil
      end

      # Override to customize TTS provider
      # @return [Object, nil] TTS provider or nil for default
      def tts_provider
        nil
      end

      # Override to enable/disable barge-in
      # @return [Boolean]
      def barge_in_enabled?
        true
      end

      # Override to customize orchestrator options
      # @return [Hash]
      def orchestrator_options
        {}
      end

      def subscribed
        @handler = Protocol::Handler.new(
          session_id: session_id,
          language: language,
          broadcaster: method(:broadcast_event),
          stt: stt_provider,
          llm: llm_provider,
          tts: tts_provider,
          barge_in: barge_in_enabled?,
          options: orchestrator_options
        )

        stream_from @handler.stream_name
        @handler.start
      end

      def unsubscribed
        @handler&.stop
      end

      # Handle audio chunk from client
      # @param data [Hash] { "audio" => base64_encoded_audio }
      def audio_chunk(data)
        @handler.handle_audio(data["audio"])
      end

      # Handle end of speech signal
      def end_of_speech
        @handler.finalize_speech
      end

      # Handle stop/interrupt request
      def stop_generation
        @handler.barge_in
      end

      # Handle language change
      # @param data [Hash] { "language" => language_code }
      def set_language(data)
        @handler.set_language(data["language"])
      end

      # Speak text directly (for speak_only mode)
      # @param data [Hash] { "text" => text_to_speak }
      def speak(data)
        @handler.speak(data["text"])
      end

      # Generate response from text (for text_to_voice mode)
      # @param data [Hash] { "prompt" => user_prompt }
      def generate(data)
        @handler.generate(data["prompt"])
      end

      private

      def broadcast_event(event, payload = {})
        if payload.is_a?(String) && payload.encoding == Encoding::BINARY
          # Encode binary audio as base64 for JSON transport
          transmit({ event: "audio_chunk", audio: Base64.strict_encode64(payload) })
        else
          transmit({ event: event.to_s, **payload })
        end
      end
    end
  end
end
