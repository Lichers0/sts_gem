# Конфигурация

## Опции инициализатора

```ruby
StsBridge.configure do |config|
  # OpenAI API ключ (обязательно)
  config.openai_api_key = ENV["OPENAI_API_KEY"]

  # STT модель
  # Варианты: gpt-4o-mini-transcribe (рекомендуется), whisper-1, gpt-4o-transcribe
  config.whisper_model = "gpt-4o-mini-transcribe"

  # LLM модель для режимов voice_to_text и voice_to_voice
  config.chat_model = "gpt-4o-mini"

  # TTS модель
  # Варианты: tts-1 (быстрая), tts-1-hd (качественная)
  config.tts_model = "tts-1"

  # Голос по умолчанию
  # Варианты: alloy, ash, coral, echo, fable, onyx, nova, sage, shimmer
  config.default_voice = "nova"

  # Язык по умолчанию для STT
  config.default_language = "ru"

  # Системный промпт для LLM
  config.system_prompt = "Ты полезный голосовой ассистент."

  # Максимум сообщений в контексте разговора
  config.max_context_messages = 20

  # Кастомный логгер (опционально)
  config.logger = Rails.logger
end
```

## Переменные окружения

| Переменная | Описание |
|------------|----------|
| `OPENAI_API_KEY` | OpenAI API ключ (обязательно) |
