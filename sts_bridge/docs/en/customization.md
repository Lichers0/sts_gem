# Customization

## VoiceChannel Customization

### Basic Usage

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
end
```

### Available Override Methods

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
  # Custom session ID (default: params[:session_id] or UUID)
  def session_id
    current_user&.id || super
  end

  # Custom language (default: params[:language] or config)
  def language
    params[:language] || current_user&.preferred_language || 'en'
  end

  # Custom STT provider (default: nil = use config)
  def stt_provider
    MyCustomSTT.new
  end

  # Custom LLM provider (default: nil = use config)
  def llm_provider
    MyCustomLLM.new(model: 'gpt-4')
  end

  # Custom TTS provider (default: nil = use config)
  def tts_provider
    MyCustomTTS.new(voice: 'alloy')
  end

  # Enable/disable barge-in (default: true)
  def barge_in_enabled?
    params[:allow_interrupt] != 'false'
  end

  # Orchestrator options
  def orchestrator_options
    {
      min_tts_words: 8,    # Minimum words before TTS starts
      threaded: true       # Run generation in background thread
    }
  end
end
```

### Adding Custom Actions

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
  # Add custom action callable from frontend
  def set_context(data)
    @handler.session.metadata[:context] = data['context']
    transmit(event: 'context_set', context: data['context'])
  end

  # Hook into events
  def subscribed
    super
    log_session_start
  end

  def unsubscribed
    log_session_end
    super
  end

  private

  def log_session_start
    Rails.logger.info "Voice session started: #{@handler.session.id}"
  end

  def log_session_end
    Rails.logger.info "Voice session ended: #{@handler.session.id}"
  end
end
```

## Disabling Features

### Transcription Only (No AI Response)

```ruby
class TranscribeChannel < StsBridge::Rails::VoiceChannel
  def llm_provider
    nil  # No LLM = transcription only
  end

  def tts_provider
    nil  # No TTS
  end
end
```

### Text-to-Speech Only

```ruby
class SpeakChannel < StsBridge::Rails::VoiceChannel
  def stt_provider
    nil  # No STT
  end

  def llm_provider
    nil  # No LLM
  end

  # Only TTS remains - speak_only mode
end
```

### No Interruptions

```ruby
class VoiceChannel < StsBridge::Rails::VoiceChannel
  def barge_in_enabled?
    false
  end
end
```

## Using Orchestrator Directly

For non-Rails or custom implementations:

```ruby
class MyVoiceService
  def initialize(user)
    @session = StsBridge::Session::Manager.create(
      language: user.language,
      metadata: { user_id: user.id }
    )

    @orchestrator = StsBridge::Orchestrator.new(
      session: @session,
      broadcaster: method(:handle_event),
      stt: StsBridge::Providers::OpenAI::STT.new,
      llm: StsBridge::Providers::OpenAI::LLM.new,
      tts: StsBridge::Providers::OpenAI::TTS.new
    )
  end

  def process_audio(chunk)
    # Trigger state transition on first audio
    if @session.current_state == :idle
      @session.state_machine.trigger(:voice_started)
    end

    @orchestrator.process_audio(chunk)
  end

  def end_speech
    @orchestrator.finalize_speech
  end

  def interrupt
    @orchestrator.barge_in!
  end

  def cleanup
    @orchestrator.cancel_all!
    StsBridge::Session::Manager.remove(@session.id)
  end

  private

  def handle_event(event, payload)
    case event
    when :user_message
      puts "User said: #{payload[:text]}"
    when :assistant_message
      puts "AI responded: #{payload[:text]}"
    when :audio_chunk
      play_audio(payload)  # Your audio playback logic
    end
  end
end
```

## Custom Providers

### Custom STT Provider

```ruby
class MySTT < StsBridge::Providers::Base::STT
  def start_stream(language:)
    # Return stream handle
    { language: language, chunks: [] }
  end

  def push_audio(handle, chunk)
    handle[:chunks] << chunk
  end

  def finalize(handle)
    # Process audio and return transcript
    audio = handle[:chunks].join
    # ... your transcription logic
    "Transcribed text"
  end

  def on_partial(&block)
    @on_partial = block
  end
end
```

### Custom LLM Provider

```ruby
class MyLLM < StsBridge::Providers::Base::LLM
  def stream_completion(messages:, on_chunk:)
    # Stream response chunks
    response = call_my_api(messages)
    response.each_chunk do |chunk|
      on_chunk.call(chunk)
    end
  end

  def cancel!
    @cancelled = true
  end
end
```

### Custom TTS Provider

```ruby
class MyTTS < StsBridge::Providers::Base::TTS
  def synthesize(text:, voice:, language:)
    # Return Enumerator of audio chunks
    Enumerator.new do |y|
      audio = call_my_tts_api(text, voice, language)
      audio.each_chunk do |chunk|
        y << chunk
      end
    end
  end

  def cancel!
    @cancelled = true
  end
end
```

## Frontend Customization

### Custom VAD Settings

```javascript
const { startRecording } = useVAD({
  onAudioChunk: sendAudio,
  onSpeechEnd: endSpeech,
  config: {
    sampleRate: 16000,
    chunkDuration: 300,      // ms per chunk
    silenceThreshold: 0.01,  // amplitude threshold
    silenceDuration: 1000,   // ms of silence before end
    minSpeechDuration: 250   // ms before speech is confirmed
  }
})
```

### Custom Channel Name

```javascript
const { sendAudio } = useVoiceChannel({
  language: 'en',
  channelName: 'MyVoiceChannel',  // Custom channel class name
  sessionId: 'my-session-123'
})
```

### Manual Audio Control

```javascript
// Instead of useVAD, handle audio manually
const { sendAudio, endSpeech } = useVoiceChannel({ language: 'en' })

// Your own audio capture logic
navigator.mediaDevices.getUserMedia({ audio: true })
  .then(stream => {
    // Process stream and call sendAudio(chunk)
  })

// Call endSpeech() when done
```
