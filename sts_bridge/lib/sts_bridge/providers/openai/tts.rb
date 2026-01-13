# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

module StsBridge
  module Providers
    module OpenAI
      class TTS < Base::TTS
        ENDPOINT = "https://api.openai.com/v1/audio/speech"

        VOICES = {
          "ru" => "nova",
          "en" => "alloy"
        }.freeze

        class CancelledError < StandardError; end

        def initialize
          @api_key = StsBridge.config.openai_api_key
          @model = StsBridge.config.tts_model || "tts-1"
          @cancelled = false
          @current_http = nil
          @mutex = Mutex.new
        end

        def synthesize(text:, voice: nil, language: "ru")
          @cancelled = false
          voice ||= VOICES[language] || "nova"

          Enumerator.new do |yielder|
            raise CancelledError if @cancelled

            uri = URI(ENDPOINT)
            @mutex.synchronize { @current_http = Net::HTTP.new(uri.host, uri.port) }
            @current_http.use_ssl = true
            @current_http.read_timeout = 30
            @current_http.open_timeout = 10

            request = Net::HTTP::Post.new(uri)
            request["Authorization"] = "Bearer #{@api_key}"
            request["Content-Type"] = "application/json"
            request.body = {
              model: @model,
              input: text,
              voice: voice,
              response_format: "mp3",
              speed: 1.0
            }.to_json

            audio_data = String.new(encoding: "BINARY")

            @current_http.request(request) do |response|
              unless response.is_a?(Net::HTTPSuccess)
                error = JSON.parse(response.body) rescue { "error" => response.body }
                raise ProviderError, "TTS failed: #{error}"
              end

              response.read_body do |chunk|
                raise CancelledError if @cancelled
                audio_data << chunk
              end
            end

            yielder << audio_data unless @cancelled
          rescue CancelledError
            StsBridge.logger.info("TTS cancelled by user")
          ensure
            @mutex.synchronize { @current_http = nil }
          end
        end

        def cancel!
          @cancelled = true
          @mutex.synchronize do
            @current_http&.finish rescue nil
            @current_http = nil
          end
        end
      end
    end
  end
end
