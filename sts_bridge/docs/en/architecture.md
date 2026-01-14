# Composable Architecture

StsBridge uses a composable architecture where you include only the components you need.

## Components

### Session

Manages conversation state and history.

```ruby
# Create session
session = StsBridge::Session::Manager.create(language: 'en')

# Find existing
session = StsBridge::Session::Manager.find(session_id)

# Or find/create
session = StsBridge::Session::Manager.find_or_create(session_id, language: 'en')
```

**Session State:**
- `id` - unique identifier
- `language` - language code
- `voice` - TTS voice
- `messages` - conversation history
- `current_state` - state machine state

### State Machine

Tracks conversation flow: `idle → listening → processing → speaking`

```ruby
session.state_machine.trigger(:voice_started)   # idle → listening
session.state_machine.trigger(:end_of_speech)   # listening → processing
session.state_machine.trigger(:first_audio)     # processing → speaking
session.state_machine.trigger(:audio_ended)     # speaking → idle
session.state_machine.trigger(:barge_in)        # any → listening

# Check state
session.state_machine.idle?
session.state_machine.listening?
session.state_machine.processing?
session.state_machine.speaking?

# Check if transition is possible
session.state_machine.can?(:barge_in)
```

### Orchestrator

Main processing engine. Compose with only the providers you need:

```ruby
# Full voice-to-voice
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  broadcaster: ->(event, payload) { ... },
  stt: StsBridge::Providers::OpenAI::STT.new,
  llm: StsBridge::Providers::OpenAI::LLM.new,
  tts: StsBridge::Providers::OpenAI::TTS.new,
  barge_in_handler: StsBridge::BargeInHandler.new(session: session),
  options: { min_tts_words: 6, threaded: true }
)

# Transcription only (no LLM, no TTS)
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  stt: StsBridge::Providers::OpenAI::STT.new
)

# Text-to-speech only
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  tts: StsBridge::Providers::OpenAI::TTS.new
)

# Voice-to-text (no audio response)
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  stt: StsBridge::Providers::OpenAI::STT.new,
  llm: StsBridge::Providers::OpenAI::LLM.new
)
```

**Auto-detected modes:**

| STT | LLM | TTS | Mode |
|:---:|:---:|:---:|------|
| ✓ | ✓ | ✓ | `voice_to_voice` |
| ✓ | ✓ | - | `voice_to_text` |
| ✓ | - | - | `transcribe_only` |
| - | ✓ | ✓ | `text_to_voice` |
| - | - | ✓ | `speak_only` |

**Methods:**

```ruby
orchestrator.mode              # Returns current mode symbol
orchestrator.process_audio(chunk)  # Send audio (requires STT)
orchestrator.finalize_speech       # End recording (requires STT)
orchestrator.speak(text)           # Speak text (requires TTS)
orchestrator.generate(prompt)      # Generate from text (requires LLM)
orchestrator.barge_in!             # Interrupt current operation
orchestrator.cancel_all!           # Cancel all providers
```

### BargeInHandler

Handles interruptions when user speaks during AI response.

```ruby
handler = StsBridge::BargeInHandler.new(
  session: session,
  on_interrupt: ->(partial_response) {
    puts "Interrupted! Was saying: #{partial_response}"
  }
)

handler.can_interrupt?      # Check if interruption is possible
handler.interrupt!          # Execute interrupt
handler.interrupted?        # Was there an interrupt?
handler.build_context_message  # Get context for LLM about interruption
```

### Protocol::Handler

Connects WebSocket to Orchestrator. Used by VoiceChannel.

```ruby
handler = StsBridge::Protocol::Handler.new(
  session_id: 'uuid',
  language: 'en',
  broadcaster: method(:transmit),
  barge_in: true,  # Enable/disable barge-in
  options: {}
)

handler.start              # Send session_ready event
handler.handle_audio(data) # Process audio chunk
handler.finalize_speech    # End speech
handler.barge_in           # Interrupt
handler.speak(text)        # Speak directly
handler.set_language(lang) # Change language
handler.stop               # Cleanup
```

## Events

Events sent via broadcaster:

| Event | Payload | Description |
|-------|---------|-------------|
| `session_ready` | `{ session_id, state, language, mode }` | Session initialized |
| `state` | `{ state }` | State changed |
| `transcript_partial` | `{ text }` | Partial transcription |
| `user_message` | `{ text }` | Final user message |
| `assistant_message` | `{ text }` | AI response |
| `audio_chunk` | `binary` | Audio data for playback |
| `generation_stopped` | `{ interrupted, partial_response }` | Barge-in occurred |
| `language_changed` | `{ language }` | Language updated |
| `error` | `{ message }` | Error occurred |

## Custom Storage

Replace InMemoryStore with Redis:

```ruby
class RedisStore
  def initialize(redis = Redis.new)
    @redis = redis
  end

  def get(id)
    data = @redis.get("session:#{id}")
    Marshal.load(data) if data
  end

  def set(id, session)
    @redis.set("session:#{id}", Marshal.dump(session))
  end

  def delete(id)
    @redis.del("session:#{id}")
  end

  def exists?(id)
    @redis.exists?("session:#{id}")
  end

  def size
    @redis.keys("session:*").size
  end

  def each(&block)
    @redis.keys("session:*").each do |key|
      id = key.sub("session:", "")
      yield(id, get(id))
    end
  end

  def all
    @redis.keys("session:*").map { |k| get(k.sub("session:", "")) }
  end

  def clear!
    @redis.keys("session:*").each { |k| @redis.del(k) }
  end
end

# Use it
StsBridge::Session::Manager.use_store(RedisStore.new)
```
