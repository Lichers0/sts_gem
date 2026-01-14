# frozen_string_literal: true

module StsBridge
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class ProviderError < Error; end
  class PipelineError < Error; end
  class MissingProviderError < Error; end
end
