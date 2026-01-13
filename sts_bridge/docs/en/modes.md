# Pipeline Modes

## transcribe_only

Audio → STT → Callback

Use when you only need to convert speech to text.

```javascript
const client = new BridgeClient({
  mode: 'transcribe_only',
  onTranscript: (text) => console.log('Transcript:', text)
})
```

## voice_to_text

Audio → STT → LLM → Callback

Use when you need AI response as text (no audio).

```javascript
const client = new BridgeClient({
  mode: 'voice_to_text',
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text)
})
```

## voice_to_voice

Audio → STT → LLM → TTS → Callback

Full voice assistant experience.

```javascript
const client = new BridgeClient({
  mode: 'voice_to_voice',
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})
```

## speak_only

Text → TTS → Callback

Use when you only need text-to-speech.

```javascript
const client = new BridgeClient({
  mode: 'speak_only',
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})

client.speak('Hello, world!')
```
