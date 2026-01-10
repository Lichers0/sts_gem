# Real-time Voice AI Assistant — Design Document

**Version:** 1.0
**Date:** 2026-01-10

---

## 1. Overview

| Parameter | Value |
|-----------|-------|
| Stack | Rails 8 + ActionCable + React |
| Providers (MVP) | OpenAI (Whisper + GPT-4o-mini + TTS) |
| Architecture | Pluggable, isolated module for future gem |
| Sessions (MVP) | Up to 10, in-memory |
| Target Latency | < 2000ms end-to-end |

---

## 2. Architecture

```
+-------------------------------------------------------------+
|                        Frontend                              |
|  React + Web Audio API + Silero VAD (ONNX)                  |
+---------------------+---------------------------------------+
                      | WebSocket (ActionCable)
                      v
+-------------------------------------------------------------+
|                    Rails 8 Backend                           |
|                                                              |
|  +----------------+      +--------------------------------+  |
|  |  VoiceChannel  |----->|  lib/sts_voice/ (future gem)  |  |
|  |  (thin adapter)|      |                                |  |
|  +----------------+      |  +-------------------------+   |  |
|                          |  | Protocol::Handler       |   |  |
|                          |  +-----------+-------------+   |  |
|                          |              v                 |  |
|                          |  +-------------------------+   |  |
|                          |  | Pipeline::Orchestrator  |   |  |
|                          |  | + BargeInHandler        |   |  |
|                          |  +-----------+-------------+   |  |
|                          |              v                 |  |
|                          |  +-------------------------+   |  |
|                          |  | Providers (Pluggable)   |   |  |
|                          |  | STT --> LLM --> TTS     |   |  |
|                          |  +-------------------------+   |  |
|                          +--------------------------------+  |
+-------------------------------------------------------------+
```

---

## 3. File Structure

```
app/
├── channels/
│   └── voice_channel.rb              # Thin adapter (~30 lines)
└── frontend/
    ├── components/
    │   └── VoiceChat/
    │       ├── index.jsx
    │       ├── AudioRecorder.jsx
    │       ├── AudioPlayer.jsx
    │       ├── StatusIndicator.jsx
    │       └── TranscriptLog.jsx
    └── hooks/
        ├── useVoiceChannel.js
        ├── useVAD.js
        └── useAudioPlayer.js

lib/
└── sts_voice/                        # Isolated module (future gem)
    ├── sts_voice.rb
    ├── configuration.rb
    ├── errors.rb
    │
    ├── session/
    │   ├── state.rb
    │   ├── state_machine.rb
    │   ├── manager.rb
    │   └── redis_store.rb            # Phase 2
    │
    ├── pipeline/
    │   ├── orchestrator.rb
    │   └── barge_in_handler.rb
    │
    ├── providers/
    │   ├── base/
    │   │   ├── stt.rb
    │   │   ├── llm.rb
    │   │   └── tts.rb
    │   └── openai/
    │       ├── whisper.rb
    │       ├── chat.rb
    │       └── tts.rb
    │
    └── protocol/
        ├── messages.rb
        └── handler.rb

public/
└── audio-processor.js                # AudioWorklet
```

---

## 4. Data Flow

```
+----------------------------------------------------------------------+
|                           USER SPEAKING                               |
+----------------------------------------------------------------------+
        |
        v
+---------------+    audio chunks     +---------------+
|  Microphone   | ------------------> |  VAD (Silero) |
+---------------+                     +-------+-------+
                                              |
                    +-------------------------+-------------------------+
                    |                         v                         |
                    |  +---------------------------------------------+  |
                    |  |              WebSocket                       |  |
                    |  |         audio_chunk (binary)                 |  |
                    |  +---------------------------------------------+  |
                    |                         |                         |
                    |                         v                         |
                    |  +---------------------------------------------+  |
                    |  |           STT (Whisper API)                  |  |
                    |  |     accumulate chunks -> finalize            |  |
                    |  +---------------------------------------------+  |
                    |                         |                         |
                    |                         v                         |
                    |               transcript_partial -----------------> UI
                    |                         |                         |
                    |                    end_of_speech                  |
                    |                         |                         |
                    |                         v                         |
                    |                  user_message --------------------> UI (log)
                    |                         |                         |
                    |                         v                         |
                    |  +---------------------------------------------+  |
                    |  |           LLM (GPT-4o-mini)                   |  |
                    |  |     stream chunks -> collect FULL response   |  |
                    |  +---------------------------------------------+  |
                    |                         |                         |
                    |                         v                         |
                    |               assistant_message ------------------> UI (log)
                    |               (full text)                         |  [SAVED]
                    |                         |                         |
                    |                         v                         |
                    |  +---------------------------------------------+  |
                    |  |           TTS (OpenAI TTS)                    |  |
                    |  |     synthesize by sentences                  |  |
                    |  +---------------------------------------------+  |
                    |                         |                         |
                    |                         v                         |
                    |                   audio_chunk --------------------> Speaker
                    |                    (binary)                       |
                    |                         |                         |
                    |                         v                         |
                    |    +---------------------------------------------+|
                    |    |  BARGE-IN? <---- stop_generation            ||
                    |    |     |                                       ||
                    |    |     v                                       ||
                    |    |  TTS.cancel! (LLM already finished)         ||
                    |    |  Full text remains in log                   ||
                    |    +---------------------------------------------+|
                    |                                                   |
                    +---------------------------------------------------+
```

---

## 5. State Machine

```
                         silence_timeout
                    +---------------------+
                    |                     |
                    v                     |
              +----------+  voice_started  +--------------+
              |   IDLE   | --------------->|  LISTENING   |
              +----------+                 +--------------+
                    ^                             |
                    |                             | end_of_speech
                    | audio_ended                 v
              +----------+   first_audio   +--------------+
              | SPEAKING | <---------------|  PROCESSING  |
              +----------+                 +--------------+
                    |                             ^
                    |         barge_in            |
                    +-----------------------------+
```

| State | Description |
|-------|-------------|
| `IDLE` | Waiting for voice input |
| `LISTENING` | Recording and transcribing speech |
| `PROCESSING` | LLM generating full response |
| `SPEAKING` | TTS playing response |

---

## 6. WebSocket Protocol

### Client -> Server

| Event | Payload | Description |
|-------|---------|-------------|
| `audio_chunk` | Base64 audio | Audio from microphone |
| `end_of_speech` | `{}` | VAD: user finished speaking |
| `stop_generation` | `{}` | Interrupt playback (barge-in) |
| `set_language` | `{ language }` | Change language |

### Server -> Client

| Event | Payload | Description |
|-------|---------|-------------|
| `session_ready` | `{ session_id, state }` | Session initialized |
| `transcript_partial` | `{ text }` | Interim STT result |
| `user_message` | `{ text }` | Final user transcript |
| `assistant_message` | `{ text }` | **Full** LLM response |
| `audio_chunk` | Binary | Audio for playback |
| `audio_ended` | `{}` | Playback finished |
| `generation_stopped` | `{ audio_interrupted }` | Barge-in triggered |

---

## 7. Barge-in (Interruption)

**Key principle:** Full response text is ALWAYS saved to log. Interruption only affects audio playback.

```
User: "Tell me about Ruby"

Assistant (text): "Ruby is a dynamic programming language
                   created in 1995. It's known for elegant
                   syntax and philosophy..."  <- SAVED FULLY

Assistant (audio): "Ruby is a dynami--" <- INTERRUPTED

User: "Stop, tell me about Python instead"
```

**Dialog log contains full response, even if audio was interrupted.**

---

## 8. Provider Interfaces

```ruby
# STT Interface
class Base::STT
  def start_stream(language:) -> handle
  def push_audio(handle, chunk)
  def on_partial(&block)
  def finalize(handle) -> transcript
end

# LLM Interface
class Base::LLM
  def stream_completion(messages:, on_chunk:)
  def cancel!
end

# TTS Interface
class Base::TTS
  def synthesize(text:, voice:, language:) -> Enumerator<audio_chunk>
  def cancel!
end
```

### Switching Providers

1. Create `lib/sts_voice/providers/deepgram/stt.rb`
2. In config: `config.stt_provider = Providers::Deepgram::STT`

---

## 9. UI Components

| Component | Responsibility |
|-----------|----------------|
| `VoiceChat` | Main container, state management |
| `TranscriptLog` | Dialog log (user + assistant messages) |
| `StatusIndicator` | IDLE / LISTENING / PROCESSING / SPEAKING |
| `AudioRecorder` | Record / interrupt button |
| `AudioPlayer` | Playback queue management |

| Hook | Responsibility |
|------|----------------|
| `useVoiceChannel` | WebSocket, events |
| `useVAD` | Silero VAD, speech detection |
| `useAudioPlayer` | Decoding, playback |

---

## 10. Phased Rollout

| Phase | Scope |
|-------|-------|
| **MVP** | ActionCable, OpenAI stack, in-memory sessions, RU only, 10 sessions |
| **Phase 2** | Redis sessions, AnyCable, RU/EN, 100 sessions |
| **Phase 3** | Extract gem, additional providers, analytics |

---

## 11. Configuration

```ruby
# config/initializers/sts_voice.rb
StsVoice.configure do |config|
  config.openai_api_key = Rails.application.credentials.dig(:openai, :api_key)

  config.whisper_model = "whisper-1"
  config.chat_model = "gpt-4o-mini"
  config.tts_model = "tts-1"

  config.default_language = "ru"
  config.default_voice = "nova"
  config.max_context_messages = 20

  config.system_prompt = <<~PROMPT
    You are a voice assistant. Keep responses brief and to the point.
    Use conversational style.
  PROMPT
end
```

---

## 12. Cost Estimate (1000 min/day)

| Service | Calculation | Cost |
|---------|-------------|------|
| Whisper API | 1000 min x $0.006 | ~$6 |
| GPT-4o-mini | ~500K tokens | ~$0.75 |
| OpenAI TTS | ~300K chars | ~$4.50 |
| **TOTAL** | | **~$11/day** |

---

## 13. Key Implementation Files

### Backend (lib/sts_voice/)

| File | Purpose |
|------|---------|
| `sts_voice.rb` | Entry point, requires |
| `configuration.rb` | Config DSL |
| `errors.rb` | Custom errors |
| `session/state.rb` | Session PORO |
| `session/state_machine.rb` | State transitions |
| `session/manager.rb` | Session storage |
| `pipeline/orchestrator.rb` | STT->LLM->TTS coordination |
| `pipeline/barge_in_handler.rb` | Interruption logic |
| `providers/base/*.rb` | Abstract interfaces |
| `providers/openai/*.rb` | OpenAI implementations |
| `protocol/handler.rb` | WebSocket event handling |

### Frontend (app/frontend/)

| File | Purpose |
|------|---------|
| `components/VoiceChat/index.jsx` | Main component |
| `components/VoiceChat/TranscriptLog.jsx` | Dialog display |
| `components/VoiceChat/AudioRecorder.jsx` | Mic button |
| `components/VoiceChat/AudioPlayer.jsx` | Audio playback |
| `components/VoiceChat/StatusIndicator.jsx` | State display |
| `hooks/useVoiceChannel.js` | ActionCable hook |
| `hooks/useVAD.js` | Voice activity detection |
| `hooks/useAudioPlayer.js` | Audio queue management |

---

## 14. Future Gem Extraction

The `lib/sts_voice/` directory is designed for easy extraction:

1. No dependencies on `app/` code
2. Configuration via `StsVoice.configure`
3. `VoiceChannel` remains in app as thin adapter
4. To extract: move `lib/sts_voice/` to separate repo, add gemspec

```ruby
# After extraction, in Gemfile:
gem 'sts_voice', path: '../sts_voice'
# or
gem 'sts_voice', git: 'https://github.com/org/sts_voice'
```
