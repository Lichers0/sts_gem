# sts_bridge Gem Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Extract voice processing functionality into standalone `sts_bridge` gem with multiple pipeline modes and headless frontend components.

**Architecture:** Refactor existing `lib/sts_voice/` into `sts_bridge` gem with pipeline-based architecture. Each mode (transcribe_only, voice_to_text, voice_to_voice, speak_only) is a separate pipeline class. Frontend provides vanilla JS `BridgeClient` class with React hooks as wrappers.

**Tech Stack:** Ruby gem, Rails Engine, ActionCable, JavaScript (ES6+), React hooks

---

## Phase 1: Gem Structure Setup

### Task 1: Create gem directory structure

**Files:**
- Create: `sts_bridge/` (new directory at repo root level)
- Create: `sts_bridge/sts_bridge.gemspec`
- Create: `sts_bridge/Gemfile`
- Create: `sts_bridge/lib/sts_bridge.rb`
- Create: `sts_bridge/lib/sts_bridge/version.rb`

**Step 1: Create gem root and gemspec**

```bash
mkdir -p sts_bridge/lib/sts_bridge
```

**Step 2: Create gemspec file**

Create `sts_bridge/sts_bridge.gemspec`:
```ruby
# frozen_string_literal: true

require_relative "lib/sts_bridge/version"

Gem::Specification.new do |spec|
  spec.name = "sts_bridge"
  spec.version = StsBridge::VERSION
  spec.authors = ["Denis"]
  spec.summary = "Voice-to-text and text-to-voice bridge for Rails"
  spec.description = "Pluggable voice processing pipelines with ActionCable integration"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.files = Dir.glob("{lib,generators}/**/*") + %w[README.md LICENSE.txt]
  spec.require_paths = ["lib"]

  spec.add_dependency "rails", ">= 7.0"
  spec.add_dependency "faraday", "~> 2.0"
  spec.add_dependency "faraday-multipart", "~> 1.0"

  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "webmock", "~> 3.18"
end
```

**Step 3: Create version file**

Create `sts_bridge/lib/sts_bridge/version.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  VERSION = "0.1.0"
end
```

**Step 4: Create main entry point**

Create `sts_bridge/lib/sts_bridge.rb`:
```ruby
# frozen_string_literal: true

require_relative "sts_bridge/version"
require_relative "sts_bridge/configuration"
require_relative "sts_bridge/errors"

module StsBridge
  class << self
    def configure
      yield(config)
    end

    def config
      @config ||= Configuration.new
    end

    def reset_config!
      @config = Configuration.new
    end

    def logger
      config.logger || Rails.logger
    end
  end
end
```

**Step 5: Create Gemfile**

Create `sts_bridge/Gemfile`:
```ruby
# frozen_string_literal: true

source "https://rubygems.org"
gemspec
```

**Step 6: Verify structure**

```bash
ls -la sts_bridge/
ls -la sts_bridge/lib/
ls -la sts_bridge/lib/sts_bridge/
```

Expected: directories and files created

**Step 7: Commit**

```bash
git add sts_bridge/
git commit -m "Initialize sts_bridge gem structure"
```

---

### Task 2: Create configuration and errors

**Files:**
- Create: `sts_bridge/lib/sts_bridge/configuration.rb`
- Create: `sts_bridge/lib/sts_bridge/errors.rb`

**Step 1: Create errors file**

Create `sts_bridge/lib/sts_bridge/errors.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class ProviderError < Error; end
  class PipelineError < Error; end
end
```

**Step 2: Create configuration file**

Create `sts_bridge/lib/sts_bridge/configuration.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  class Configuration
    attr_accessor :openai_api_key,
                  :whisper_model, :chat_model, :tts_model,
                  :default_voice, :default_language,
                  :system_prompt, :max_context_messages,
                  :logger

    def initialize
      @openai_api_key = ENV["OPENAI_API_KEY"]
      @whisper_model = "gpt-4o-mini-transcribe"
      @chat_model = "gpt-4o-mini"
      @tts_model = "tts-1"
      @default_voice = "nova"
      @default_language = "ru"
      @system_prompt = nil
      @max_context_messages = 20
      @logger = nil
    end

    def validate!
      raise ConfigurationError, "openai_api_key is required" if openai_api_key.nil? || openai_api_key.empty?
    end
  end
end
```

**Step 3: Update main entry point**

Update `sts_bridge/lib/sts_bridge.rb` to require new files (already done in Task 1).

**Step 4: Commit**

```bash
git add sts_bridge/lib/sts_bridge/
git commit -m "Add configuration and errors to sts_bridge"
```

---

## Phase 2: Providers (OpenAI)

### Task 3: Create provider base classes

**Files:**
- Create: `sts_bridge/lib/sts_bridge/providers/base/stt.rb`
- Create: `sts_bridge/lib/sts_bridge/providers/base/llm.rb`
- Create: `sts_bridge/lib/sts_bridge/providers/base/tts.rb`

**Step 1: Create directories**

```bash
mkdir -p sts_bridge/lib/sts_bridge/providers/base
mkdir -p sts_bridge/lib/sts_bridge/providers/openai
```

**Step 2: Create base STT**

Create `sts_bridge/lib/sts_bridge/providers/base/stt.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class STT
        def start_stream(language:)
          raise NotImplementedError
        end

        def push_audio(handle, chunk)
          raise NotImplementedError
        end

        def finalize(handle)
          raise NotImplementedError
        end

        def on_partial(&block)
          @on_partial = block
        end

        protected

        def emit_partial(text)
          @on_partial&.call(text)
        end
      end
    end
  end
end
```

**Step 3: Create base LLM**

Create `sts_bridge/lib/sts_bridge/providers/base/llm.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class LLM
        def stream_completion(messages:, on_chunk:)
          raise NotImplementedError
        end

        def cancel!
          raise NotImplementedError
        end
      end
    end
  end
end
```

**Step 4: Create base TTS**

Create `sts_bridge/lib/sts_bridge/providers/base/tts.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Providers
    module Base
      class TTS
        def synthesize(text:, voice:, language:)
          raise NotImplementedError
        end

        def cancel!
          raise NotImplementedError
        end
      end
    end
  end
end
```

**Step 5: Commit**

```bash
git add sts_bridge/lib/sts_bridge/providers/
git commit -m "Add provider base classes"
```

---

### Task 4: Copy OpenAI providers from existing code

**Files:**
- Create: `sts_bridge/lib/sts_bridge/providers/openai/stt.rb`
- Create: `sts_bridge/lib/sts_bridge/providers/openai/llm.rb`
- Create: `sts_bridge/lib/sts_bridge/providers/openai/tts.rb`

**Step 1: Copy and adapt STT (Whisper)**

Copy from `lib/sts_voice/providers/openai/whisper.rb` to `sts_bridge/lib/sts_bridge/providers/openai/stt.rb`.

Change:
- `module StsVoice` → `module StsBridge`
- `StsVoice.config` → `StsBridge.config`
- `StsVoice.logger` → `StsBridge.logger`

**Step 2: Copy and adapt LLM (Chat)**

Copy from `lib/sts_voice/providers/openai/chat.rb` to `sts_bridge/lib/sts_bridge/providers/openai/llm.rb`.

Same namespace changes as Step 1.

**Step 3: Copy and adapt TTS**

Copy from `lib/sts_voice/providers/openai/tts.rb` to `sts_bridge/lib/sts_bridge/providers/openai/tts.rb`.

Same namespace changes as Step 1.

**Step 4: Update main entry point**

Add requires to `sts_bridge/lib/sts_bridge.rb`:
```ruby
require_relative "sts_bridge/providers/base/stt"
require_relative "sts_bridge/providers/base/llm"
require_relative "sts_bridge/providers/base/tts"
require_relative "sts_bridge/providers/openai/stt"
require_relative "sts_bridge/providers/openai/llm"
require_relative "sts_bridge/providers/openai/tts"
```

**Step 5: Commit**

```bash
git add sts_bridge/lib/sts_bridge/providers/openai/
git commit -m "Add OpenAI providers (STT, LLM, TTS)"
```

---

## Phase 3: Pipeline Architecture

### Task 5: Create pipeline base class

**Files:**
- Create: `sts_bridge/lib/sts_bridge/pipeline/base.rb`

**Step 1: Create pipeline directory**

```bash
mkdir -p sts_bridge/lib/sts_bridge/pipeline
```

**Step 2: Create base pipeline**

Create `sts_bridge/lib/sts_bridge/pipeline/base.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Pipeline
    class Base
      attr_reader :callbacks, :state

      def initialize(callbacks: {})
        @callbacks = callbacks
        @state = :idle
        @stt_handle = nil
        @cancelled = false

        @stt = StsBridge.config.stt_provider.new
        setup_stt_callbacks
      end

      def push_audio(chunk)
        raise NotImplementedError
      end

      def finalize
        raise NotImplementedError
      end

      def cancel!
        @cancelled = true
      end

      def speak(text)
        raise PipelineError, "speak not supported in this pipeline"
      end

      protected

      def emit(event, data = nil)
        callbacks[event]&.call(data)
      end

      def setup_stt_callbacks
        @stt.on_partial { |text| emit(:on_partial, text) }
      end

      def start_stt_stream
        @stt_handle ||= @stt.start_stream(language: language)
      end

      def language
        @language ||= StsBridge.config.default_language
      end

      def voice
        @voice ||= StsBridge.config.default_voice
      end
    end
  end
end
```

**Step 3: Commit**

```bash
git add sts_bridge/lib/sts_bridge/pipeline/
git commit -m "Add pipeline base class"
```

---

### Task 6: Create transcribe_only pipeline

**Files:**
- Create: `sts_bridge/lib/sts_bridge/pipeline/transcribe_only.rb`
- Create: `sts_bridge/spec/pipeline/transcribe_only_spec.rb`

**Step 1: Create test file**

Create `sts_bridge/spec/pipeline/transcribe_only_spec.rb`:
```ruby
# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::TranscribeOnly do
  let(:transcript_callback) { double("callback") }
  let(:pipeline) do
    described_class.new(
      callbacks: { on_transcript: ->(text) { transcript_callback.call(text) } }
    )
  end

  describe "#finalize" do
    it "calls on_transcript callback with transcribed text" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("Hello world")

      expect(transcript_callback).to receive(:call).with("Hello world")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
```

**Step 2: Run test to verify it fails**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/transcribe_only_spec.rb -v
```

Expected: FAIL (file not found)

**Step 3: Create pipeline implementation**

Create `sts_bridge/lib/sts_bridge/pipeline/transcribe_only.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Pipeline
    class TranscribeOnly < Base
      # Audio -> STT -> Callback
      # Callbacks: on_transcript(text), on_partial(text)

      def push_audio(chunk)
        return if @cancelled

        start_stt_stream
        @stt.push_audio(@stt_handle, chunk)
      end

      def finalize
        return unless @stt_handle

        transcript = @stt.finalize(@stt_handle)
        @stt_handle = nil

        return if transcript.strip.empty?

        emit(:on_transcript, transcript)
      end
    end
  end
end
```

**Step 4: Run test to verify it passes**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/transcribe_only_spec.rb -v
```

Expected: PASS

**Step 5: Commit**

```bash
git add sts_bridge/
git commit -m "Add transcribe_only pipeline"
```

---

### Task 7: Create voice_to_text pipeline

**Files:**
- Create: `sts_bridge/lib/sts_bridge/pipeline/voice_to_text.rb`
- Create: `sts_bridge/spec/pipeline/voice_to_text_spec.rb`

**Step 1: Create test file**

Create `sts_bridge/spec/pipeline/voice_to_text_spec.rb`:
```ruby
# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::VoiceToText do
  let(:transcript_callback) { double("transcript") }
  let(:response_callback) { double("response") }
  let(:pipeline) do
    described_class.new(
      callbacks: {
        on_transcript: ->(text) { transcript_callback.call(text) },
        on_response: ->(text) { response_callback.call(text) }
      }
    )
  end

  describe "#finalize" do
    it "calls on_transcript and on_response callbacks" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("What is Ruby?")

      allow_any_instance_of(StsBridge::Providers::OpenAI::LLM)
        .to receive(:stream_completion) do |_, args|
          args[:on_chunk].call("Ruby is ")
          args[:on_chunk].call("a language.")
        end

      expect(transcript_callback).to receive(:call).with("What is Ruby?")
      expect(response_callback).to receive(:call).with("Ruby is a language.")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
```

**Step 2: Run test to verify it fails**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/voice_to_text_spec.rb -v
```

Expected: FAIL

**Step 3: Create pipeline implementation**

Create `sts_bridge/lib/sts_bridge/pipeline/voice_to_text.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Pipeline
    class VoiceToText < Base
      # Audio -> STT -> LLM -> Callback
      # Callbacks: on_transcript(text), on_response(text), on_partial(text)

      def initialize(callbacks: {}, messages: [])
        super(callbacks: callbacks)
        @llm = StsBridge.config.llm_provider.new
        @messages = messages
      end

      def push_audio(chunk)
        return if @cancelled

        start_stt_stream
        @stt.push_audio(@stt_handle, chunk)
      end

      def finalize
        return unless @stt_handle

        transcript = @stt.finalize(@stt_handle)
        @stt_handle = nil

        return if transcript.strip.empty?

        emit(:on_transcript, transcript)
        generate_response(transcript)
      end

      def cancel!
        super
        @llm.cancel!
      end

      private

      def generate_response(user_message)
        @messages << { role: "user", content: user_message }
        response = ""

        @llm.stream_completion(
          messages: build_messages,
          on_chunk: ->(chunk) {
            return if @cancelled
            response += chunk
          }
        )

        return if @cancelled

        @messages << { role: "assistant", content: response }
        emit(:on_response, response)
      end

      def build_messages
        msgs = []
        if StsBridge.config.system_prompt
          msgs << { role: "system", content: StsBridge.config.system_prompt }
        end
        msgs + @messages.last(StsBridge.config.max_context_messages)
      end
    end
  end
end
```

**Step 4: Run test to verify it passes**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/voice_to_text_spec.rb -v
```

Expected: PASS

**Step 5: Commit**

```bash
git add sts_bridge/
git commit -m "Add voice_to_text pipeline"
```

---

### Task 8: Create voice_to_voice pipeline

**Files:**
- Create: `sts_bridge/lib/sts_bridge/pipeline/voice_to_voice.rb`
- Create: `sts_bridge/spec/pipeline/voice_to_voice_spec.rb`

**Step 1: Create test file**

Create `sts_bridge/spec/pipeline/voice_to_voice_spec.rb`:
```ruby
# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::VoiceToVoice do
  let(:audio_callback) { double("audio") }
  let(:pipeline) do
    described_class.new(
      callbacks: {
        on_transcript: ->(_) {},
        on_response: ->(_) {},
        on_audio: ->(chunk) { audio_callback.call(chunk) }
      }
    )
  end

  describe "#finalize" do
    it "calls on_audio callback with synthesized audio" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("Hello")

      allow_any_instance_of(StsBridge::Providers::OpenAI::LLM)
        .to receive(:stream_completion) { |_, args| args[:on_chunk].call("Hi there!") }

      allow_any_instance_of(StsBridge::Providers::OpenAI::TTS)
        .to receive(:synthesize).and_return(["audio_chunk_1", "audio_chunk_2"].each)

      expect(audio_callback).to receive(:call).with("audio_chunk_1")
      expect(audio_callback).to receive(:call).with("audio_chunk_2")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
```

**Step 2: Run test to verify it fails**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/voice_to_voice_spec.rb -v
```

Expected: FAIL

**Step 3: Create pipeline implementation**

Create `sts_bridge/lib/sts_bridge/pipeline/voice_to_voice.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Pipeline
    class VoiceToVoice < VoiceToText
      # Audio -> STT -> LLM -> TTS -> Callback
      # Callbacks: on_transcript, on_response, on_audio(chunk), on_partial

      MIN_TTS_WORDS = 6

      def initialize(callbacks: {}, messages: [])
        super
        @tts = StsBridge.config.tts_provider.new
      end

      def cancel!
        super
        @tts.cancel!
      end

      private

      def generate_response(user_message)
        @messages << { role: "user", content: user_message }
        response = ""
        sentences = []
        sentence_buffer = ""

        @llm.stream_completion(
          messages: build_messages,
          on_chunk: ->(chunk) {
            return if @cancelled

            response += chunk
            sentence_buffer += chunk

            while sentence_buffer =~ /(?<=[.!?])\s+/
              parts = sentence_buffer.split(/(?<=[.!?])\s+/, 2)
              sentences << parts[0].strip
              sentence_buffer = parts[1] || ""
            end
          }
        )

        sentences << sentence_buffer.strip unless sentence_buffer.strip.empty?

        return if @cancelled

        @messages << { role: "assistant", content: response }
        emit(:on_response, response)

        speak_sentences(sentences)
      end

      def speak_sentences(sentences)
        buffer = []
        word_count = 0

        sentences.each_with_index do |sentence, idx|
          break if @cancelled

          buffer << sentence
          word_count += sentence.split.size
          is_last = (idx == sentences.size - 1)

          if word_count >= MIN_TTS_WORDS || is_last
            speak_chunk(buffer.join(" "))
            buffer = []
            word_count = 0
          end
        end
      end

      def speak_chunk(text)
        @tts.synthesize(
          text: text,
          voice: voice,
          language: language
        ).each do |audio_chunk|
          break if @cancelled
          emit(:on_audio, audio_chunk)
        end
      end
    end
  end
end
```

**Step 4: Run test to verify it passes**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/voice_to_voice_spec.rb -v
```

Expected: PASS

**Step 5: Commit**

```bash
git add sts_bridge/
git commit -m "Add voice_to_voice pipeline"
```

---

### Task 9: Create speak_only pipeline

**Files:**
- Create: `sts_bridge/lib/sts_bridge/pipeline/speak_only.rb`
- Create: `sts_bridge/spec/pipeline/speak_only_spec.rb`

**Step 1: Create test file**

Create `sts_bridge/spec/pipeline/speak_only_spec.rb`:
```ruby
# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::SpeakOnly do
  let(:audio_callback) { double("audio") }
  let(:pipeline) do
    described_class.new(
      callbacks: { on_audio: ->(chunk) { audio_callback.call(chunk) } }
    )
  end

  describe "#speak" do
    it "synthesizes text and calls on_audio callback" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::TTS)
        .to receive(:synthesize).and_return(["audio_data"].each)

      expect(audio_callback).to receive(:call).with("audio_data")

      pipeline.speak("Hello world")
    end
  end
end
```

**Step 2: Run test to verify it fails**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/speak_only_spec.rb -v
```

Expected: FAIL

**Step 3: Create pipeline implementation**

Create `sts_bridge/lib/sts_bridge/pipeline/speak_only.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  module Pipeline
    class SpeakOnly < Base
      # Text -> TTS -> Callback
      # Callbacks: on_audio(chunk)

      def initialize(callbacks: {})
        @callbacks = callbacks
        @state = :idle
        @cancelled = false
        @tts = StsBridge.config.tts_provider.new
      end

      def push_audio(_chunk)
        raise PipelineError, "push_audio not supported in speak_only pipeline"
      end

      def finalize
        raise PipelineError, "finalize not supported in speak_only pipeline"
      end

      def speak(text)
        return if text.nil? || text.strip.empty?

        @cancelled = false

        @tts.synthesize(
          text: text,
          voice: voice,
          language: language
        ).each do |audio_chunk|
          break if @cancelled
          emit(:on_audio, audio_chunk)
        end
      end

      def cancel!
        @cancelled = true
        @tts.cancel!
      end

      private

      def language
        @language ||= StsBridge.config.default_language
      end

      def voice
        @voice ||= StsBridge.config.default_voice
      end
    end
  end
end
```

**Step 4: Run test to verify it passes**

```bash
cd sts_bridge && bundle exec rspec spec/pipeline/speak_only_spec.rb -v
```

Expected: PASS

**Step 5: Commit**

```bash
git add sts_bridge/
git commit -m "Add speak_only pipeline"
```

---

## Phase 4: Channel Integration

### Task 10: Create Channel class

**Files:**
- Create: `sts_bridge/lib/sts_bridge/channel.rb`
- Create: `sts_bridge/spec/channel_spec.rb`

**Step 1: Create test file**

Create `sts_bridge/spec/channel_spec.rb`:
```ruby
# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Channel do
  describe ".new" do
    it "creates appropriate pipeline for mode" do
      channel = described_class.new(mode: :transcribe_only)
      expect(channel.pipeline).to be_a(StsBridge::Pipeline::TranscribeOnly)
    end

    it "defaults to voice_to_voice mode" do
      channel = described_class.new
      expect(channel.pipeline).to be_a(StsBridge::Pipeline::VoiceToVoice)
    end

    it "raises error for unknown mode" do
      expect { described_class.new(mode: :unknown) }
        .to raise_error(StsBridge::PipelineError, /Unknown pipeline mode/)
    end
  end
end
```

**Step 2: Run test to verify it fails**

```bash
cd sts_bridge && bundle exec rspec spec/channel_spec.rb -v
```

Expected: FAIL

**Step 3: Create Channel implementation**

Create `sts_bridge/lib/sts_bridge/channel.rb`:
```ruby
# frozen_string_literal: true

module StsBridge
  class Channel
    PIPELINES = {
      transcribe_only: Pipeline::TranscribeOnly,
      voice_to_text: Pipeline::VoiceToText,
      voice_to_voice: Pipeline::VoiceToVoice,
      speak_only: Pipeline::SpeakOnly
    }.freeze

    attr_reader :pipeline, :mode

    def initialize(mode: :voice_to_voice, on_transcript: nil, on_response: nil, on_audio: nil, on_partial: nil, messages: [])
      @mode = mode.to_sym

      pipeline_class = PIPELINES[@mode]
      raise PipelineError, "Unknown pipeline mode: #{@mode}" unless pipeline_class

      callbacks = {
        on_transcript: on_transcript,
        on_response: on_response,
        on_audio: on_audio,
        on_partial: on_partial
      }.compact

      @pipeline = if pipeline_class == Pipeline::SpeakOnly
        pipeline_class.new(callbacks: callbacks)
      else
        pipeline_class.new(callbacks: callbacks, messages: messages)
      end
    end

    def push_audio(base64_audio)
      audio = Base64.decode64(base64_audio)
      @pipeline.push_audio(audio)
    end

    def finalize
      @pipeline.finalize
    end

    def speak(text)
      @pipeline.speak(text)
    end

    def stop
      @pipeline.cancel!
    end

    def disconnect
      @pipeline.cancel!
    end
  end
end
```

**Step 4: Update main entry point**

Add to `sts_bridge/lib/sts_bridge.rb`:
```ruby
require_relative "sts_bridge/pipeline/base"
require_relative "sts_bridge/pipeline/transcribe_only"
require_relative "sts_bridge/pipeline/voice_to_text"
require_relative "sts_bridge/pipeline/voice_to_voice"
require_relative "sts_bridge/pipeline/speak_only"
require_relative "sts_bridge/channel"
```

**Step 5: Run test to verify it passes**

```bash
cd sts_bridge && bundle exec rspec spec/channel_spec.rb -v
```

Expected: PASS

**Step 6: Commit**

```bash
git add sts_bridge/
git commit -m "Add Channel class with pipeline mode selection"
```

---

## Phase 5: Rails Generator

### Task 11: Create install generator

**Files:**
- Create: `sts_bridge/lib/generators/sts_bridge/install/install_generator.rb`
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/initializer.rb.tt`
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/voice_channel.rb.tt`

**Step 1: Create generator directories**

```bash
mkdir -p sts_bridge/lib/generators/sts_bridge/install/templates
```

**Step 2: Create generator**

Create `sts_bridge/lib/generators/sts_bridge/install/install_generator.rb`:
```ruby
# frozen_string_literal: true

require "rails/generators"

module StsBridge
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Install StsBridge configuration and files"

      def create_initializer
        template "initializer.rb.tt", "config/initializers/sts_bridge.rb"
      end

      def create_voice_channel
        template "voice_channel.rb.tt", "app/channels/bridge_channel.rb"
      end

      def copy_frontend_files
        directory "frontend", "app/frontend/sts_bridge"
      end

      def show_post_install
        say "\n"
        say "StsBridge installed successfully!", :green
        say "\n"
        say "Next steps:"
        say "  1. Set OPENAI_API_KEY in your environment"
        say "  2. Import frontend in your JavaScript:"
        say "     import { BridgeClient } from './sts_bridge/client'"
        say "  3. Or use React hooks:"
        say "     import { useBridge } from './sts_bridge/hooks/useBridge'"
        say "\n"
      end
    end
  end
end
```

**Step 3: Create initializer template**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/initializer.rb.tt`:
```ruby
# frozen_string_literal: true

StsBridge.configure do |config|
  # OpenAI API key (required)
  config.openai_api_key = ENV["OPENAI_API_KEY"]

  # STT model: gpt-4o-mini-transcribe (recommended), whisper-1, gpt-4o-transcribe
  config.whisper_model = "gpt-4o-mini-transcribe"

  # LLM model for voice_to_text and voice_to_voice modes
  config.chat_model = "gpt-4o-mini"

  # TTS model: tts-1 (fast), tts-1-hd (quality)
  config.tts_model = "tts-1"

  # Default voice: alloy, ash, coral, echo, fable, onyx, nova, sage, shimmer
  config.default_voice = "nova"

  # Default language
  config.default_language = "ru"

  # System prompt for LLM
  # config.system_prompt = "You are a helpful voice assistant."

  # Max messages in context
  config.max_context_messages = 20
end
```

**Step 4: Create channel template**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/voice_channel.rb.tt`:
```ruby
# frozen_string_literal: true

class BridgeChannel < ApplicationCable::Channel
  def subscribed
    mode = params[:mode]&.to_sym || :voice_to_voice

    @bridge = StsBridge::Channel.new(
      mode: mode,
      on_transcript: ->(text) { transmit(event: "transcript", text: text) },
      on_response: ->(text) { transmit(event: "response", text: text) },
      on_audio: ->(chunk) { transmit(event: "audio", data: Base64.strict_encode64(chunk)) },
      on_partial: ->(text) { transmit(event: "partial", text: text) }
    )

    transmit(event: "ready", mode: mode.to_s)
  end

  def receive(data)
    case data["type"]
    when "audio"
      @bridge.push_audio(data["data"])
    when "end"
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

**Step 5: Commit**

```bash
git add sts_bridge/lib/generators/
git commit -m "Add Rails install generator"
```

---

## Phase 6: Frontend (Vanilla JS)

### Task 12: Create BridgeClient class

**Files:**
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/client.js`

**Step 1: Create frontend directory**

```bash
mkdir -p sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks
```

**Step 2: Create BridgeClient**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/client.js`:
```javascript
import { createConsumer } from '@rails/actioncable'

export class BridgeClient {
  constructor(options = {}) {
    this.mode = options.mode || 'voice_to_voice'
    this.recordingMode = options.recordingMode || 'vad' // 'vad' | 'push_to_talk'
    this.language = options.language || 'ru'

    // Callbacks
    this.onTranscript = options.onTranscript || (() => {})
    this.onResponse = options.onResponse || (() => {})
    this.onAudio = options.onAudio || (() => {})
    this.onPartial = options.onPartial || (() => {})
    this.onStateChange = options.onStateChange || (() => {})
    this.onReady = options.onReady || (() => {})
    this.onError = options.onError || (() => {})

    this.state = 'disconnected'
    this.consumer = null
    this.channel = null

    // Audio recording
    this.mediaStream = null
    this.audioContext = null
    this.processor = null
    this.isRecording = false

    // VAD state
    this.speechStartTime = null
    this.silenceStartTime = null
    this.isSpeaking = false
    this.speechEnded = false

    // VAD config
    this.vadConfig = {
      sampleRate: 16000,
      chunkDuration: 300,
      silenceThreshold: 0.01,
      silenceDuration: 1000,
      minSpeechDuration: 250
    }
  }

  connect() {
    if (this.state !== 'disconnected') return

    this._setState('connecting')
    this.consumer = createConsumer()

    this.channel = this.consumer.subscriptions.create(
      { channel: 'BridgeChannel', mode: this.mode, language: this.language },
      {
        received: (data) => this._handleMessage(data),
        connected: () => this._setState('connected'),
        disconnected: () => this._setState('disconnected'),
        rejected: () => {
          this._setState('disconnected')
          this.onError('Connection rejected')
        }
      }
    )
  }

  disconnect() {
    this.stopRecording()
    this.channel?.unsubscribe()
    this.consumer?.disconnect()
    this._setState('disconnected')
  }

  async startRecording() {
    if (this.isRecording) return

    try {
      this.mediaStream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: this.vadConfig.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      this.audioContext = new AudioContext({ sampleRate: this.vadConfig.sampleRate })
      const source = this.audioContext.createMediaStreamSource(this.mediaStream)
      this.processor = this.audioContext.createScriptProcessor(4096, 1, 1)

      this.speechEnded = false
      this.isRecording = true
      this._setState('recording')

      let audioBuffer = []

      this.processor.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = this._getAmplitude(inputData)

        audioBuffer.push(...inputData)

        const samplesPerChunk = this.vadConfig.sampleRate * this.vadConfig.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          if (!this.speechEnded) {
            this._sendAudio(this._floatTo16BitPCM(chunk))
          }
        }

        if (this.recordingMode === 'vad') {
          this._processVAD(amplitude)
        }
      }

      source.connect(this.processor)
      this.processor.connect(this.audioContext.destination)
    } catch (err) {
      this.onError(err.message || 'Microphone access denied')
    }
  }

  stopRecording() {
    if (!this.isRecording) return

    this.processor?.disconnect()
    this.mediaStream?.getTracks().forEach(t => t.stop())
    this.audioContext?.close()

    this.isRecording = false
    this.isSpeaking = false
    this.speechStartTime = null
    this.silenceStartTime = null

    // For push_to_talk mode, send end signal
    if (this.recordingMode === 'push_to_talk' && !this.speechEnded) {
      this.speechEnded = true
      this.channel?.send({ type: 'end' })
      this._setState('processing')
    }
  }

  speak(text) {
    if (!text || !text.trim()) return
    this.channel?.send({ type: 'speak', text: text })
    this._setState('speaking')
  }

  stopSpeaking() {
    this.channel?.send({ type: 'stop' })
    this._setState('idle')
  }

  getState() {
    return this.state
  }

  // Private methods

  _setState(newState) {
    if (this.state !== newState) {
      this.state = newState
      this.onStateChange(newState)
    }
  }

  _handleMessage(data) {
    const { event, ...payload } = data

    switch (event) {
      case 'ready':
        this._setState('idle')
        this.onReady(payload)
        break
      case 'transcript':
        this.onTranscript(payload.text)
        break
      case 'response':
        this.onResponse(payload.text)
        break
      case 'audio':
        const binary = atob(payload.data)
        const bytes = new Uint8Array(binary.length)
        for (let i = 0; i < binary.length; i++) {
          bytes[i] = binary.charCodeAt(i)
        }
        this.onAudio(bytes.buffer)
        break
      case 'partial':
        this.onPartial(payload.text)
        break
      case 'error':
        this.onError(payload.message)
        break
    }
  }

  _sendAudio(audioBuffer) {
    const base64 = this._arrayBufferToBase64(audioBuffer)
    this.channel?.send({ type: 'audio', data: base64 })
  }

  _processVAD(amplitude) {
    if (amplitude > this.vadConfig.silenceThreshold) {
      if (!this.speechStartTime) {
        this.speechStartTime = Date.now()
        this.speechEnded = false
      }

      if (!this.isSpeaking && Date.now() - this.speechStartTime > this.vadConfig.minSpeechDuration) {
        this.isSpeaking = true
      }

      this.silenceStartTime = null
    } else {
      if (this.isSpeaking) {
        if (!this.silenceStartTime) {
          this.silenceStartTime = Date.now()
        }

        if (Date.now() - this.silenceStartTime > this.vadConfig.silenceDuration) {
          this.isSpeaking = false
          this.speechStartTime = null
          this.silenceStartTime = null
          this.speechEnded = true
          this.channel?.send({ type: 'end' })
          this._setState('processing')
        }
      }
    }
  }

  _getAmplitude(data) {
    let sum = 0
    for (let i = 0; i < data.length; i++) {
      sum += Math.abs(data[i])
    }
    return sum / data.length
  }

  _floatTo16BitPCM(float32Array) {
    const buffer = new ArrayBuffer(float32Array.length * 2)
    const view = new DataView(buffer)
    for (let i = 0; i < float32Array.length; i++) {
      const s = Math.max(-1, Math.min(1, float32Array[i]))
      view.setInt16(i * 2, s < 0 ? s * 0x8000 : s * 0x7FFF, true)
    }
    return buffer
  }

  _arrayBufferToBase64(buffer) {
    const bytes = new Uint8Array(buffer)
    let binary = ''
    for (let i = 0; i < bytes.byteLength; i++) {
      binary += String.fromCharCode(bytes[i])
    }
    return btoa(binary)
  }
}
```

**Step 3: Commit**

```bash
git add sts_bridge/lib/generators/
git commit -m "Add BridgeClient vanilla JS class"
```

---

### Task 13: Create audio player utility

**Files:**
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/audio_player.js`

**Step 1: Create audio player**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/audio_player.js`:
```javascript
export class AudioPlayer {
  constructor(options = {}) {
    this.onPlaybackStart = options.onPlaybackStart || (() => {})
    this.onPlaybackEnd = options.onPlaybackEnd || (() => {})
    this.onError = options.onError || (() => {})

    this.audioContext = null
    this.queue = []
    this.isPlaying = false
    this.currentSource = null
  }

  async init() {
    if (!this.audioContext) {
      this.audioContext = new AudioContext()
    }
    if (this.audioContext.state === 'suspended') {
      await this.audioContext.resume()
    }
  }

  enqueue(audioData) {
    this.queue.push(audioData)
    if (!this.isPlaying) {
      this._playNext()
    }
  }

  clear() {
    this.queue = []
    if (this.currentSource) {
      this.currentSource.stop()
      this.currentSource = null
    }
    this.isPlaying = false
  }

  async _playNext() {
    if (this.queue.length === 0) {
      this.isPlaying = false
      this.onPlaybackEnd()
      return
    }

    this.isPlaying = true
    this.onPlaybackStart()

    const audioData = this.queue.shift()

    try {
      await this.init()
      const audioBuffer = await this.audioContext.decodeAudioData(audioData.slice(0))

      this.currentSource = this.audioContext.createBufferSource()
      this.currentSource.buffer = audioBuffer
      this.currentSource.connect(this.audioContext.destination)

      this.currentSource.onended = () => {
        this.currentSource = null
        this._playNext()
      }

      this.currentSource.start()
    } catch (err) {
      this.onError(err.message)
      this._playNext()
    }
  }
}
```

**Step 2: Commit**

```bash
git add sts_bridge/lib/generators/
git commit -m "Add AudioPlayer utility class"
```

---

## Phase 7: Frontend (React Hooks)

### Task 14: Create React hooks

**Files:**
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useBridge.js`
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useVoiceInput.js`
- Create: `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useVoiceOutput.js`

**Step 1: Create useBridge hook**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useBridge.js`:
```javascript
import { useState, useEffect, useMemo, useCallback } from 'react'
import { BridgeClient } from '../client'
import { AudioPlayer } from '../audio_player'

export function useBridge(options = {}) {
  const [state, setState] = useState('disconnected')
  const [transcript, setTranscript] = useState('')
  const [response, setResponse] = useState('')
  const [partial, setPartial] = useState('')
  const [error, setError] = useState(null)

  const audioPlayer = useMemo(() => new AudioPlayer({
    onPlaybackStart: () => setState('speaking'),
    onPlaybackEnd: () => setState('idle'),
    onError: (err) => setError(err)
  }), [])

  const client = useMemo(() => new BridgeClient({
    ...options,
    onStateChange: setState,
    onTranscript: setTranscript,
    onResponse: setResponse,
    onPartial: setPartial,
    onAudio: (data) => audioPlayer.enqueue(data),
    onError: setError,
    onReady: () => setState('idle')
  }), [])

  useEffect(() => {
    client.connect()
    return () => client.disconnect()
  }, [client])

  const startRecording = useCallback(() => {
    setTranscript('')
    setResponse('')
    setPartial('')
    client.startRecording()
  }, [client])

  const stopRecording = useCallback(() => {
    client.stopRecording()
  }, [client])

  const speak = useCallback((text) => {
    client.speak(text)
  }, [client])

  const stopSpeaking = useCallback(() => {
    audioPlayer.clear()
    client.stopSpeaking()
  }, [client, audioPlayer])

  return {
    state,
    transcript,
    response,
    partial,
    error,
    startRecording,
    stopRecording,
    speak,
    stopSpeaking
  }
}
```

**Step 2: Create useVoiceInput hook**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useVoiceInput.js`:
```javascript
import { useState, useCallback } from 'react'

export function useVoiceInput(client) {
  const [isRecording, setIsRecording] = useState(false)
  const [transcript, setTranscript] = useState('')
  const [partial, setPartial] = useState('')

  const start = useCallback(async () => {
    setTranscript('')
    setPartial('')
    setIsRecording(true)
    await client.startRecording()
  }, [client])

  const stop = useCallback(() => {
    setIsRecording(false)
    client.stopRecording()
  }, [client])

  const setCallbacks = useCallback(() => {
    client.onTranscript = setTranscript
    client.onPartial = setPartial
  }, [client])

  return {
    isRecording,
    transcript,
    partial,
    start,
    stop,
    setCallbacks
  }
}
```

**Step 3: Create useVoiceOutput hook**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/useVoiceOutput.js`:
```javascript
import { useState, useCallback, useMemo } from 'react'
import { AudioPlayer } from '../audio_player'

export function useVoiceOutput(client) {
  const [isSpeaking, setIsSpeaking] = useState(false)
  const [response, setResponse] = useState('')

  const audioPlayer = useMemo(() => new AudioPlayer({
    onPlaybackStart: () => setIsSpeaking(true),
    onPlaybackEnd: () => setIsSpeaking(false)
  }), [])

  const speak = useCallback((text) => {
    client.speak(text)
  }, [client])

  const stop = useCallback(() => {
    audioPlayer.clear()
    client.stopSpeaking()
    setIsSpeaking(false)
  }, [client, audioPlayer])

  const setCallbacks = useCallback(() => {
    client.onResponse = setResponse
    client.onAudio = (data) => audioPlayer.enqueue(data)
  }, [client, audioPlayer])

  return {
    isSpeaking,
    response,
    speak,
    stop,
    setCallbacks
  }
}
```

**Step 4: Create index.js for hooks**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/hooks/index.js`:
```javascript
export { useBridge } from './useBridge'
export { useVoiceInput } from './useVoiceInput'
export { useVoiceOutput } from './useVoiceOutput'
```

**Step 5: Create main index.js**

Create `sts_bridge/lib/generators/sts_bridge/install/templates/frontend/index.js`:
```javascript
export { BridgeClient } from './client'
export { AudioPlayer } from './audio_player'
export { useBridge, useVoiceInput, useVoiceOutput } from './hooks'
```

**Step 6: Commit**

```bash
git add sts_bridge/lib/generators/
git commit -m "Add React hooks (useBridge, useVoiceInput, useVoiceOutput)"
```

---

## Phase 8: Documentation

### Task 15: Create English documentation

**Files:**
- Create: `sts_bridge/docs/en/README.md`
- Create: `sts_bridge/docs/en/installation.md`
- Create: `sts_bridge/docs/en/configuration.md`
- Create: `sts_bridge/docs/en/modes.md`
- Create: `sts_bridge/docs/en/frontend.md`

**Step 1: Create docs directories**

```bash
mkdir -p sts_bridge/docs/en
mkdir -p sts_bridge/docs/ru
```

**Step 2: Create English README**

Create `sts_bridge/docs/en/README.md`:
```markdown
# StsBridge

Voice-to-text and text-to-voice bridge for Rails applications.

## Features

- **Multiple Pipeline Modes:**
  - `transcribe_only` - Audio → Text
  - `voice_to_text` - Audio → Text → LLM Response
  - `voice_to_voice` - Audio → Text → LLM → Audio
  - `speak_only` - Text → Audio

- **Flexible Recording:**
  - VAD (Voice Activity Detection) - automatic
  - Push-to-talk - manual control

- **Headless Frontend:**
  - Vanilla JS `BridgeClient` class
  - React hooks for easy integration

## Quick Start

\`\`\`bash
# Add to Gemfile
gem 'sts_bridge', path: '../sts_bridge'

# Install
rails generate sts_bridge:install

# Set API key
export OPENAI_API_KEY=your_key
\`\`\`

## Documentation

- [Installation](installation.md)
- [Configuration](configuration.md)
- [Pipeline Modes](modes.md)
- [Frontend Integration](frontend.md)
```

**Step 3: Create installation.md**

Create `sts_bridge/docs/en/installation.md`:
```markdown
# Installation

## Requirements

- Ruby >= 3.1
- Rails >= 7.0
- OpenAI API key

## Step 1: Add gem to Gemfile

\`\`\`ruby
gem 'sts_bridge', path: '../sts_bridge'
# or from git:
# gem 'sts_bridge', git: 'https://github.com/org/sts_bridge'
\`\`\`

## Step 2: Run generator

\`\`\`bash
rails generate sts_bridge:install
\`\`\`

This creates:
- `config/initializers/sts_bridge.rb` - configuration
- `app/channels/bridge_channel.rb` - ActionCable channel
- `app/frontend/sts_bridge/` - frontend files

## Step 3: Set OpenAI API key

\`\`\`bash
export OPENAI_API_KEY=your_key_here
\`\`\`

## Step 4: Import frontend

\`\`\`javascript
// Vanilla JS
import { BridgeClient } from './sts_bridge/client'

// React
import { useBridge } from './sts_bridge/hooks'
\`\`\`
```

**Step 4: Create modes.md**

Create `sts_bridge/docs/en/modes.md`:
```markdown
# Pipeline Modes

## transcribe_only

Audio → STT → Callback

Use when you only need to convert speech to text.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'transcribe_only',
  onTranscript: (text) => console.log('Transcript:', text)
})
\`\`\`

## voice_to_text

Audio → STT → LLM → Callback

Use when you need AI response as text (no audio).

\`\`\`javascript
const client = new BridgeClient({
  mode: 'voice_to_text',
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text)
})
\`\`\`

## voice_to_voice

Audio → STT → LLM → TTS → Callback

Full voice assistant experience.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'voice_to_voice',
  onTranscript: (text) => console.log('User:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})
\`\`\`

## speak_only

Text → TTS → Callback

Use when you only need text-to-speech.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'speak_only',
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})

client.speak('Hello, world!')
\`\`\`
```

**Step 5: Create frontend.md**

Create `sts_bridge/docs/en/frontend.md`:
```markdown
# Frontend Integration

## Vanilla JS

\`\`\`javascript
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
\`\`\`

## React Hooks

### useBridge (all-in-one)

\`\`\`jsx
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
\`\`\`

## Recording Modes

### VAD (default)

Automatically detects speech and sends when user stops talking.

\`\`\`javascript
const client = new BridgeClient({
  recordingMode: 'vad'
})
\`\`\`

### Push-to-talk

Manual control - call `stopRecording()` to send.

\`\`\`javascript
const client = new BridgeClient({
  recordingMode: 'push_to_talk'
})
\`\`\`
```

**Step 6: Commit**

```bash
git add sts_bridge/docs/en/
git commit -m "Add English documentation"
```

---

### Task 16: Create Russian documentation

**Files:**
- Create: `sts_bridge/docs/ru/README.md`
- Create: `sts_bridge/docs/ru/installation.md`
- Create: `sts_bridge/docs/ru/modes.md`
- Create: `sts_bridge/docs/ru/frontend.md`

**Step 1: Create Russian README**

Create `sts_bridge/docs/ru/README.md`:
```markdown
# StsBridge

Мост голос-текст и текст-голос для Rails приложений.

## Возможности

- **Несколько режимов pipeline:**
  - `transcribe_only` - Аудио → Текст
  - `voice_to_text` - Аудио → Текст → Ответ LLM
  - `voice_to_voice` - Аудио → Текст → LLM → Аудио
  - `speak_only` - Текст → Аудио

- **Гибкая запись:**
  - VAD (Voice Activity Detection) - автоматическая
  - Push-to-talk - ручное управление

- **Headless фронтенд:**
  - Vanilla JS класс `BridgeClient`
  - React hooks для простой интеграции

## Быстрый старт

\`\`\`bash
# Добавить в Gemfile
gem 'sts_bridge', path: '../sts_bridge'

# Установить
rails generate sts_bridge:install

# Установить API ключ
export OPENAI_API_KEY=your_key
\`\`\`

## Документация

- [Установка](installation.md)
- [Конфигурация](configuration.md)
- [Режимы Pipeline](modes.md)
- [Интеграция фронтенда](frontend.md)
```

**Step 2: Create Russian installation.md**

Create `sts_bridge/docs/ru/installation.md`:
```markdown
# Установка

## Требования

- Ruby >= 3.1
- Rails >= 7.0
- OpenAI API ключ

## Шаг 1: Добавить gem в Gemfile

\`\`\`ruby
gem 'sts_bridge', path: '../sts_bridge'
# или из git:
# gem 'sts_bridge', git: 'https://github.com/org/sts_bridge'
\`\`\`

## Шаг 2: Запустить генератор

\`\`\`bash
rails generate sts_bridge:install
\`\`\`

Создаёт:
- `config/initializers/sts_bridge.rb` - конфигурация
- `app/channels/bridge_channel.rb` - ActionCable канал
- `app/frontend/sts_bridge/` - файлы фронтенда

## Шаг 3: Установить OpenAI API ключ

\`\`\`bash
export OPENAI_API_KEY=your_key_here
\`\`\`

## Шаг 4: Импортировать фронтенд

\`\`\`javascript
// Vanilla JS
import { BridgeClient } from './sts_bridge/client'

// React
import { useBridge } from './sts_bridge/hooks'
\`\`\`
```

**Step 3: Create Russian modes.md**

Create `sts_bridge/docs/ru/modes.md`:
```markdown
# Режимы Pipeline

## transcribe_only

Аудио → STT → Callback

Используйте, когда нужно только преобразовать речь в текст.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'transcribe_only',
  onTranscript: (text) => console.log('Транскрипт:', text)
})
\`\`\`

## voice_to_text

Аудио → STT → LLM → Callback

Используйте, когда нужен ответ AI в виде текста (без аудио).

\`\`\`javascript
const client = new BridgeClient({
  mode: 'voice_to_text',
  onTranscript: (text) => console.log('Пользователь:', text),
  onResponse: (text) => console.log('AI:', text)
})
\`\`\`

## voice_to_voice

Аудио → STT → LLM → TTS → Callback

Полноценный голосовой ассистент.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'voice_to_voice',
  onTranscript: (text) => console.log('Пользователь:', text),
  onResponse: (text) => console.log('AI:', text),
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})
\`\`\`

## speak_only

Текст → TTS → Callback

Используйте, когда нужен только синтез речи.

\`\`\`javascript
const client = new BridgeClient({
  mode: 'speak_only',
  onAudio: (chunk) => audioPlayer.enqueue(chunk)
})

client.speak('Привет, мир!')
\`\`\`
```

**Step 4: Create Russian frontend.md**

Create `sts_bridge/docs/ru/frontend.md`:
```markdown
# Интеграция фронтенда

## Vanilla JS

\`\`\`javascript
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
\`\`\`

## React Hooks

### useBridge (всё в одном)

\`\`\`jsx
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
\`\`\`

## Режимы записи

### VAD (по умолчанию)

Автоматически определяет речь и отправляет, когда пользователь замолкает.

\`\`\`javascript
const client = new BridgeClient({
  recordingMode: 'vad'
})
\`\`\`

### Push-to-talk

Ручное управление - вызовите `stopRecording()` для отправки.

\`\`\`javascript
const client = new BridgeClient({
  recordingMode: 'push_to_talk'
})
\`\`\`
```

**Step 5: Commit**

```bash
git add sts_bridge/docs/ru/
git commit -m "Add Russian documentation"
```

---

## Phase 9: Finalization

### Task 17: Create gem README and spec helper

**Files:**
- Create: `sts_bridge/README.md`
- Create: `sts_bridge/spec/spec_helper.rb`
- Create: `sts_bridge/LICENSE.txt`

**Step 1: Create README**

Create `sts_bridge/README.md`:
```markdown
# StsBridge

Voice-to-text and text-to-voice bridge for Rails applications.

## Installation

Add to Gemfile:

\`\`\`ruby
gem 'sts_bridge'
\`\`\`

Run generator:

\`\`\`bash
rails generate sts_bridge:install
\`\`\`

## Documentation

- [English](docs/en/README.md)
- [Русский](docs/ru/README.md)

## License

MIT
```

**Step 2: Create spec_helper**

Create `sts_bridge/spec/spec_helper.rb`:
```ruby
# frozen_string_literal: true

require "bundler/setup"
require "sts_bridge"

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.disable_monkey_patching!
  config.order = :random
end

# Mock configuration
StsBridge.configure do |config|
  config.openai_api_key = "test_key"
end

# Mock provider classes for configuration
module StsBridge
  class Configuration
    def stt_provider
      Providers::OpenAI::STT
    end

    def llm_provider
      Providers::OpenAI::LLM
    end

    def tts_provider
      Providers::OpenAI::TTS
    end
  end
end
```

**Step 3: Create LICENSE**

Create `sts_bridge/LICENSE.txt`:
```
MIT License

Copyright (c) 2026

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

**Step 4: Run all tests**

```bash
cd sts_bridge && bundle install && bundle exec rspec
```

Expected: All tests pass

**Step 5: Final commit**

```bash
git add sts_bridge/
git commit -m "Complete sts_bridge gem with docs and tests"
```

---

## Summary

| Phase | Tasks | Description |
|-------|-------|-------------|
| 1 | 1-2 | Gem structure, configuration, errors |
| 2 | 3-4 | Provider base classes and OpenAI implementations |
| 3 | 5-9 | Pipeline architecture (4 modes) |
| 4 | 10 | Channel class for ActionCable integration |
| 5 | 11 | Rails install generator |
| 6 | 12-13 | Frontend vanilla JS (BridgeClient, AudioPlayer) |
| 7 | 14 | React hooks |
| 8 | 15-16 | Documentation (EN/RU) |
| 9 | 17 | README, specs, license |

**Total: 17 tasks**
