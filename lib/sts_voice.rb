require_relative "sts_voice/version"
require_relative "sts_voice/errors"
require_relative "sts_voice/configuration"

require_relative "sts_voice/providers/base/stt"
require_relative "sts_voice/providers/base/llm"
require_relative "sts_voice/providers/base/tts"

require_relative "sts_voice/providers/openai/whisper"
require_relative "sts_voice/providers/openai/chat"
require_relative "sts_voice/providers/openai/tts"

require_relative "sts_voice/session/state_machine"
require_relative "sts_voice/session/state"
require_relative "sts_voice/session/in_memory_store"
require_relative "sts_voice/session/manager"

require_relative "sts_voice/pipeline/barge_in_handler"
require_relative "sts_voice/pipeline/orchestrator"

require_relative "sts_voice/protocol/handler"

module StsVoice
  class << self
    def configure
      yield(config)
    end

    def config
      @config ||= Configuration.new
    end

    def reset_config!
      @config = Configuration.new
    end

    def logger
      config.logger
    end
  end
end
