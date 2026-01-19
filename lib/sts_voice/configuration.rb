module StsVoice
  class Configuration
    attr_accessor :openai_api_key, :whisper_model, :chat_model, :tts_model,
                  :system_prompt, :default_language, :default_voice,
                  :max_context_messages, :logger, :silence_duration

    # Available STT models for OpenAI provider:
    #   - gpt-4o-mini-transcribe (recommended, best cost/quality)
    #   - gpt-4o-transcribe (highest quality)
    #   - whisper-1 (legacy, Whisper V2)
    #   - gpt-4o-transcribe-diarize (with speaker labels)
    def initialize
      @openai_api_key = ENV["OPENAI_API_KEY"]
      @whisper_model = "gpt-4o-mini-transcribe"
      @chat_model = "gpt-4o-mini"
      # Available TTS models for OpenAI provider:
      #   - tts-1 (fast, realtime)
      #   - tts-1-hd (high quality)
      #   - gpt-4o-mini-tts (new, with style control, voices: marin, cedar)
      # Available voices: alloy, ash, coral, echo, fable, onyx, nova, sage, shimmer
      @tts_model = "tts-1"
      @default_language = "ru"
      @default_voice = "nova"
      @max_context_messages = 20
      @system_prompt = nil
      @logger = nil
      @silence_duration = 500 # ms before end_of_speech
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
