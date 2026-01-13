# frozen_string_literal: true

require "faraday"
require "faraday/multipart"

module StsBridge
  module Providers
    module OpenAI
      class STT < Base::STT
        ENDPOINT = "https://api.openai.com/v1/audio/transcriptions"
        SAMPLE_RATE = 16000
        BITS_PER_SAMPLE = 16
        NUM_CHANNELS = 1

        def initialize
          @api_key = StsBridge.config.openai_api_key
          @model = StsBridge.config.whisper_model || "whisper-1"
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

          wav_data = pcm_to_wav(audio_data)
          StsBridge.logger.info "[STT] Sending #{wav_data.bytesize} bytes to API"

          response = transcribe(wav_data, handle.language)
          StsBridge.logger.info "[STT] Response: #{response}"
          response["text"] || ""
        rescue => e
          StsBridge.logger.error("[STT] Error: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
          raise ProviderError, "Transcription failed: #{e.message}"
        end

        private

        def pcm_to_wav(pcm_data)
          data_size = pcm_data.bytesize
          byte_rate = SAMPLE_RATE * NUM_CHANNELS * BITS_PER_SAMPLE / 8
          block_align = NUM_CHANNELS * BITS_PER_SAMPLE / 8

          header = [
            "RIFF",
            data_size + 36,
            "WAVE",
            "fmt ",
            16,
            1,
            NUM_CHANNELS,
            SAMPLE_RATE,
            byte_rate,
            block_align,
            BITS_PER_SAMPLE,
            "data",
            data_size
          ].pack("A4VA4A4VvvVVvvA4V")

          header + pcm_data
        end

        def transcribe(wav_data, language)
          conn = Faraday.new do |f|
            f.request :multipart
            f.request :url_encoded
            f.adapter Faraday.default_adapter
          end

          response = conn.post(ENDPOINT) do |req|
            req.headers["Authorization"] = "Bearer #{@api_key}"
            req.body = {
              file: Faraday::Multipart::FilePart.new(
                StringIO.new(wav_data),
                "audio/wav",
                "audio.wav"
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
