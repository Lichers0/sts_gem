# Configuration

## Initializer Options

```ruby
StsBridge.configure do |config|
  # OpenAI API key (required)
  config.openai_api_key = ENV["OPENAI_API_KEY"]

  # STT model
  # Options: gpt-4o-mini-transcribe (recommended), whisper-1, gpt-4o-transcribe
  config.whisper_model = "gpt-4o-mini-transcribe"

  # LLM model for voice_to_text and voice_to_voice modes
  config.chat_model = "gpt-4o-mini"

  # TTS model
  # Options: tts-1 (fast), tts-1-hd (quality)
  config.tts_model = "tts-1"

  # Default voice
  # Options: alloy, ash, coral, echo, fable, onyx, nova, sage, shimmer
  config.default_voice = "nova"

  # Default language for STT
  config.default_language = "ru"

  # System prompt for LLM
  config.system_prompt = "You are a helpful voice assistant."

  # Max messages in conversation context
  config.max_context_messages = 20

  # Custom logger (optional)
  config.logger = Rails.logger
end
```

## Environment Variables

| Variable | Description |
|----------|-------------|
| `OPENAI_API_KEY` | OpenAI API key (required) |
