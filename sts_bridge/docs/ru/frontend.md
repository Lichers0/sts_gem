# Интеграция фронтенда

## Vanilla JS

```javascript
import { BridgeClient, AudioPlayer } from './sts_bridge'

const player = new AudioPlayer()

const client = new BridgeClient({
  mode: 'voice_to_voice',
  recordingMode: 'push_to_talk', // или 'vad'
  onTranscript: (text) => console.log('Пользователь:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => player.enqueue(chunk),
  onStateChange: (state) => console.log('Состояние:', state)
})

client.connect()

// Push-to-talk
button.onmousedown = () => client.startRecording()
button.onmouseup = () => client.stopRecording()
```

## React Hooks

### useBridge (всё в одном)

```jsx
import { useBridge } from './sts_bridge/hooks'

function VoiceChat() {
  const {
    state,
    transcript,
    response,
    startRecording,
    stopRecording
  } = useBridge({ mode: 'voice_to_voice' })

  return (
    <div>
      <p>Состояние: {state}</p>
      <p>Вы: {transcript}</p>
      <p>AI: {response}</p>
      <button
        onMouseDown={startRecording}
        onMouseUp={stopRecording}
      >
        Удерживайте для записи
      </button>
    </div>
  )
}
```

## Режимы записи

### VAD (по умолчанию)

Автоматически определяет речь и отправляет, когда пользователь замолкает.

```javascript
const client = new BridgeClient({
  recordingMode: 'vad'
})
```

### Push-to-talk

Ручное управление - вызовите `stopRecording()` для отправки.

```javascript
const client = new BridgeClient({
  recordingMode: 'push_to_talk'
})
```

## Состояния

| Состояние | Описание |
|-----------|----------|
| `disconnected` | Не подключён к серверу |
| `connecting` | Устанавливается соединение |
| `connected` | Подключён, ожидание готовности |
| `idle` | Готов, не записывает |
| `recording` | Запись аудио |
| `processing` | Ожидание ответа AI |
| `speaking` | Воспроизведение аудио ответа |
