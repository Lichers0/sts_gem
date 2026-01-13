# frozen_string_literal: true

module StsBridge
  module Pipeline
    class VoiceToVoice < VoiceToText
      # Audio -> STT -> LLM -> TTS -> Callback
      # Callbacks: on_transcript, on_response, on_audio(chunk), on_partial

      MIN_TTS_WORDS = 6

      def initialize(callbacks: {}, messages: [])
        super
        @tts = StsBridge.config.tts_provider.new
      end

      def cancel!
        super
        @tts.cancel!
      end

      private

      def generate_response(user_message)
        @messages << { role: "user", content: user_message }
        response = ""
        sentences = []
        sentence_buffer = ""

        @llm.stream_completion(
          messages: build_messages,
          on_chunk: ->(chunk) {
            return if @cancelled

            response += chunk
            sentence_buffer += chunk

            while sentence_buffer =~ /(?<=[.!?])\s+/
              parts = sentence_buffer.split(/(?<=[.!?])\s+/, 2)
              sentences << parts[0].strip
              sentence_buffer = parts[1] || ""
            end
          }
        )

        sentences << sentence_buffer.strip unless sentence_buffer.strip.empty?

        return if @cancelled

        @messages << { role: "assistant", content: response }
        emit(:on_response, response)

        speak_sentences(sentences)
      end

      def speak_sentences(sentences)
        buffer = []
        word_count = 0

        sentences.each_with_index do |sentence, idx|
          break if @cancelled

          buffer << sentence
          word_count += sentence.split.size
          is_last = (idx == sentences.size - 1)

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
          voice: voice,
          language: language
        ).each do |audio_chunk|
          break if @cancelled
          emit(:on_audio, audio_chunk)
        end
      end
    end
  end
end
