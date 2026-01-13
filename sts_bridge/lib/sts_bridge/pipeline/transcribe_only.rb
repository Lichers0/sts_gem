# frozen_string_literal: true

module StsBridge
  module Pipeline
    class TranscribeOnly < Base
      # Audio -> STT -> Callback
      # Callbacks: on_transcript(text), on_partial(text)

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
      end
    end
  end
end
