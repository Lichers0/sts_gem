# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class STT
        def start_stream(language:)
          raise NotImplementedError
        end

        def push_audio(handle, chunk)
          raise NotImplementedError
        end

        def finalize(handle)
          raise NotImplementedError
        end

        def on_partial(&block)
          @on_partial = block
        end

        protected

        def emit_partial(text)
          @on_partial&.call(text)
        end
      end
    end
  end
end
