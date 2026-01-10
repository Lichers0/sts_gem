# lib/sts_voice/providers/openai/tts.rb
require "faraday"
require "json"

module StsVoice
  module Providers
    module OpenAI
      class TTS < Base::TTS
        ENDPOINT = "https://api.openai.com/v1/audio/speech"

        VOICES = {
          "ru" => "nova",
          "en" => "alloy"
        }.freeze

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.tts_model || "tts-1"
          @cancelled = false
        end

        def synthesize(text:, voice: nil, language: "ru")
          @cancelled = false

          voice ||= VOICES[language] || "nova"

          Enumerator.new do |yielder|
            conn = Faraday.new do |f|
              f.options.timeout = 30
              f.adapter Faraday.default_adapter
            end

            response = conn.post(ENDPOINT) do |req|
              req.headers["Authorization"] = "Bearer #{@api_key}"
              req.headers["Content-Type"] = "application/json"
              req.body = {
                model: @model,
                input: text,
                voice: voice,
                response_format: "mp3",
                speed: 1.0
              }.to_json
            end

            if response.success?
              # For streaming, we'd need chunked response
              # For now, yield entire response
              yielder << response.body unless @cancelled
            else
              error = JSON.parse(response.body) rescue { "error" => response.body }
              raise TTSError, "TTS failed: #{error}"
            end
          end
        rescue => e
          StsVoice.logger&.error("TTS error: #{e.message}")
          raise TTSError, "Speech synthesis failed: #{e.message}"
        end

        def cancel!
          @cancelled = true
        end
      end
    end
  end
end
