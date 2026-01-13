# frozen_string_literal: true

module StsBridge
  module Pipeline
    class SpeakOnly < Base
      # Text -> TTS -> Callback
      # Callbacks: on_audio(chunk)

      def initialize(callbacks: {}, messages: [])
        @callbacks = callbacks
        @state = :idle
        @cancelled = false
        @tts = StsBridge.config.tts_provider.new
      end

      def push_audio(_chunk)
        raise PipelineError, "push_audio not supported in speak_only pipeline"
      end

      def finalize
        raise PipelineError, "finalize not supported in speak_only pipeline"
      end

      def speak(text)
        return if text.nil? || text.strip.empty?

        @cancelled = false

        @tts.synthesize(
          text: text,
          voice: voice,
          language: language
        ).each do |audio_chunk|
          break if @cancelled
          emit(:on_audio, audio_chunk)
        end
      end

      def cancel!
        @cancelled = true
        @tts.cancel!
      end

      private

      def emit(event, data = nil)
        @callbacks[event]&.call(data)
      end

      def language
        @language ||= StsBridge.config.default_language
      end

      def voice
        @voice ||= StsBridge.config.default_voice
      end
    end
  end
end
