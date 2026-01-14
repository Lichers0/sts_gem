# StsBridge

Voice-to-text and text-to-voice bridge for Rails applications with composable architecture.

## Features

- **Composable Architecture** - use only what you need:
  - STT (Speech-to-Text)
  - LLM (Language Model)
  - TTS (Text-to-Speech)
  - Barge-in (interruption handling)

- **Multiple Modes** (auto-detected):
  - `voice_to_voice` - Audio → Text → LLM → Audio (full cycle)
  - `voice_to_text` - Audio → Text → LLM Response
  - `transcribe_only` - Audio → Text
  - `speak_only` - Text → Audio
  - `text_to_voice` - Text → LLM → Audio

- **Session Management:**
  - State machine (idle → listening → processing → speaking)
  - Message history with context
  - Pluggable storage (InMemory, Redis)

- **Frontend Hooks:**
  - `useVAD` - Voice Activity Detection
  - `useVoiceChannel` - WebSocket communication
  - `useAudioPlayer` - Audio playback

## Quick Start

```bash
# Add to Gemfile
gem 'sts_bridge'

# Install
bundle install
rails generate sts_bridge:install

# Set API key
export OPENAI_API_KEY=your_key
```

## Basic Usage

### Backend (Rails Channel)

```ruby
# app/channels/voice_channel.rb
class VoiceChannel < StsBridge::Rails::VoiceChannel
end
```

That's it! Full voice-to-voice functionality out of the box.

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
    language: 'en',
    onEvent: handleEvent
  })

  const { startRecording, stopRecording, isRecording } = useVAD({
    onAudioChunk: sendAudio,
    onSpeechEnd: endSpeech
  })

  const { enqueue, isPlaying } = useAudioPlayer({})

  // Play audio chunks as they arrive
  useEffect(() => {
    if (audioQueue.length > 0) {
      const chunk = audioQueue[0]
      enqueue(chunk)
    }
  }, [audioQueue])

  return (
    <div>
      <button onClick={isRecording ? stopRecording : startRecording}>
        {isRecording ? 'Stop' : 'Start'}
      </button>
      {messages.map((m, i) => (
        <div key={i}>{m.role}: {m.text}</div>
      ))}
    </div>
  )
}
```

## Documentation

- [Installation](installation.md)
- [Configuration](configuration.md)
- [Composable Architecture](architecture.md)
- [Frontend Integration](frontend.md)
- [Customization](customization.md)
