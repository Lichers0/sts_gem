# frozen_string_literal: true

require_relative "sts_bridge/version"
require_relative "sts_bridge/configuration"
require_relative "sts_bridge/errors"

require_relative "sts_bridge/providers/base/stt"
require_relative "sts_bridge/providers/base/llm"
require_relative "sts_bridge/providers/base/tts"
require_relative "sts_bridge/providers/openai/stt"
require_relative "sts_bridge/providers/openai/llm"
require_relative "sts_bridge/providers/openai/tts"

require_relative "sts_bridge/pipeline/base"
require_relative "sts_bridge/pipeline/transcribe_only"
require_relative "sts_bridge/pipeline/voice_to_text"
require_relative "sts_bridge/pipeline/voice_to_voice"
require_relative "sts_bridge/pipeline/speak_only"
require_relative "sts_bridge/channel"

module StsBridge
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
      config.logger || Rails.logger
    end
  end
end
