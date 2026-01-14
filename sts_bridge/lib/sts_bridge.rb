# frozen_string_literal: true

require_relative "sts_bridge/version"
require_relative "sts_bridge/configuration"
require_relative "sts_bridge/errors"

# Session management
require_relative "sts_bridge/session/in_memory_store"
require_relative "sts_bridge/session/state_machine"
require_relative "sts_bridge/session/state"
require_relative "sts_bridge/session/manager"

# Providers
require_relative "sts_bridge/providers/base/stt"
require_relative "sts_bridge/providers/base/llm"
require_relative "sts_bridge/providers/base/tts"
require_relative "sts_bridge/providers/openai/stt"
require_relative "sts_bridge/providers/openai/llm"
require_relative "sts_bridge/providers/openai/tts"

# Legacy pipelines (kept for compatibility)
require_relative "sts_bridge/pipeline/base"
require_relative "sts_bridge/pipeline/transcribe_only"
require_relative "sts_bridge/pipeline/voice_to_text"
require_relative "sts_bridge/pipeline/voice_to_voice"
require_relative "sts_bridge/pipeline/speak_only"
require_relative "sts_bridge/channel"

# New composable architecture
require_relative "sts_bridge/barge_in_handler"
require_relative "sts_bridge/orchestrator"
require_relative "sts_bridge/protocol/handler"

# Rails integration (loaded only if Rails is present)
if defined?(::Rails) && defined?(::ActionCable)
  require_relative "sts_bridge/rails/voice_channel"
end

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
      config.logger || (defined?(::Rails) ? ::Rails.logger : nil)
    end
  end
end
