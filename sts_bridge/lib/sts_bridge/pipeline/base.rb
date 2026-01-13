# frozen_string_literal: true

module StsBridge
  module Pipeline
    class Base
      attr_reader :callbacks, :state

      def initialize(callbacks: {}, messages: [])
        @callbacks = callbacks
        @state = :idle
        @stt_handle = nil
        @cancelled = false
        @messages = messages

        @stt = StsBridge.config.stt_provider.new
        setup_stt_callbacks
      end

      def push_audio(chunk)
        raise NotImplementedError
      end

      def finalize
        raise NotImplementedError
      end

      def cancel!
        @cancelled = true
      end

      def speak(text)
        raise PipelineError, "speak not supported in this pipeline"
      end

      protected

      def emit(event, data = nil)
        callbacks[event]&.call(data)
      end

      def setup_stt_callbacks
        @stt.on_partial { |text| emit(:on_partial, text) }
      end

      def start_stt_stream
        @stt_handle ||= @stt.start_stream(language: language)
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
