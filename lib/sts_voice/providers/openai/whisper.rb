# lib/sts_voice/providers/openai/whisper.rb
require "faraday"
require "faraday/multipart"

module StsVoice
  module Providers
    module OpenAI
      class Whisper < Base::STT
        ENDPOINT = "https://api.openai.com/v1/audio/transcriptions"

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.whisper_model || "whisper-1"
        end

        def start_stream(language:)
          StreamHandle.new(language: language, chunks: [])
        end

        def push_audio(handle, chunk)
          handle.chunks << chunk
        end

        def finalize(handle)
          audio_data = handle.chunks.join
          return "" if audio_data.empty?

          response = transcribe(audio_data, handle.language)
          response["text"] || ""
        rescue => e
          StsVoice.logger&.error("Whisper error: #{e.message}")
          raise STTError, "Transcription failed: #{e.message}"
        end

        private

        def transcribe(audio_data, language)
          conn = Faraday.new do |f|
            f.request :multipart
            f.request :url_encoded
            f.adapter Faraday.default_adapter
          end

          response = conn.post(ENDPOINT) do |req|
            req.headers["Authorization"] = "Bearer #{@api_key}"
            req.body = {
              file: Faraday::Multipart::FilePart.new(
                StringIO.new(audio_data),
                "audio/webm",
                "audio.webm"
              ),
              model: @model,
              language: language
            }
          end

          JSON.parse(response.body)
        end

        class StreamHandle
          attr_accessor :language, :chunks

          def initialize(language:, chunks:)
            @language = language
            @chunks = chunks
          end
        end
      end
    end
  end
end
