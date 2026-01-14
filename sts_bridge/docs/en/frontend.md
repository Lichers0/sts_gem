# Frontend Integration

StsBridge provides React hooks for easy integration with your components.

## Installation

After running `rails generate sts_bridge:install`, hooks are available at:

```javascript
import { useVAD, useVoiceChannel, useAudioPlayer } from './sts_bridge/hooks'
```

## Hooks

### useVoiceChannel

WebSocket connection to VoiceChannel.

```javascript
const {
  state,              // 'idle' | 'listening' | 'processing' | 'speaking'
  connectionStatus,   // 'disconnected' | 'connecting' | 'connected' | 'rejected'
  audioQueue,         // Array of audio chunks to play
  chunksSent,         // Number of audio chunks sent
  lastError,          // Last error message
  sendAudio,          // (chunk: ArrayBuffer) => void
  endSpeech,          // () => void
  stopGeneration,     // () => void - interrupt/barge-in
  clearAudioQueue,    // () => void
  setLanguage,        // (lang: string) => void
  speak,              // (text: string) => void - speak_only mode
  generate,           // (prompt: string) => void - text_to_voice mode
  consumeAudio,       // () => ArrayBuffer | null
  resetChunkCounter   // () => void
} = useVoiceChannel({
  language: 'en',           // Default language
  sessionId: 'optional-id', // Custom session ID
  channelName: 'VoiceChannel', // Channel class name
  onEvent: (event, payload) => { ... }  // Event callback
})
```

**Events:**
- `session_ready` - Connection established
- `state` - State changed
- `transcript_partial` - Partial transcription
- `user_message` - Final user message
- `assistant_message` - AI response
- `generation_stopped` - Barge-in occurred
- `error` - Error occurred

### useVAD

Voice Activity Detection - captures audio and detects speech.

```javascript
const {
  isRecording,    // boolean - microphone active
  isSpeaking,     // boolean - speech detected
  audioLevel,     // number 0-100 - current volume
  error,          // string | null - error message
  startRecording, // () => Promise<void>
  stopRecording   // () => void
} = useVAD({
  onSpeechStart: () => { ... },        // Called when speech starts
  onAudioChunk: (chunk) => { ... },    // Called with each audio chunk
  onSpeechEnd: () => { ... },          // Called when speech ends
  config: {                            // Optional overrides
    sampleRate: 16000,
    chunkDuration: 300,
    silenceThreshold: 0.01,
    silenceDuration: 1000,
    minSpeechDuration: 250
  }
})
```

### useAudioPlayer

Plays audio chunks from the server.

```javascript
const {
  isPlaying,  // boolean - currently playing
  enqueue,    // (chunk: ArrayBuffer) => void
  stop,       // () => void
  clear       // () => void
} = useAudioPlayer({
  onPlaybackStart: () => { ... },
  onPlaybackEnd: () => { ... }
})
```

## Complete Example

```jsx
import { useState, useEffect, useCallback } from 'react'
import { useVAD, useVoiceChannel, useAudioPlayer } from './sts_bridge/hooks'

function VoiceChat() {
  const [messages, setMessages] = useState([])
  const [partialText, setPartialText] = useState('')
  const [isThinking, setIsThinking] = useState(false)

  // Handle events from server
  const handleEvent = useCallback((event, payload) => {
    switch (event) {
      case 'transcript_partial':
        setPartialText(payload.text)
        break
      case 'user_message':
        setMessages(prev => [...prev, { role: 'user', text: payload.text }])
        setPartialText('')
        setIsThinking(true)
        break
      case 'assistant_message':
        setMessages(prev => [...prev, { role: 'assistant', text: payload.text }])
        setIsThinking(false)
        break
      case 'generation_stopped':
        setIsThinking(false)
        break
    }
  }, [])

  // WebSocket connection
  const {
    state,
    connectionStatus,
    sendAudio,
    endSpeech,
    stopGeneration,
    audioQueue,
    clearAudioQueue
  } = useVoiceChannel({
    language: 'en',
    onEvent: handleEvent
  })

  // Voice activity detection
  const {
    isRecording,
    isSpeaking,
    audioLevel,
    startRecording,
    stopRecording
  } = useVAD({
    onAudioChunk: sendAudio,
    onSpeechEnd: endSpeech
  })

  // Audio playback
  const { isPlaying, enqueue, stop: stopPlayback } = useAudioPlayer({
    onPlaybackStart: () => console.log('Playing...'),
    onPlaybackEnd: () => console.log('Playback finished')
  })

  // Play audio chunks as they arrive
  useEffect(() => {
    if (audioQueue.length > 0) {
      const chunk = audioQueue[0]
      clearAudioQueue()
      enqueue(chunk)
    }
  }, [audioQueue, enqueue, clearAudioQueue])

  // Barge-in: stop playback and start recording
  const handleBargeIn = useCallback(() => {
    stopPlayback()
    stopGeneration()
    startRecording()
  }, [stopPlayback, stopGeneration, startRecording])

  return (
    <div className="voice-chat">
      {/* Status */}
      <div className="status">
        Connection: {connectionStatus} | State: {state}
      </div>

      {/* Messages */}
      <div className="messages">
        {messages.map((msg, i) => (
          <div key={i} className={`message ${msg.role}`}>
            {msg.text}
          </div>
        ))}
        {partialText && (
          <div className="message user partial">{partialText}...</div>
        )}
        {isThinking && (
          <div className="thinking">Thinking...</div>
        )}
      </div>

      {/* Audio level indicator */}
      {isRecording && (
        <div className="audio-level" style={{ width: `${audioLevel}%` }} />
      )}

      {/* Controls */}
      <div className="controls">
        {isPlaying ? (
          <button onClick={handleBargeIn}>
            Interrupt
          </button>
        ) : (
          <button
            onClick={isRecording ? stopRecording : startRecording}
            disabled={connectionStatus !== 'connected'}
          >
            {isRecording ? 'Stop' : 'Start Recording'}
          </button>
        )}
      </div>
    </div>
  )
}

export default VoiceChat
```

## Speak-Only Mode

For text-to-speech without voice input:

```jsx
function TextToSpeech() {
  const [text, setText] = useState('')
  const { speak, audioQueue } = useVoiceChannel({ language: 'en' })
  const { enqueue, isPlaying } = useAudioPlayer({})

  useEffect(() => {
    if (audioQueue.length > 0) {
      enqueue(audioQueue[0])
    }
  }, [audioQueue])

  return (
    <div>
      <textarea value={text} onChange={e => setText(e.target.value)} />
      <button onClick={() => speak(text)} disabled={isPlaying}>
        Speak
      </button>
    </div>
  )
}
```

## Push-to-Talk Mode

For manual control instead of VAD:

```jsx
function PushToTalk() {
  const { sendAudio, endSpeech } = useVoiceChannel({ language: 'en' })
  const [mediaRecorder, setMediaRecorder] = useState(null)

  const startRecording = async () => {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true })
    const recorder = new MediaRecorder(stream)

    recorder.ondataavailable = (e) => {
      // Convert to ArrayBuffer and send
      e.data.arrayBuffer().then(sendAudio)
    }

    recorder.start(300) // Send chunks every 300ms
    setMediaRecorder(recorder)
  }

  const stopRecording = () => {
    mediaRecorder?.stop()
    endSpeech()
    setMediaRecorder(null)
  }

  return (
    <button
      onMouseDown={startRecording}
      onMouseUp={stopRecording}
      onMouseLeave={stopRecording}
    >
      Hold to Talk
    </button>
  )
}
```

## Legacy BridgeClient

For vanilla JS or non-React projects:

```javascript
import { BridgeClient, AudioPlayer } from './sts_bridge'

const player = new AudioPlayer()

const client = new BridgeClient({
  mode: 'voice_to_voice',
  recordingMode: 'vad',
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => player.enqueue(chunk)
})

client.connect()
```
