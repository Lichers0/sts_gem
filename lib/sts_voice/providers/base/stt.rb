module StsVoice
  module Providers
    module Base
      class STT
        def start_stream(language:)
          raise NotImplementedError
        end

        def push_audio(handle, chunk)
          raise NotImplementedError
        end

        def on_partial(&block)
          @on_partial = block
        end

        def finalize(handle)
          raise NotImplementedError
        end
      end
    end
  end
end
