# frozen_string_literal: true

module StsBridge
  module Pipeline
    class VoiceToText < Base
      # Audio -> STT -> LLM -> Callback
      # Callbacks: on_transcript(text), on_response(text), on_partial(text)

      def initialize(callbacks: {}, messages: [])
        super(callbacks: callbacks, messages: messages)
        @llm = StsBridge.config.llm_provider.new
      end

      def push_audio(chunk)
        return if @cancelled

        start_stt_stream
        @stt.push_audio(@stt_handle, chunk)
      end

      def finalize
        return unless @stt_handle

        transcript = @stt.finalize(@stt_handle)
        @stt_handle = nil

        return if transcript.strip.empty?

        emit(:on_transcript, transcript)
        generate_response(transcript)
      end

      def cancel!
        super
        @llm.cancel!
      end

      private

      def generate_response(user_message)
        @messages << { role: "user", content: user_message }
        response = ""

        @llm.stream_completion(
          messages: build_messages,
          on_chunk: ->(chunk) {
            return if @cancelled
            response += chunk
          }
        )

        return if @cancelled

        @messages << { role: "assistant", content: response }
        emit(:on_response, response)
      end

      def build_messages
        msgs = []
        if StsBridge.config.system_prompt
          msgs << { role: "system", content: StsBridge.config.system_prompt }
        end
        msgs + @messages.last(StsBridge.config.max_context_messages)
      end
    end
  end
end
