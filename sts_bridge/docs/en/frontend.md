# Frontend Integration

## Vanilla JS

```javascript
import { BridgeClient, AudioPlayer } from './sts_bridge'

const player = new AudioPlayer()

const client = new BridgeClient({
  mode: 'voice_to_voice',
  recordingMode: 'push_to_talk', // or 'vad'
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => player.enqueue(chunk),
  onStateChange: (state) => console.log('State:', state)
})

client.connect()

// Push-to-talk
button.onmousedown = () => client.startRecording()
button.onmouseup = () => client.stopRecording()
```

## React Hooks

### useBridge (all-in-one)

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
      <p>State: {state}</p>
      <p>You: {transcript}</p>
      <p>AI: {response}</p>
      <button
        onMouseDown={startRecording}
        onMouseUp={stopRecording}
      >
        Hold to talk
      </button>
    </div>
  )
}
```

## Recording Modes

### VAD (default)

Automatically detects speech and sends when user stops talking.

```javascript
const client = new BridgeClient({
  recordingMode: 'vad'
})
```

### Push-to-talk

Manual control - call `stopRecording()` to send.

```javascript
const client = new BridgeClient({
  recordingMode: 'push_to_talk'
})
```

## States

| State | Description |
|-------|-------------|
| `disconnected` | Not connected to server |
| `connecting` | Establishing connection |
| `connected` | Connected, waiting for ready |
| `idle` | Ready, not recording |
| `recording` | Recording audio |
| `processing` | Waiting for AI response |
| `speaking` | Playing audio response |
