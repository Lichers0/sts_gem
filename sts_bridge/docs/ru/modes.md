# Режимы Pipeline

## transcribe_only

Аудио → STT → Callback

Используйте, когда нужно только преобразовать речь в текст.

```javascript
const client = new BridgeClient({
  mode: 'transcribe_only',
  onTranscript: (text) => console.log('Транскрипт:', text)
})
```

## voice_to_text

Аудио → STT → LLM → Callback

Используйте, когда нужен ответ AI в виде текста (без аудио).

```javascript
const client = new BridgeClient({
  mode: 'voice_to_text',
  onTranscript: (text) => console.log('Пользователь:', text),
  onResponse: (text) => console.log('AI:', text)
})
```

## voice_to_voice

Аудио → STT → LLM → TTS → Callback

Полноценный голосовой ассистент.

```javascript
const client = new BridgeClient({
  mode: 'voice_to_voice',
  onTranscript: (text) => console.log('Пользователь:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})
```

## speak_only

Текст → TTS → Callback

Используйте, когда нужен только синтез речи.

```javascript
const client = new BridgeClient({
  mode: 'speak_only',
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})

client.speak('Привет, мир!')
```
