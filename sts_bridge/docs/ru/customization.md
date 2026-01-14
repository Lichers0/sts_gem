# Кастомизация

## Кастомизация VoiceChannel

### Базовое использование

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
end
```

### Доступные методы для переопределения

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
  # Свой session ID (по умолчанию: params[:session_id] или UUID)
  def session_id
    current_user&.id || super
  end

  # Свой язык (по умолчанию: params[:language] или из конфига)
  def language
    params[:language] || current_user&.preferred_language || 'ru'
  end

  # Свой STT провайдер (по умолчанию: nil = из конфига)
  def stt_provider
    MyCustomSTT.new
  end

  # Свой LLM провайдер
  def llm_provider
    MyCustomLLM.new(model: 'gpt-4')
  end

  # Свой TTS провайдер
  def tts_provider
    MyCustomTTS.new(voice: 'alloy')
  end

  # Включить/выключить barge-in (по умолчанию: true)
  def barge_in_enabled?
    params[:allow_interrupt] != 'false'
  end

  # Опции оркестратора
  def orchestrator_options
    {
      min_tts_words: 8,    # Минимум слов перед TTS
      threaded: true       # Генерация в фоновом потоке
    }
  end
end
```

## Отключение функций

### Только транскрибация (без ответа ИИ)

```ruby
class TranscribeChannel < StsBridge::Rails::VoiceChannel
  def llm_provider
    nil  # Нет LLM = только транскрибация
  end

  def tts_provider
    nil  # Нет TTS
  end
end
```

### Только озвучка текста

```ruby
class SpeakChannel < StsBridge::Rails::VoiceChannel
  def stt_provider
    nil  # Нет STT
  end

  def llm_provider
    nil  # Нет LLM
  end

  # Остаётся только TTS — режим speak_only
end
```

### Без прерываний

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
  def barge_in_enabled?
    false
  end
end
```

## Использование Orchestrator напрямую

Для не-Rails или кастомных реализаций:

```ruby
class MyVoiceService
  def initialize(user)
    @session = StsBridge::Session::Manager.create(
      language: user.language,
      metadata: { user_id: user.id }
    )

    @orchestrator = StsBridge::Orchestrator.new(
      session: @session,
      broadcaster: method(:handle_event),
      stt: StsBridge::Providers::OpenAI::STT.new,
      llm: StsBridge::Providers::OpenAI::LLM.new,
      tts: StsBridge::Providers::OpenAI::TTS.new
    )
  end

  def process_audio(chunk)
    if @session.current_state == :idle
      @session.state_machine.trigger(:voice_started)
    end
    @orchestrator.process_audio(chunk)
  end

  def end_speech
    @orchestrator.finalize_speech
  end

  private

  def handle_event(event, payload)
    case event
    when :user_message
      puts "Пользователь: #{payload[:text]}"
    when :assistant_message
      puts "ИИ: #{payload[:text]}"
    when :audio_chunk
      play_audio(payload)
    end
  end
end
```

## Свои провайдеры

### Свой STT провайдер

```ruby
class MySTT < StsBridge::Providers::Base::STT
  def start_stream(language:)
    { language: language, chunks: [] }
  end

  def push_audio(handle, chunk)
    handle[:chunks] << chunk
  end

  def finalize(handle)
    audio = handle[:chunks].join
    # ... ваша логика транскрибации
    "Распознанный текст"
  end
end
```

### Свой LLM провайдер

```ruby
class MyLLM < StsBridge::Providers::Base::LLM
  def stream_completion(messages:, on_chunk:)
    response = call_my_api(messages)
    response.each_chunk do |chunk|
      on_chunk.call(chunk)
    end
  end

  def cancel!
    @cancelled = true
  end
end
```

### Свой TTS провайдер

```ruby
class MyTTS < StsBridge::Providers::Base::TTS
  def synthesize(text:, voice:, language:)
    Enumerator.new do |y|
      audio = call_my_tts_api(text, voice, language)
      audio.each_chunk { |chunk| y << chunk }
    end
  end

  def cancel!
    @cancelled = true
  end
end
```

## Кастомизация фронтенда

### Свои настройки VAD

```javascript
const { startRecording } = useVAD({
  onAudioChunk: sendAudio,
  onSpeechEnd: endSpeech,
  config: {
    sampleRate: 16000,
    chunkDuration: 300,      // мс на чанк
    silenceThreshold: 0.01,  // порог амплитуды
    silenceDuration: 1000,   // мс тишины до конца
    minSpeechDuration: 250   // мс для подтверждения речи
  }
})
```

### Своё имя канала

```javascript
const { sendAudio } = useVoiceChannel({
  language: 'ru',
  channelName: 'MyVoiceChannel',
  sessionId: 'my-session-123'
})
```
