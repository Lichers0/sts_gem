# frozen_string_literal: true

module StsBridge
  class Configuration
    attr_accessor :openai_api_key,
                  :whisper_model, :chat_model, :tts_model,
                  :default_voice, :default_language,
                  :system_prompt, :max_context_messages,
                  :logger

    # Available STT models for OpenAI provider:
    #   - gpt-4o-mini-transcribe (recommended, best cost/quality)
    #   - gpt-4o-transcribe (highest quality)
    #   - whisper-1 (legacy, Whisper V2)
    #   - gpt-4o-transcribe-diarize (with speaker labels)
    #
    # Available TTS models for OpenAI provider:
    #   - tts-1 (fast, realtime)
    #   - tts-1-hd (high quality)
    #   - gpt-4o-mini-tts (new, with style control)
    #
    # Available voices: alloy, ash, coral, echo, fable, onyx, nova, sage, shimmer
    def initialize
      @openai_api_key = ENV["OPENAI_API_KEY"]
      @whisper_model = "gpt-4o-mini-transcribe"
      @chat_model = "gpt-4o-mini"
      @tts_model = "tts-1"
      @default_voice = "nova"
      @default_language = "ru"
      @system_prompt = nil
      @max_context_messages = 20
      @logger = nil
    end

    def stt_provider
      Providers::OpenAI::STT
    end

    def llm_provider
      Providers::OpenAI::LLM
    end

    def tts_provider
      Providers::OpenAI::TTS
    end

    def validate!
      raise ConfigurationError, "openai_api_key is required" if openai_api_key.nil? || openai_api_key.empty?
    end
  end
end
