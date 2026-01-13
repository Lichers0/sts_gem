# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class LLM
        def stream_completion(messages:, on_chunk:)
          raise NotImplementedError
        end

        def cancel!
          raise NotImplementedError
        end
      end
    end
  end
end
