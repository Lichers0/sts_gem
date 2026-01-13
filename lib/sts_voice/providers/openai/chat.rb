# lib/sts_voice/providers/openai/chat.rb
require "net/http"
require "json"
require "uri"

module StsVoice
  module Providers
    module OpenAI
      class Chat < Base::LLM
        ENDPOINT = "https://api.openai.com/v1/chat/completions"
        SENTENCE_ENDINGS = /(?<=[.!?])\s*/

        # Custom error to signal cancellation
        class CancelledError < StandardError; end

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.chat_model || "gpt-4o-mini"
          @cancelled = false
          @current_http = nil
          @mutex = Mutex.new
        end

        def stream_completion(messages:, on_chunk:, on_sentence: nil)
          @cancelled = false
          sentence_buffer = ""

          uri = URI(ENDPOINT)
          @mutex.synchronize { @current_http = Net::HTTP.new(uri.host, uri.port) }
          @current_http.use_ssl = true
          @current_http.read_timeout = 60
          @current_http.open_timeout = 10

          request = Net::HTTP::Post.new(uri)
          request["Authorization"] = "Bearer #{@api_key}"
          request["Content-Type"] = "application/json"
          request["Accept"] = "text/event-stream"
          request.body = {
            model: @model,
            messages: format_messages(messages),
            stream: true
          }.to_json

          @current_http.request(request) do |response|
            raise LLMError, "API error: #{response.code}" unless response.is_a?(Net::HTTPSuccess)

            # Read response body chunk by chunk (true streaming)
            buffer = ""
            response.read_body do |chunk|
              raise CancelledError if @cancelled

              buffer += chunk
              # Process complete SSE lines
              while (line_end = buffer.index("\n"))
                line = buffer.slice!(0..line_end).strip
                next if line.empty?

                content = parse_sse_line(line)
                next unless content

                on_chunk.call(content)

                if on_sentence
                  sentence_buffer += content
                  flush_sentences(sentence_buffer, on_sentence) { |remaining| sentence_buffer = remaining }
                end
              end
            end
          end

          # Flush remaining buffer
          if on_sentence && !@cancelled && !sentence_buffer.strip.empty?
            on_sentence.call(sentence_buffer.strip)
          end
        rescue CancelledError
          StsVoice.logger&.info("Chat stream cancelled by user")
        rescue => e
          StsVoice.logger&.error("Chat error: #{e.message}")
          raise LLMError, "Chat completion failed: #{e.message}" unless @cancelled
        ensure
          @mutex.synchronize { @current_http = nil }
        end

        def cancel!
          @cancelled = true
          # Force close the HTTP connection to interrupt read_body immediately
          @mutex.synchronize do
            @current_http&.finish rescue nil
            @current_http = nil
          end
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

        def parse_sse_line(line)
          return nil unless line.start_with?("data: ")

          data = line.sub("data: ", "").strip
          return nil if data == "[DONE]"

          json = JSON.parse(data)
          json.dig("choices", 0, "delta", "content")
        rescue JSON::ParserError
          nil
        end

        def flush_sentences(buffer, on_sentence)
          while buffer =~ SENTENCE_ENDINGS
            parts = buffer.split(SENTENCE_ENDINGS, 2)
            sentence = parts[0]
            buffer = parts[1] || ""
            on_sentence.call(sentence) unless sentence.strip.empty?
          end
          yield buffer
        end
      end
    end
  end
end
