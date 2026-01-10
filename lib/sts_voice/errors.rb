module StsVoice
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class STTError < Error; end
  class LLMError < Error; end
  class TTSError < Error; end
  class SessionError < Error; end
end
