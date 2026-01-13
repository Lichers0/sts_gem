# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class TTS
        def synthesize(text:, voice:, language:)
          raise NotImplementedError
        end

        def cancel!
          raise NotImplementedError
        end
      end
    end
  end
end
