# StsBridge

Мост голос-текст и текст-голос для Rails приложений с модульной архитектурой.

## Возможности

- **Модульная архитектура** — используйте только нужное:
  - STT (Speech-to-Text) — распознавание речи
  - LLM (Language Model) — языковая модель
  - TTS (Text-to-Speech) — синтез речи
  - Barge-in — обработка прерываний

- **Режимы работы** (автоопределение):
  - `voice_to_voice` — Аудио → Текст → LLM → Аудио (полный цикл)
  - `voice_to_text` — Аудио → Текст → Ответ LLM
  - `transcribe_only` — Аудио → Текст
  - `speak_only` — Текст → Аудио
  - `text_to_voice` — Текст → LLM → Аудио

- **Управление сессиями:**
  - State machine (idle → listening → processing → speaking)
  - История сообщений с контекстом
  - Подключаемое хранилище (InMemory, Redis)

- **Frontend хуки:**
  - `useVAD` — определение голосовой активности
  - `useVoiceChannel` — WebSocket соединение
  - `useAudioPlayer` — воспроизведение аудио

## Быстрый старт

```bash
# Добавить в Gemfile
gem 'sts_bridge'

# Установить
bundle install
rails generate sts_bridge:install

# Установить API ключ
export OPENAI_API_KEY=your_key
```

## Базовое использование

### Backend (Rails Channel)

```ruby
# app/channels/voice_channel.rb
class VoiceChannel < StsBridge::Rails::VoiceChannel
end
```

Это всё! Полная функциональность voice-to-voice из коробки.

### Frontend (React)

```jsx
import { useVAD, useVoiceChannel, useAudioPlayer } from './sts_bridge/hooks'

function VoiceChat() {
  const [messages, setMessages] = useState([])

  const handleEvent = (event, payload) => {
    if (event === 'user_message') {
      setMessages(prev => [...prev, { role: 'user', text: payload.text }])
    }
    if (event === 'assistant_message') {
      setMessages(prev => [...prev, { role: 'assistant', text: payload.text }])
    }
  }

  const { sendAudio, endSpeech, audioQueue } = useVoiceChannel({
    language: 'ru',
    onEvent: handleEvent
  })

  const { startRecording, stopRecording, isRecording } = useVAD({
    onAudioChunk: sendAudio,
    onSpeechEnd: endSpeech
  })

  const { enqueue, isPlaying } = useAudioPlayer({})

  // Воспроизведение аудио по мере поступления
  useEffect(() => {
    if (audioQueue.length > 0) {
      const chunk = audioQueue[0]
      enqueue(chunk)
    }
  }, [audioQueue])

  return (
    <div>
      <button onClick={isRecording ? stopRecording : startRecording}>
        {isRecording ? 'Стоп' : 'Старт'}
      </button>
      {messages.map((m, i) => (
        <div key={i}>{m.role}: {m.text}</div>
      ))}
    </div>
  )
}
```

## Документация

- [Установка](installation.md)
- [Конфигурация](configuration.md)
- [Модульная архитектура](architecture.md)
- [Интеграция фронтенда](frontend.md)
- [Кастомизация](customization.md)
