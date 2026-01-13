# sts_bridge Gem — Design Document

**Version:** 1.0
**Date:** 2026-01-13

---

## 1. Overview

| Parameter | Value |
|-----------|-------|
| Gem name | `sts_bridge` |
| Interface | WebSocket (ActionCable) |
| Providers (MVP) | OpenAI (Whisper, GPT-4o-mini, TTS-1) |
| Frontend | Vanilla JS + React hooks |
| Recording modes | VAD (auto) + Push-to-talk (manual) |
| Storage | Callbacks only, gem does not persist data |

---

## 2. Architecture

```
+----------------------------------------------------------+
|                      sts_bridge gem                       |
+----------------------------------------------------------+
|                                                           |
|  +---------------+              +---------------+         |
|  | Voice Input   |              | Text Output   |         |
|  |               |              |               |         |
|  | Audio -> STT  |              | Text -> TTS   |         |
|  |      |        |              |      |        |         |
|  |      v        |              |      v        |         |
|  |   Callback    |              |   Callback    |         |
|  |  (transcript) |              |   (audio)     |         |
|  +---------------+              +---------------+         |
|                                                           |
|  +--------------------------------------------------+    |
|  |            Pipeline (optional)                    |    |
|  |  Audio -> STT -> [LLM] -> [TTS] -> Callbacks     |    |
|  +--------------------------------------------------+    |
|                                                           |
+----------------------------------------------------------+
|  Providers: OpenAI (Whisper, GPT-4o-mini, TTS)           |
+----------------------------------------------------------+
```

Two independent building blocks plus combined pipeline. Can be used separately or together.

---

## 3. Pipeline Modes

| Mode | Flow | Callbacks |
|------|------|-----------|
| `transcribe_only` | Audio -> STT | `on_transcript(text)` |
| `voice_to_text` | Audio -> STT -> LLM | `on_transcript(text)`, `on_response(text)` |
| `voice_to_voice` | Audio -> STT -> LLM -> TTS | `on_transcript`, `on_response`, `on_audio(chunk)` |
| `speak_only` | Text -> TTS | `on_audio(chunk)` |

---

## 4. Configuration

```ruby
# config/initializers/sts_bridge.rb
StsBridge.configure do |config|
  config.openai_api_key = ENV["OPENAI_API_KEY"]

  # Models
  config.whisper_model = "whisper-1"
  config.chat_model = "gpt-4o-mini"
  config.tts_model = "tts-1"
  config.tts_voice = "nova"
end
```

---

## 5. Backend Usage

```ruby
# app/channels/voice_channel.rb
class VoiceChannel < ApplicationCable::Channel
  def subscribed
    @bridge = StsBridge::Channel.new(
      mode: params[:mode],
      on_transcript: ->(text) { transmit(type: "transcript", text: text) },
      on_response: ->(text) { transmit(type: "response", text: text) },
      on_audio: ->(chunk) { transmit(type: "audio", data: chunk) }
    )
  end

  def receive(data)
    case data["type"]
    when "audio_chunk"
      @bridge.push_audio(data["audio"])
    when "end_of_speech"
      @bridge.finalize
    when "speak"
      @bridge.speak(data["text"])
    when "stop"
      @bridge.stop
    end
  end

  def unsubscribed
    @bridge&.disconnect
  end
end
```

---

## 6. Frontend Architecture

### 6.1 Vanilla JS — Base Class

```javascript
// sts_bridge/client.js
class BridgeClient {
  constructor(options = {}) {
    this.mode = options.mode || "voice_to_voice"
    this.recordingMode = options.recordingMode || "vad" // "vad" | "push_to_talk"
    this.onTranscript = options.onTranscript || (() => {})
    this.onResponse = options.onResponse || (() => {})
    this.onAudio = options.onAudio || (() => {})
    this.onStateChange = options.onStateChange || (() => {})
  }

  // Connection
  connect() { }
  disconnect() { }

  // Voice Input
  startRecording() { }
  stopRecording() { }  // for push_to_talk

  // Text Output
  speak(text) { }
  stopSpeaking() { }

  // State
  getState() { } // "idle" | "recording" | "processing" | "speaking"
}
```

### 6.2 React Hooks

```javascript
// useVoiceInput.js
function useVoiceInput(client) {
  const [isRecording, setIsRecording] = useState(false)
  const [transcript, setTranscript] = useState("")

  const start = () => client.startRecording()
  const stop = () => client.stopRecording()

  return { isRecording, transcript, start, stop }
}

// useVoiceOutput.js
function useVoiceOutput(client) {
  const [isSpeaking, setIsSpeaking] = useState(false)

  const speak = (text) => client.speak(text)
  const stop = () => client.stopSpeaking()

  return { isSpeaking, speak, stop }
}

// useBridge.js — main hook
function useBridge(options) {
  const client = useMemo(() => new BridgeClient(options), [])
  const input = useVoiceInput(client)
  const output = useVoiceOutput(client)
  const [state, setState] = useState("idle")

  return { client, input, output, state }
}
```

### 6.3 Usage Example

```jsx
function MyVoiceUI() {
  const { input, output, state } = useBridge({
    mode: "voice_to_voice",
    recordingMode: "push_to_talk"
  })

  return (
    <div>
      <button onMouseDown={input.start} onMouseUp={input.stop}>
        Hold to talk
      </button>
      <p>Transcript: {input.transcript}</p>
      <p>State: {state}</p>
    </div>
  )
}
```

---

## 7. File Structure

```
sts_bridge/
├── sts_bridge.gemspec
├── Gemfile
├── LICENSE.txt
├── README.md
│
├── lib/
│   ├── sts_bridge.rb                    # Entry point
│   │
│   ├── sts_bridge/
│   │   ├── version.rb
│   │   ├── configuration.rb
│   │   ├── errors.rb
│   │   │
│   │   ├── channel.rb                   # Main class for ActionCable
│   │   │
│   │   ├── pipeline/
│   │   │   ├── base.rb                  # Base pipeline
│   │   │   ├── transcribe_only.rb       # Audio -> STT
│   │   │   ├── voice_to_text.rb         # Audio -> STT -> LLM
│   │   │   ├── voice_to_voice.rb        # Audio -> STT -> LLM -> TTS
│   │   │   └── speak_only.rb            # Text -> TTS
│   │   │
│   │   ├── providers/
│   │   │   ├── base/
│   │   │   │   ├── stt.rb
│   │   │   │   ├── llm.rb
│   │   │   │   └── tts.rb
│   │   │   └── openai/
│   │   │       ├── stt.rb               # Whisper
│   │   │       ├── llm.rb               # GPT-4o-mini
│   │   │       └── tts.rb               # TTS-1
│   │   │
│   │   └── rails/
│   │       ├── engine.rb                # Rails Engine
│   │       └── generators/
│   │           └── install_generator.rb
│   │
│   └── generators/
│       └── sts_bridge/
│           └── install/
│               ├── install_generator.rb
│               └── templates/
│                   ├── initializer.rb.tt
│                   ├── voice_channel.rb.tt
│                   │
│                   └── frontend/
│                       ├── client.js
│                       ├── vad.js           # VAD logic
│                       ├── audio_player.js
│                       └── hooks/
│                           ├── useBridge.js
│                           ├── useVoiceInput.js
│                           └── useVoiceOutput.js
│
├── docs/
│   ├── en/
│   │   ├── README.md                    # Overview
│   │   ├── installation.md
│   │   ├── configuration.md
│   │   ├── modes.md                     # Pipeline modes
│   │   ├── frontend.md                  # JS/React usage
│   │   ├── callbacks.md
│   │   └── examples.md
│   │
│   └── ru/
│       ├── README.md
│       ├── installation.md
│       ├── configuration.md
│       ├── modes.md
│       ├── frontend.md
│       ├── callbacks.md
│       └── examples.md
│
└── spec/
    ├── spec_helper.rb
    ├── sts_bridge/
    │   ├── channel_spec.rb
    │   ├── configuration_spec.rb
    │   └── pipeline/
    │       ├── transcribe_only_spec.rb
    │       ├── voice_to_text_spec.rb
    │       └── voice_to_voice_spec.rb
    └── integration/
        └── full_flow_spec.rb
```

---

## 8. Generator Output

After `rails g sts_bridge:install`:

```
app/
├── channels/
│   └── voice_channel.rb          # Generated channel
└── frontend/
    └── sts_bridge/
        ├── client.js
        ├── vad.js
        ├── audio_player.js
        └── hooks/
            ├── useBridge.js
            ├── useVoiceInput.js
            └── useVoiceOutput.js

config/
└── initializers/
    └── sts_bridge.rb             # Configuration
```

---

## 9. WebSocket Protocol

### Client -> Server

| Event | Payload | Description |
|-------|---------|-------------|
| `audio_chunk` | `{ audio: base64 }` | Audio from microphone |
| `end_of_speech` | `{}` | VAD/manual: user finished speaking |
| `speak` | `{ text: string }` | Request TTS for text |
| `stop` | `{}` | Stop current operation |

### Server -> Client

| Event | Payload | Description |
|-------|---------|-------------|
| `transcript` | `{ text }` | STT result |
| `response` | `{ text }` | LLM response |
| `audio` | `{ data: base64 }` | TTS audio chunk |
| `state` | `{ state }` | State change notification |
| `error` | `{ message }` | Error notification |

---

## 10. Recording Modes

### VAD (Voice Activity Detection)
- Automatic speech detection using Silero VAD
- Sends `end_of_speech` automatically on pause
- Best for hands-free usage

### Push-to-talk
- Manual control via `startRecording()` / `stopRecording()`
- User decides when to send
- Best for noisy environments or precise control

---

## 11. Future Considerations

- Additional providers (Deepgram, ElevenLabs, Google, Azure)
- Redis session storage for scaling
- AnyCable support
- Streaming STT (real-time transcription)
- Multi-language support configuration
