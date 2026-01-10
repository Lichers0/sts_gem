# lib/sts_voice/providers/openai/chat.rb
require "faraday"
require "json"

module StsVoice
  module Providers
    module OpenAI
      class Chat < Base::LLM
        ENDPOINT = "https://api.openai.com/v1/chat/completions"
        SENTENCE_ENDINGS = /(?<=[.!?])\s*/

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.chat_model || "gpt-4o-mini"
          @cancelled = false
        end

        def stream_completion(messages:, on_chunk:, on_sentence: nil)
          @cancelled = false
          sentence_buffer = ""

          conn = Faraday.new do |f|
            f.options.timeout = 60
            f.adapter Faraday.default_adapter
          end

          response = conn.post(ENDPOINT) do |req|
            req.headers["Authorization"] = "Bearer #{@api_key}"
            req.headers["Content-Type"] = "application/json"
            req.body = {
              model: @model,
              messages: format_messages(messages),
              stream: true
            }.to_json
          end

          parse_sse_response(response.body) do |content|
            break if @cancelled

            on_chunk.call(content)

            if on_sentence
              sentence_buffer += content

              while sentence_buffer =~ SENTENCE_ENDINGS
                parts = sentence_buffer.split(SENTENCE_ENDINGS, 2)
                sentence = parts[0]
                sentence_buffer = parts[1] || ""
                on_sentence.call(sentence) unless sentence.strip.empty?
              end
            end
          end

          # Flush remaining buffer
          if on_sentence && !@cancelled && !sentence_buffer.strip.empty?
            on_sentence.call(sentence_buffer.strip)
          end
        rescue => e
          StsVoice.logger&.error("Chat error: #{e.message}")
          raise LLMError, "Chat completion failed: #{e.message}"
        end

        def cancel!
          @cancelled = true
        end

        private

        def format_messages(messages)
          system_prompt = StsVoice.config.system_prompt || "You are a helpful voice assistant."

          formatted = [{ role: "system", content: system_prompt }]

          messages.each do |msg|
            formatted << {
              role: msg[:role].to_s,
              content: msg[:content]
            }
          end

          formatted
        end

        def parse_sse_response(body)
          body.each_line do |line|
            next unless line.start_with?("data: ")

            data = line.sub("data: ", "").strip
            next if data == "[DONE]"

            begin
              json = JSON.parse(data)
              content = json.dig("choices", 0, "delta", "content")
              yield content if content
            rescue JSON::ParserError
              # Skip malformed chunks
            end
          end
        end
      end
    end
  end
end
