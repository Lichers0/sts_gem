module StsVoice
  class Configuration
    attr_accessor :openai_api_key, :whisper_model, :chat_model, :tts_model,
                  :system_prompt, :default_language, :default_voice,
                  :max_context_messages, :logger

    def initialize
      @openai_api_key = ENV["OPENAI_API_KEY"]
      @whisper_model = "whisper-1"
      @chat_model = "gpt-4o-mini"
      @tts_model = "tts-1"
      @default_language = "ru"
      @default_voice = "nova"
      @max_context_messages = 20
      @system_prompt = nil
      @logger = nil
    end

    def stt_provider
      Providers::OpenAI::Whisper
    end

    def llm_provider
      Providers::OpenAI::Chat
    end

    def tts_provider
      Providers::OpenAI::TTS
    end

    def validate!
      raise ConfigurationError, "openai_api_key is required" if openai_api_key.nil? || openai_api_key.empty?
    end
  end
end
