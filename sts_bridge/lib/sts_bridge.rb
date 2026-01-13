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
