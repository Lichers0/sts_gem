# Voice AI Assistant Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a real-time voice AI assistant with Rails 8 + ActionCable + React, using OpenAI APIs (Whisper, GPT-4o-mini, TTS) with pluggable provider architecture.

**Architecture:** Isolated `lib/sts_voice/` module (future gem) handles voice pipeline. Thin ActionCable adapter in `app/channels/`. React frontend with VAD for speech detection. Full LLM response collected before display (barge-in only affects audio, not text log).

**Tech Stack:** Rails 8, ActionCable, RSpec, React 19, Tailwind 4, Vite, OpenAI APIs, Silero VAD (ONNX)

---

## Phase 1: Project Setup

### Task 1.1: Add Required Gems

**Files:**
- Modify: `Gemfile`

**Step 1: Add gems to Gemfile**

Add after line 54:

```ruby
# Voice AI dependencies
gem "concurrent-ruby", "~> 1.2"  # Thread-safe operations
gem "faraday", "~> 2.9"          # HTTP client for APIs
gem "faraday-multipart", "~> 1.0" # Multipart uploads for Whisper

group :development, :test do
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails", "~> 6.4"
  gem "webmock", "~> 3.23"        # Mock HTTP requests
end
```

**Step 2: Install gems**

Run: `bundle install`
Expected: Successfully installed gems

**Step 3: Setup RSpec**

Run: `bin/rails generate rspec:install`
Expected: Creates `spec/spec_helper.rb`, `spec/rails_helper.rb`, `.rspec`

**Step 4: Commit**

```bash
git add Gemfile Gemfile.lock spec/ .rspec
git commit -m "Add RSpec and Voice AI dependencies"
```

---

### Task 1.2: Create Directory Structure

**Files:**
- Create: `lib/sts_voice/` directory tree
- Create: `spec/lib/sts_voice/` directory tree

**Step 1: Create directories**

Run:
```bash
mkdir -p lib/sts_voice/{session,pipeline,providers/{base,openai},protocol,cable}
mkdir -p spec/lib/sts_voice/{session,pipeline,providers/openai,protocol}
mkdir -p app/frontend/components/VoiceChat
mkdir -p app/frontend/hooks
mkdir -p app/frontend/lib
```

**Step 2: Create .keep files**

Run:
```bash
touch lib/sts_voice/.keep
touch spec/lib/sts_voice/.keep
touch app/frontend/components/VoiceChat/.keep
touch app/frontend/hooks/.keep
touch app/frontend/lib/.keep
```

**Step 3: Commit**

```bash
git add lib/sts_voice spec/lib/sts_voice app/frontend
git commit -m "Create Voice AI directory structure"
```

---

### Task 1.3: Create Entry Point and Configuration

**Files:**
- Create: `lib/sts_voice.rb`
- Create: `lib/sts_voice/version.rb`
- Create: `lib/sts_voice/errors.rb`
- Create: `lib/sts_voice/configuration.rb`
- Test: `spec/lib/sts_voice/configuration_spec.rb`

**Step 1: Write configuration test**

```ruby
# spec/lib/sts_voice/configuration_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Configuration do
  subject(:config) { described_class.new }

  describe "defaults" do
    it "has default whisper_model" do
      expect(config.whisper_model).to eq("whisper-1")
    end

    it "has default chat_model" do
      expect(config.chat_model).to eq("gpt-4o-mini")
    end

    it "has default tts_model" do
      expect(config.tts_model).to eq("tts-1")
    end

    it "has default language" do
      expect(config.default_language).to eq("ru")
    end

    it "reads openai_api_key from ENV" do
      allow(ENV).to receive(:[]).with("OPENAI_API_KEY").and_return("test-key")
      expect(config.openai_api_key).to eq("test-key")
    end
  end

  describe "#stt_provider" do
    it "returns Whisper provider class" do
      expect(config.stt_provider).to eq(StsVoice::Providers::OpenAI::Whisper)
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/configuration_spec.rb`
Expected: FAIL with "uninitialized constant StsVoice"

**Step 3: Create version.rb**

```ruby
# lib/sts_voice/version.rb
module StsVoice
  VERSION = "0.1.0"
end
```

**Step 4: Create errors.rb**

```ruby
# lib/sts_voice/errors.rb
module StsVoice
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class STTError < Error; end
  class LLMError < Error; end
  class TTSError < Error; end
  class SessionError < Error; end
end
```

**Step 5: Create configuration.rb**

```ruby
# lib/sts_voice/configuration.rb
module StsVoice
  class Configuration
    attr_accessor :openai_api_key,
                  :whisper_model,
                  :chat_model,
                  :tts_model,
                  :system_prompt,
                  :default_language,
                  :default_voice,
                  :max_context_messages,
                  :logger

    def initialize
      @openai_api_key = ENV["OPENAI_API_KEY"]
      @whisper_model = "whisper-1"
      @chat_model = "gpt-4o-mini"
      @tts_model = "tts-1"
      @default_language = "ru"
      @default_voice = "nova"
      @max_context_messages = 20
      @system_prompt = nil
      @logger = nil
    end

    def stt_provider
      Providers::OpenAI::Whisper
    end

    def llm_provider
      Providers::OpenAI::Chat
    end

    def tts_provider
      Providers::OpenAI::TTS
    end

    def validate!
      raise ConfigurationError, "openai_api_key is required" if openai_api_key.nil? || openai_api_key.empty?
    end
  end
end
```

**Step 6: Create main entry point**

```ruby
# lib/sts_voice.rb
require_relative "sts_voice/version"
require_relative "sts_voice/errors"
require_relative "sts_voice/configuration"

module StsVoice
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

**Step 7: Add autoload to Rails**

```ruby
# config/initializers/sts_voice.rb
require "sts_voice"

StsVoice.configure do |config|
  config.openai_api_key = Rails.application.credentials.dig(:openai, :api_key) || ENV["OPENAI_API_KEY"]
  config.default_language = "ru"
  config.system_prompt = <<~PROMPT
    You are a voice assistant. Keep responses brief and conversational.
  PROMPT
end
```

**Step 8: Run test to verify it passes**

Run: `bundle exec rspec spec/lib/sts_voice/configuration_spec.rb`
Expected: PASS (need to stub provider classes first, see step 9)

**Step 9: Create stub provider classes for test**

```ruby
# lib/sts_voice/providers/base/stt.rb
module StsVoice
  module Providers
    module Base
      class STT
        def start_stream(language:)
          raise NotImplementedError
        end

        def push_audio(handle, chunk)
          raise NotImplementedError
        end

        def on_partial(&block)
          @on_partial = block
        end

        def finalize(handle)
          raise NotImplementedError
        end
      end
    end
  end
end
```

```ruby
# lib/sts_voice/providers/openai/whisper.rb
require_relative "../base/stt"

module StsVoice
  module Providers
    module OpenAI
      class Whisper < Base::STT
        # Implementation in Task 3.1
      end
    end
  end
end
```

**Step 10: Update sts_voice.rb with requires**

```ruby
# lib/sts_voice.rb
require_relative "sts_voice/version"
require_relative "sts_voice/errors"
require_relative "sts_voice/configuration"

require_relative "sts_voice/providers/base/stt"
require_relative "sts_voice/providers/base/llm"
require_relative "sts_voice/providers/base/tts"

require_relative "sts_voice/providers/openai/whisper"
require_relative "sts_voice/providers/openai/chat"
require_relative "sts_voice/providers/openai/tts"

module StsVoice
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
      config.logger
    end
  end
end
```

**Step 11: Create stub LLM and TTS base classes**

```ruby
# lib/sts_voice/providers/base/llm.rb
module StsVoice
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

```ruby
# lib/sts_voice/providers/base/tts.rb
module StsVoice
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

```ruby
# lib/sts_voice/providers/openai/chat.rb
require_relative "../base/llm"

module StsVoice
  module Providers
    module OpenAI
      class Chat < Base::LLM
        # Implementation in Task 3.2
      end
    end
  end
end
```

```ruby
# lib/sts_voice/providers/openai/tts.rb
require_relative "../base/tts"

module StsVoice
  module Providers
    module OpenAI
      class TTS < Base::TTS
        # Implementation in Task 3.3
      end
    end
  end
end
```

**Step 12: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/`
Expected: PASS

**Step 13: Commit**

```bash
git add lib/sts_voice config/initializers/sts_voice.rb spec/lib/sts_voice
git commit -m "Add StsVoice configuration and entry point"
```

---

## Phase 2: Session Management

### Task 2.1: Implement StateMachine

**Files:**
- Create: `lib/sts_voice/session/state_machine.rb`
- Test: `spec/lib/sts_voice/session/state_machine_spec.rb`

**Step 1: Write state machine tests**

```ruby
# spec/lib/sts_voice/session/state_machine_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Session::StateMachine do
  let(:session) { double("Session", touch!: true) }
  subject(:machine) { described_class.new(session) }

  describe "initial state" do
    it "starts in idle state" do
      expect(machine.state).to eq(:idle)
    end

    it "is idle?" do
      expect(machine).to be_idle
    end
  end

  describe "transitions from idle" do
    it "transitions to listening on voice_started" do
      expect(machine.trigger(:voice_started)).to be true
      expect(machine.state).to eq(:listening)
    end

    it "does not transition on invalid event" do
      expect(machine.trigger(:end_of_speech)).to be false
      expect(machine.state).to eq(:idle)
    end
  end

  describe "transitions from listening" do
    before { machine.trigger(:voice_started) }

    it "transitions to processing on end_of_speech" do
      expect(machine.trigger(:end_of_speech)).to be true
      expect(machine.state).to eq(:processing)
    end

    it "transitions to idle on silence_timeout" do
      expect(machine.trigger(:silence_timeout)).to be true
      expect(machine.state).to eq(:idle)
    end
  end

  describe "transitions from processing" do
    before do
      machine.trigger(:voice_started)
      machine.trigger(:end_of_speech)
    end

    it "transitions to speaking on first_audio" do
      expect(machine.trigger(:first_audio)).to be true
      expect(machine.state).to eq(:speaking)
    end
  end

  describe "transitions from speaking" do
    before do
      machine.trigger(:voice_started)
      machine.trigger(:end_of_speech)
      machine.trigger(:first_audio)
    end

    it "transitions to idle on audio_ended" do
      expect(machine.trigger(:audio_ended)).to be true
      expect(machine.state).to eq(:idle)
    end

    it "transitions to listening on barge_in" do
      expect(machine.trigger(:barge_in)).to be true
      expect(machine.state).to eq(:listening)
    end
  end

  describe "callbacks" do
    it "calls state_changed callback on transition" do
      called = false
      machine.on(:state_changed) { |from, to| called = [from, to] }

      machine.trigger(:voice_started)

      expect(called).to eq([:idle, :listening])
    end

    it "calls event-specific callback" do
      called = false
      machine.on(:voice_started) { called = true }

      machine.trigger(:voice_started)

      expect(called).to be true
    end
  end

  describe "#can?" do
    it "returns true for valid transitions" do
      expect(machine.can?(:voice_started)).to be true
    end

    it "returns false for invalid transitions" do
      expect(machine.can?(:barge_in)).to be false
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/session/state_machine_spec.rb`
Expected: FAIL with "uninitialized constant"

**Step 3: Implement StateMachine**

```ruby
# lib/sts_voice/session/state_machine.rb
module StsVoice
  module Session
    class StateMachine
      STATES = %i[idle listening processing speaking].freeze

      TRANSITIONS = {
        idle:       { voice_started: :listening },
        listening:  { end_of_speech: :processing, silence_timeout: :idle, error: :idle },
        processing: { first_audio: :speaking, error: :idle },
        speaking:   { audio_ended: :idle, barge_in: :listening, error: :idle }
      }.freeze

      attr_reader :state, :session, :previous_state

      def initialize(session)
        @session = session
        @state = :idle
        @previous_state = nil
        @listeners = Hash.new { |h, k| h[k] = [] }
        @mutex = Mutex.new
      end

      def trigger(event)
        @mutex.synchronize do
          new_state = TRANSITIONS.dig(@state, event)
          return false unless new_state

          @previous_state = @state
          @state = new_state
          @session.touch!

          emit(:state_changed, @previous_state, @state)
          emit(event)

          true
        end
      end

      def on(event, &block)
        @listeners[event] << block
      end

      def off(event, &block)
        @listeners[event].delete(block)
      end

      def can?(event)
        TRANSITIONS.dig(@state, event).present?
      end

      def idle?
        @state == :idle
      end

      def listening?
        @state == :listening
      end

      def processing?
        @state == :processing
      end

      def speaking?
        @state == :speaking
      end

      def reset!
        @mutex.synchronize do
          @previous_state = @state
          @state = :idle
          emit(:reset)
        end
      end

      private

      def emit(event, *args)
        @listeners[event].each do |callback|
          callback.call(*args)
        rescue => e
          StsVoice.logger&.error("StateMachine callback error: #{e.message}")
        end
      end
    end
  end
end
```

**Step 4: Add require to sts_voice.rb**

Add to `lib/sts_voice.rb` after provider requires:

```ruby
require_relative "sts_voice/session/state_machine"
```

**Step 5: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/session/state_machine_spec.rb`
Expected: PASS

**Step 6: Commit**

```bash
git add lib/sts_voice/session/state_machine.rb spec/lib/sts_voice/session/state_machine_spec.rb lib/sts_voice.rb
git commit -m "Implement Session::StateMachine with transitions"
```

---

### Task 2.2: Implement Session State

**Files:**
- Create: `lib/sts_voice/session/state.rb`
- Test: `spec/lib/sts_voice/session/state_spec.rb`

**Step 1: Write state tests**

```ruby
# spec/lib/sts_voice/session/state_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Session::State do
  subject(:state) { described_class.new(id: "test-123", language: "en") }

  describe "initialization" do
    it "sets id" do
      expect(state.id).to eq("test-123")
    end

    it "sets language" do
      expect(state.language).to eq("en")
    end

    it "initializes empty messages" do
      expect(state.messages).to eq([])
    end

    it "creates state machine" do
      expect(state.state_machine).to be_a(StsVoice::Session::StateMachine)
    end
  end

  describe "#add_message" do
    it "adds message to history" do
      state.add_message(role: :user, content: "Hello")

      expect(state.messages.size).to eq(1)
      expect(state.messages.first[:role]).to eq(:user)
      expect(state.messages.first[:content]).to eq("Hello")
    end

    it "includes timestamp" do
      freeze_time do
        state.add_message(role: :user, content: "Hello")
        expect(state.messages.first[:timestamp]).to eq(Time.current)
      end
    end
  end

  describe "#last_user_message" do
    before do
      state.add_message(role: :user, content: "First")
      state.add_message(role: :assistant, content: "Response")
      state.add_message(role: :user, content: "Second")
    end

    it "returns last user message" do
      expect(state.last_user_message[:content]).to eq("Second")
    end
  end

  describe "#expired?" do
    it "returns false for fresh session" do
      expect(state.expired?(3600)).to be false
    end

    it "returns true for old session" do
      travel 2.hours do
        expect(state.expired?(3600)).to be true
      end
    end
  end

  describe "#to_h" do
    it "returns hash representation" do
      hash = state.to_h

      expect(hash[:id]).to eq("test-123")
      expect(hash[:language]).to eq("en")
      expect(hash[:state]).to eq(:idle)
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/session/state_spec.rb`
Expected: FAIL

**Step 3: Implement State**

```ruby
# lib/sts_voice/session/state.rb
module StsVoice
  module Session
    class State
      attr_reader :id, :created_at
      attr_accessor :language, :voice, :metadata

      def initialize(id:, language: nil, voice: nil, metadata: {})
        @id = id
        @language = language || StsVoice.config.default_language
        @voice = voice || StsVoice.config.default_voice
        @metadata = metadata
        @messages = []
        @created_at = Time.current
        @last_activity_at = Time.current
        @state_machine = StateMachine.new(self)
      end

      def state_machine
        @state_machine
      end

      def current_state
        @state_machine.state
      end

      def messages
        @messages.dup.freeze
      end

      def add_message(role:, content:)
        @messages << {
          role: role.to_sym,
          content: content,
          timestamp: Time.current
        }
        touch!
        trim_messages_if_needed
      end

      def last_user_message
        @messages.reverse.find { |m| m[:role] == :user }
      end

      def last_assistant_message
        @messages.reverse.find { |m| m[:role] == :assistant }
      end

      def clear_messages!
        @messages = []
      end

      def touch!
        @last_activity_at = Time.current
      end

      def idle_time
        Time.current - @last_activity_at
      end

      def expired?(ttl = 3600)
        idle_time > ttl
      end

      def to_h
        {
          id: @id,
          language: @language,
          voice: @voice,
          state: current_state,
          messages_count: @messages.size,
          created_at: @created_at,
          last_activity_at: @last_activity_at
        }
      end

      private

      def trim_messages_if_needed
        max_messages = StsVoice.config.max_context_messages || 20

        if @messages.size > max_messages
          @messages = @messages.last(max_messages)
        end
      end
    end
  end
end
```

**Step 4: Add require to sts_voice.rb**

```ruby
require_relative "sts_voice/session/state"
```

**Step 5: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/session/state_spec.rb`
Expected: PASS

**Step 6: Commit**

```bash
git add lib/sts_voice/session/state.rb spec/lib/sts_voice/session/state_spec.rb lib/sts_voice.rb
git commit -m "Implement Session::State with message history"
```

---

### Task 2.3: Implement Session Manager

**Files:**
- Create: `lib/sts_voice/session/manager.rb`
- Create: `lib/sts_voice/session/in_memory_store.rb`
- Test: `spec/lib/sts_voice/session/manager_spec.rb`

**Step 1: Write manager tests**

```ruby
# spec/lib/sts_voice/session/manager_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Session::Manager do
  before { described_class.clear! }

  describe ".create" do
    it "creates session with generated id" do
      session = described_class.create

      expect(session).to be_a(StsVoice::Session::State)
      expect(session.id).to be_present
    end

    it "creates session with given id" do
      session = described_class.create(id: "custom-id")

      expect(session.id).to eq("custom-id")
    end

    it "stores session" do
      session = described_class.create(id: "test-1")

      expect(described_class.find("test-1")).to eq(session)
    end
  end

  describe ".find" do
    it "returns nil for unknown id" do
      expect(described_class.find("unknown")).to be_nil
    end

    it "returns stored session" do
      created = described_class.create(id: "test-2")

      expect(described_class.find("test-2")).to eq(created)
    end
  end

  describe ".find_or_create" do
    it "creates new session if not exists" do
      session = described_class.find_or_create("new-id", language: "en")

      expect(session.id).to eq("new-id")
      expect(session.language).to eq("en")
    end

    it "returns existing session" do
      existing = described_class.create(id: "existing", language: "ru")
      found = described_class.find_or_create("existing", language: "en")

      expect(found).to eq(existing)
      expect(found.language).to eq("ru") # Original language preserved
    end
  end

  describe ".remove" do
    it "removes session" do
      described_class.create(id: "to-remove")
      described_class.remove("to-remove")

      expect(described_class.find("to-remove")).to be_nil
    end
  end

  describe ".active_count" do
    it "returns count of active sessions" do
      described_class.create
      described_class.create

      expect(described_class.active_count).to eq(2)
    end
  end

  describe ".cleanup_expired!" do
    it "removes expired sessions" do
      described_class.create(id: "old")

      travel 2.hours do
        described_class.cleanup_expired!(3600)
      end

      expect(described_class.find("old")).to be_nil
    end

    it "keeps fresh sessions" do
      session = described_class.create(id: "fresh")

      described_class.cleanup_expired!(3600)

      expect(described_class.find("fresh")).to eq(session)
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/session/manager_spec.rb`
Expected: FAIL

**Step 3: Implement InMemoryStore**

```ruby
# lib/sts_voice/session/in_memory_store.rb
require "concurrent"

module StsVoice
  module Session
    class InMemoryStore
      def initialize
        @sessions = Concurrent::Map.new
      end

      def get(id)
        @sessions[id]
      end

      def set(id, session)
        @sessions[id] = session
      end

      def delete(id)
        @sessions.delete(id)
      end

      def exists?(id)
        @sessions.key?(id)
      end

      def size
        @sessions.size
      end

      def each(&block)
        @sessions.each(&block)
      end

      def all
        @sessions.values
      end

      def clear!
        @sessions.clear
      end
    end
  end
end
```

**Step 4: Implement Manager**

```ruby
# lib/sts_voice/session/manager.rb
module StsVoice
  module Session
    class Manager
      class << self
        def store
          @store ||= InMemoryStore.new
        end

        def use_store(store_instance)
          @store = store_instance
        end

        def create(id: nil, **options)
          id ||= generate_id
          session = State.new(id: id, **options)
          store.set(id, session)
          session
        end

        def find(id)
          store.get(id)
        end

        def find_or_create(id, **options)
          find(id) || create(id: id, **options)
        end

        def remove(id)
          store.delete(id)
        end

        def exists?(id)
          store.exists?(id)
        end

        def active_count
          store.size
        end

        def cleanup_expired!(ttl = 3600)
          store.each do |id, session|
            remove(id) if session.expired?(ttl)
          end
        end

        def all
          store.all
        end

        def clear!
          store.clear!
        end

        private

        def generate_id
          SecureRandom.uuid
        end
      end
    end
  end
end
```

**Step 5: Add requires to sts_voice.rb**

```ruby
require_relative "sts_voice/session/in_memory_store"
require_relative "sts_voice/session/manager"
```

**Step 6: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/session/manager_spec.rb`
Expected: PASS

**Step 7: Commit**

```bash
git add lib/sts_voice/session/manager.rb lib/sts_voice/session/in_memory_store.rb spec/lib/sts_voice/session/manager_spec.rb lib/sts_voice.rb
git commit -m "Implement Session::Manager with InMemoryStore"
```

---

## Phase 3: OpenAI Providers

### Task 3.1: Implement Whisper STT Provider

**Files:**
- Modify: `lib/sts_voice/providers/openai/whisper.rb`
- Test: `spec/lib/sts_voice/providers/openai/whisper_spec.rb`

**Step 1: Write Whisper tests**

```ruby
# spec/lib/sts_voice/providers/openai/whisper_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Providers::OpenAI::Whisper do
  subject(:provider) { described_class.new }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "#start_stream" do
    it "returns a stream handle" do
      handle = provider.start_stream(language: "ru")

      expect(handle).to be_a(described_class::StreamHandle)
      expect(handle.language).to eq("ru")
      expect(handle.chunks).to eq([])
    end
  end

  describe "#push_audio" do
    it "accumulates audio chunks" do
      handle = provider.start_stream(language: "ru")

      provider.push_audio(handle, "chunk1")
      provider.push_audio(handle, "chunk2")

      expect(handle.chunks).to eq(["chunk1", "chunk2"])
    end
  end

  describe "#finalize" do
    let(:handle) { provider.start_stream(language: "ru") }

    before do
      provider.push_audio(handle, "audio_data")
    end

    it "returns empty string for empty audio" do
      empty_handle = provider.start_stream(language: "ru")
      expect(provider.finalize(empty_handle)).to eq("")
    end

    it "calls OpenAI API and returns transcript" do
      stub_request(:post, "https://api.openai.com/v1/audio/transcriptions")
        .to_return(
          status: 200,
          body: { text: "Hello world" }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      result = provider.finalize(handle)

      expect(result).to eq("Hello world")
    end

    it "includes language in request" do
      stub_request(:post, "https://api.openai.com/v1/audio/transcriptions")
        .with(body: /name="language"\r\n\r\nru/)
        .to_return(
          status: 200,
          body: { text: "Привет" }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      provider.finalize(handle)

      expect(WebMock).to have_requested(:post, "https://api.openai.com/v1/audio/transcriptions")
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/whisper_spec.rb`
Expected: FAIL

**Step 3: Implement Whisper provider**

```ruby
# lib/sts_voice/providers/openai/whisper.rb
require "faraday"
require "faraday/multipart"

module StsVoice
  module Providers
    module OpenAI
      class Whisper < Base::STT
        ENDPOINT = "https://api.openai.com/v1/audio/transcriptions"

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.whisper_model || "whisper-1"
        end

        def start_stream(language:)
          StreamHandle.new(language: language, chunks: [])
        end

        def push_audio(handle, chunk)
          handle.chunks << chunk
        end

        def finalize(handle)
          audio_data = handle.chunks.join
          return "" if audio_data.empty?

          response = transcribe(audio_data, handle.language)
          response["text"] || ""
        rescue => e
          StsVoice.logger&.error("Whisper error: #{e.message}")
          raise STTError, "Transcription failed: #{e.message}"
        end

        private

        def transcribe(audio_data, language)
          conn = Faraday.new do |f|
            f.request :multipart
            f.request :url_encoded
            f.adapter Faraday.default_adapter
          end

          response = conn.post(ENDPOINT) do |req|
            req.headers["Authorization"] = "Bearer #{@api_key}"
            req.body = {
              file: Faraday::Multipart::FilePart.new(
                StringIO.new(audio_data),
                "audio/webm",
                "audio.webm"
              ),
              model: @model,
              language: language
            }
          end

          JSON.parse(response.body)
        end

        class StreamHandle
          attr_accessor :language, :chunks

          def initialize(language:, chunks:)
            @language = language
            @chunks = chunks
          end
        end
      end
    end
  end
end
```

**Step 4: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/whisper_spec.rb`
Expected: PASS

**Step 5: Commit**

```bash
git add lib/sts_voice/providers/openai/whisper.rb spec/lib/sts_voice/providers/openai/whisper_spec.rb
git commit -m "Implement OpenAI Whisper STT provider"
```

---

### Task 3.2: Implement Chat LLM Provider

**Files:**
- Modify: `lib/sts_voice/providers/openai/chat.rb`
- Test: `spec/lib/sts_voice/providers/openai/chat_spec.rb`

**Step 1: Write Chat tests**

```ruby
# spec/lib/sts_voice/providers/openai/chat_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Providers::OpenAI::Chat do
  subject(:provider) { described_class.new }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
    allow(StsVoice.config).to receive(:system_prompt).and_return("You are helpful.")
  end

  describe "#stream_completion" do
    let(:messages) { [{ role: :user, content: "Hello" }] }
    let(:chunks) { [] }
    let(:sentences) { [] }

    it "streams chunks from OpenAI" do
      sse_response = <<~SSE
        data: {"choices":[{"delta":{"content":"Hi"}}]}

        data: {"choices":[{"delta":{"content":" there"}}]}

        data: {"choices":[{"delta":{"content":"!"}}]}

        data: [DONE]
      SSE

      stub_request(:post, "https://api.openai.com/v1/chat/completions")
        .to_return(status: 200, body: sse_response)

      provider.stream_completion(
        messages: messages,
        on_chunk: ->(chunk) { chunks << chunk }
      )

      expect(chunks).to eq(["Hi", " there", "!"])
    end

    it "detects sentences for TTS" do
      sse_response = <<~SSE
        data: {"choices":[{"delta":{"content":"Hello"}}]}

        data: {"choices":[{"delta":{"content":"."}}]}

        data: {"choices":[{"delta":{"content":" How"}}]}

        data: {"choices":[{"delta":{"content":" are you?"}}]}

        data: [DONE]
      SSE

      stub_request(:post, "https://api.openai.com/v1/chat/completions")
        .to_return(status: 200, body: sse_response)

      provider.stream_completion(
        messages: messages,
        on_chunk: ->(chunk) { chunks << chunk },
        on_sentence: ->(sentence) { sentences << sentence }
      )

      expect(sentences).to include("Hello.")
    end
  end

  describe "#cancel!" do
    it "sets cancelled flag" do
      provider.cancel!

      expect(provider.instance_variable_get(:@cancelled)).to be true
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/chat_spec.rb`
Expected: FAIL

**Step 3: Implement Chat provider**

```ruby
# lib/sts_voice/providers/openai/chat.rb
require "faraday"
require "json"

module StsVoice
  module Providers
    module OpenAI
      class Chat < Base::LLM
        ENDPOINT = "https://api.openai.com/v1/chat/completions"
        SENTENCE_ENDINGS = /(?<=[.!?])\s*/

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.chat_model || "gpt-4o-mini"
          @cancelled = false
        end

        def stream_completion(messages:, on_chunk:, on_sentence: nil)
          @cancelled = false
          sentence_buffer = ""

          conn = Faraday.new do |f|
            f.options.timeout = 60
            f.adapter Faraday.default_adapter
          end

          response = conn.post(ENDPOINT) do |req|
            req.headers["Authorization"] = "Bearer #{@api_key}"
            req.headers["Content-Type"] = "application/json"
            req.body = {
              model: @model,
              messages: format_messages(messages),
              stream: true
            }.to_json
          end

          parse_sse_response(response.body) do |content|
            break if @cancelled

            on_chunk.call(content)

            if on_sentence
              sentence_buffer += content

              while sentence_buffer =~ SENTENCE_ENDINGS
                parts = sentence_buffer.split(SENTENCE_ENDINGS, 2)
                sentence = parts[0]
                sentence_buffer = parts[1] || ""
                on_sentence.call(sentence) unless sentence.strip.empty?
              end
            end
          end

          # Flush remaining buffer
          if on_sentence && !@cancelled && !sentence_buffer.strip.empty?
            on_sentence.call(sentence_buffer.strip)
          end
        rescue => e
          StsVoice.logger&.error("Chat error: #{e.message}")
          raise LLMError, "Chat completion failed: #{e.message}"
        end

        def cancel!
          @cancelled = true
        end

        private

        def format_messages(messages)
          system_prompt = StsVoice.config.system_prompt || "You are a helpful voice assistant."

          formatted = [{ role: "system", content: system_prompt }]

          messages.each do |msg|
            formatted << {
              role: msg[:role].to_s,
              content: msg[:content]
            }
          end

          formatted
        end

        def parse_sse_response(body)
          body.each_line do |line|
            next unless line.start_with?("data: ")

            data = line.sub("data: ", "").strip
            next if data == "[DONE]"

            begin
              json = JSON.parse(data)
              content = json.dig("choices", 0, "delta", "content")
              yield content if content
            rescue JSON::ParserError
              # Skip malformed chunks
            end
          end
        end
      end
    end
  end
end
```

**Step 4: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/chat_spec.rb`
Expected: PASS

**Step 5: Commit**

```bash
git add lib/sts_voice/providers/openai/chat.rb spec/lib/sts_voice/providers/openai/chat_spec.rb
git commit -m "Implement OpenAI Chat LLM provider with streaming"
```

---

### Task 3.3: Implement TTS Provider

**Files:**
- Modify: `lib/sts_voice/providers/openai/tts.rb`
- Test: `spec/lib/sts_voice/providers/openai/tts_spec.rb`

**Step 1: Write TTS tests**

```ruby
# spec/lib/sts_voice/providers/openai/tts_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Providers::OpenAI::TTS do
  subject(:provider) { described_class.new }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "#synthesize" do
    it "returns an enumerator" do
      stub_request(:post, "https://api.openai.com/v1/audio/speech")
        .to_return(status: 200, body: "audio_data")

      result = provider.synthesize(text: "Hello", voice: "nova", language: "en")

      expect(result).to be_a(Enumerator)
    end

    it "yields audio chunks" do
      stub_request(:post, "https://api.openai.com/v1/audio/speech")
        .to_return(status: 200, body: "audio_chunk_data")

      chunks = []
      provider.synthesize(text: "Hello", voice: "nova", language: "en").each do |chunk|
        chunks << chunk
      end

      expect(chunks.join).to eq("audio_chunk_data")
    end

    it "uses correct voice for language" do
      stub_request(:post, "https://api.openai.com/v1/audio/speech")
        .with(body: hash_including(voice: "nova"))
        .to_return(status: 200, body: "audio")

      provider.synthesize(text: "Привет", voice: nil, language: "ru").to_a

      expect(WebMock).to have_requested(:post, "https://api.openai.com/v1/audio/speech")
    end
  end

  describe "#cancel!" do
    it "sets cancelled flag" do
      provider.cancel!

      expect(provider.instance_variable_get(:@cancelled)).to be true
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/tts_spec.rb`
Expected: FAIL

**Step 3: Implement TTS provider**

```ruby
# lib/sts_voice/providers/openai/tts.rb
require "faraday"
require "json"

module StsVoice
  module Providers
    module OpenAI
      class TTS < Base::TTS
        ENDPOINT = "https://api.openai.com/v1/audio/speech"

        VOICES = {
          "ru" => "nova",
          "en" => "alloy"
        }.freeze

        def initialize
          @api_key = StsVoice.config.openai_api_key
          @model = StsVoice.config.tts_model || "tts-1"
          @cancelled = false
        end

        def synthesize(text:, voice: nil, language: "ru")
          @cancelled = false

          voice ||= VOICES[language] || "nova"

          Enumerator.new do |yielder|
            conn = Faraday.new do |f|
              f.options.timeout = 30
              f.adapter Faraday.default_adapter
            end

            response = conn.post(ENDPOINT) do |req|
              req.headers["Authorization"] = "Bearer #{@api_key}"
              req.headers["Content-Type"] = "application/json"
              req.body = {
                model: @model,
                input: text,
                voice: voice,
                response_format: "mp3",
                speed: 1.0
              }.to_json
            end

            if response.success?
              # For streaming, we'd need chunked response
              # For now, yield entire response
              yielder << response.body unless @cancelled
            else
              error = JSON.parse(response.body) rescue { "error" => response.body }
              raise TTSError, "TTS failed: #{error}"
            end
          end
        rescue => e
          StsVoice.logger&.error("TTS error: #{e.message}")
          raise TTSError, "Speech synthesis failed: #{e.message}"
        end

        def cancel!
          @cancelled = true
        end
      end
    end
  end
end
```

**Step 4: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/providers/openai/tts_spec.rb`
Expected: PASS

**Step 5: Commit**

```bash
git add lib/sts_voice/providers/openai/tts.rb spec/lib/sts_voice/providers/openai/tts_spec.rb
git commit -m "Implement OpenAI TTS provider"
```

---

## Phase 4: Pipeline

### Task 4.1: Implement BargeInHandler

**Files:**
- Create: `lib/sts_voice/pipeline/barge_in_handler.rb`
- Test: `spec/lib/sts_voice/pipeline/barge_in_handler_spec.rb`

**Step 1: Write BargeInHandler tests**

```ruby
# spec/lib/sts_voice/pipeline/barge_in_handler_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Pipeline::BargeInHandler do
  let(:session) { StsVoice::Session::State.new(id: "test") }
  let(:orchestrator) { double("Orchestrator", cancel_all!: true, current_response: "Hello world") }
  let(:broadcaster) { double("Broadcaster", call: true) }

  subject(:handler) do
    described_class.new(
      session: session,
      orchestrator: orchestrator,
      broadcaster: broadcaster
    )
  end

  describe "#can_interrupt?" do
    it "returns false when not speaking" do
      expect(handler.can_interrupt?).to be false
    end

    it "returns true when speaking" do
      session.state_machine.trigger(:voice_started)
      session.state_machine.trigger(:end_of_speech)
      session.state_machine.trigger(:first_audio)

      expect(handler.can_interrupt?).to be true
    end
  end

  describe "#interrupt!" do
    before do
      session.state_machine.trigger(:voice_started)
      session.state_machine.trigger(:end_of_speech)
      session.state_machine.trigger(:first_audio)
    end

    it "cancels orchestrator" do
      expect(orchestrator).to receive(:cancel_all!)
      handler.interrupt!
    end

    it "triggers barge_in on state machine" do
      handler.interrupt!
      expect(session.state_machine.state).to eq(:listening)
    end

    it "broadcasts generation_stopped" do
      expect(broadcaster).to receive(:call).with(:generation_stopped, hash_including(:interrupted))
      handler.interrupt!
    end

    it "captures interrupted response" do
      handler.interrupt!
      expect(handler.interrupted_response).to eq("Hello world")
    end

    it "returns false when cannot interrupt" do
      session.state_machine.trigger(:audio_ended) # Back to idle
      expect(handler.interrupt!).to be false
    end
  end

  describe "#build_context_message" do
    it "returns nil when not interrupted" do
      expect(handler.build_context_message).to be_nil
    end

    it "returns context message after interruption" do
      session.state_machine.trigger(:voice_started)
      session.state_machine.trigger(:end_of_speech)
      session.state_machine.trigger(:first_audio)

      handler.interrupt!
      message = handler.build_context_message

      expect(message[:role]).to eq(:system)
      expect(message[:content]).to include("Hello world")
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/pipeline/barge_in_handler_spec.rb`
Expected: FAIL

**Step 3: Implement BargeInHandler**

```ruby
# lib/sts_voice/pipeline/barge_in_handler.rb
module StsVoice
  module Pipeline
    class BargeInHandler
      attr_reader :session, :orchestrator, :broadcaster, :interrupted_response

      def initialize(session:, orchestrator:, broadcaster:)
        @session = session
        @orchestrator = orchestrator
        @broadcaster = broadcaster
        @interrupted_response = nil
        @interrupt_position = 0

        setup_listeners
      end

      def can_interrupt?
        session.state_machine.can?(:barge_in)
      end

      def interrupt!
        return false unless can_interrupt?

        capture_interrupted_state
        orchestrator.cancel_all!
        session.state_machine.trigger(:barge_in)

        broadcaster.call(:generation_stopped, {
          interrupted: true,
          partial_response: @interrupted_response
        })

        true
      end

      def interrupted?
        @interrupted_response.present?
      end

      def clear_interrupted!
        @interrupted_response = nil
        @interrupt_position = 0
      end

      def build_context_message
        return nil unless interrupted?

        {
          role: :system,
          content: "[User interrupted previous response. " \
                   "Was said: \"#{@interrupted_response}\". " \
                   "Consider this in next response if relevant.]"
        }
      end

      private

      def setup_listeners
        session.state_machine.on(:state_changed) do |from, to|
          if from == :listening && to == :processing
            clear_interrupted!
          end
        end
      end

      def capture_interrupted_state
        @interrupted_response = orchestrator.current_response.dup
        @interrupt_position = @interrupted_response&.length || 0
      end
    end
  end
end
```

**Step 4: Add require to sts_voice.rb**

```ruby
require_relative "sts_voice/pipeline/barge_in_handler"
```

**Step 5: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/pipeline/barge_in_handler_spec.rb`
Expected: PASS

**Step 6: Commit**

```bash
git add lib/sts_voice/pipeline/barge_in_handler.rb spec/lib/sts_voice/pipeline/barge_in_handler_spec.rb lib/sts_voice.rb
git commit -m "Implement Pipeline::BargeInHandler"
```

---

### Task 4.2: Implement Pipeline Orchestrator

**Files:**
- Create: `lib/sts_voice/pipeline/orchestrator.rb`
- Test: `spec/lib/sts_voice/pipeline/orchestrator_spec.rb`

**Step 1: Write Orchestrator tests**

```ruby
# spec/lib/sts_voice/pipeline/orchestrator_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Pipeline::Orchestrator do
  let(:session) { StsVoice::Session::State.new(id: "test", language: "en") }
  let(:events) { [] }
  let(:broadcaster) { ->(event, payload) { events << [event, payload] } }

  subject(:orchestrator) { described_class.new(session: session, broadcaster: broadcaster) }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "#process_audio_chunk" do
    before do
      session.state_machine.trigger(:voice_started)
    end

    it "passes audio to STT provider" do
      stt = instance_double(StsVoice::Providers::OpenAI::Whisper)
      handle = double("handle")
      allow(StsVoice.config).to receive(:stt_provider).and_return(-> { stt })
      allow(stt).to receive(:start_stream).and_return(handle)
      allow(stt).to receive(:on_partial)
      expect(stt).to receive(:push_audio).with(handle, "audio_data")

      orchestrator = described_class.new(session: session, broadcaster: broadcaster)
      orchestrator.process_audio_chunk("audio_data")
    end

    it "ignores audio when not listening" do
      session.state_machine.trigger(:end_of_speech)

      # Should not raise
      orchestrator.process_audio_chunk("audio_data")
    end
  end

  describe "#finalize_speech" do
    it "broadcasts user_message with transcript" do
      stt = instance_double(StsVoice::Providers::OpenAI::Whisper)
      llm = instance_double(StsVoice::Providers::OpenAI::Chat)
      tts = instance_double(StsVoice::Providers::OpenAI::TTS)

      allow(stt).to receive(:start_stream).and_return(double)
      allow(stt).to receive(:on_partial)
      allow(stt).to receive(:push_audio)
      allow(stt).to receive(:finalize).and_return("Hello")
      allow(llm).to receive(:stream_completion).and_yield("Hi")
      allow(tts).to receive(:synthesize).and_return([].each)
      allow(tts).to receive(:cancel!)

      allow(StsVoice.config).to receive(:stt_provider).and_return(-> { stt })
      allow(StsVoice.config).to receive(:llm_provider).and_return(-> { llm })
      allow(StsVoice.config).to receive(:tts_provider).and_return(-> { tts })

      orch = described_class.new(session: session, broadcaster: broadcaster)

      session.state_machine.trigger(:voice_started)
      orch.process_audio_chunk("audio")
      orch.finalize_speech

      user_message = events.find { |e, _| e == :user_message }
      expect(user_message).to be_present
      expect(user_message[1][:text]).to eq("Hello")
    end
  end

  describe "#barge_in!" do
    it "interrupts via barge_in_handler" do
      session.state_machine.trigger(:voice_started)
      session.state_machine.trigger(:end_of_speech)
      session.state_machine.trigger(:first_audio)

      orchestrator.barge_in!

      expect(session.state_machine.state).to eq(:listening)
    end
  end

  describe "#cancel_all!" do
    it "sets cancelled flag and cancels TTS" do
      orchestrator.cancel_all!

      expect(orchestrator.instance_variable_get(:@cancelled)).to be true
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/pipeline/orchestrator_spec.rb`
Expected: FAIL

**Step 3: Implement Orchestrator**

```ruby
# lib/sts_voice/pipeline/orchestrator.rb
module StsVoice
  module Pipeline
    class Orchestrator
      attr_reader :session, :state_machine, :broadcaster, :current_response

      def initialize(session:, broadcaster:)
        @session = session
        @state_machine = session.state_machine
        @broadcaster = broadcaster
        @cancelled = false
        @current_response = ""
        @sentences = []

        @stt = StsVoice.config.stt_provider.new
        @llm = StsVoice.config.llm_provider.new
        @tts = StsVoice.config.tts_provider.new

        @barge_in_handler = BargeInHandler.new(
          session: session,
          orchestrator: self,
          broadcaster: broadcaster
        )

        setup_callbacks
      end

      def process_audio_chunk(chunk)
        return unless state_machine.listening?

        @stt_handle ||= @stt.start_stream(language: session.language)
        @stt.push_audio(@stt_handle, chunk)
      end

      def finalize_speech
        return unless @stt_handle

        transcript = @stt.finalize(@stt_handle)
        @stt_handle = nil

        return if transcript.strip.empty?

        broadcaster.call(:user_message, { text: transcript })
        session.add_message(role: :user, content: transcript)

        state_machine.trigger(:end_of_speech)
        generate_response
      end

      def barge_in!
        @barge_in_handler.interrupt!
      end

      def cancel_all!
        @cancelled = true
        @tts.cancel!
      end

      private

      def setup_callbacks
        @stt.on_partial do |text|
          broadcaster.call(:transcript_partial, { text: text })
        end
      end

      def generate_response
        @cancelled = false
        @current_response = ""
        @sentences = []

        collect_full_response

        session.add_message(role: :assistant, content: @current_response)
        broadcaster.call(:assistant_message, { text: @current_response })

        speak_response

        state_machine.trigger(:audio_ended) unless @cancelled
      end

      def collect_full_response
        sentence_buffer = ""

        messages = build_messages_with_context

        @llm.stream_completion(
          messages: messages,
          on_chunk: ->(chunk) {
            return if @cancelled

            @current_response += chunk
            sentence_buffer += chunk

            while sentence_buffer =~ /(?<=[.!?])\s+/
              parts = sentence_buffer.split(/(?<=[.!?])\s+/, 2)
              sentence = parts[0]
              sentence_buffer = parts[1] || ""
              @sentences << sentence.strip unless sentence.strip.empty?
            end
          }
        )

        @sentences << sentence_buffer.strip unless sentence_buffer.strip.empty?
      end

      def build_messages_with_context
        messages = session.messages.dup
        context_msg = @barge_in_handler.build_context_message
        messages << context_msg if context_msg
        messages
      end

      def speak_response
        return if @sentences.empty?

        state_machine.trigger(:first_audio)

        @sentences.each do |sentence|
          break if @cancelled

          @tts.synthesize(
            text: sentence,
            voice: session.voice,
            language: session.language
          ).each do |audio_chunk|
            break if @cancelled
            broadcaster.call(:audio_chunk, audio_chunk)
          end
        end
      end
    end
  end
end
```

**Step 4: Add require to sts_voice.rb**

```ruby
require_relative "sts_voice/pipeline/orchestrator"
```

**Step 5: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/pipeline/orchestrator_spec.rb`
Expected: PASS

**Step 6: Commit**

```bash
git add lib/sts_voice/pipeline/orchestrator.rb spec/lib/sts_voice/pipeline/orchestrator_spec.rb lib/sts_voice.rb
git commit -m "Implement Pipeline::Orchestrator with full response collection"
```

---

## Phase 5: Protocol Handler

### Task 5.1: Implement Protocol Handler

**Files:**
- Create: `lib/sts_voice/protocol/handler.rb`
- Test: `spec/lib/sts_voice/protocol/handler_spec.rb`

**Step 1: Write Handler tests**

```ruby
# spec/lib/sts_voice/protocol/handler_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Protocol::Handler do
  let(:events) { [] }
  let(:broadcaster) { ->(event, payload) { events << [event, payload] } }

  before do
    StsVoice::Session::Manager.clear!
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  subject(:handler) do
    described_class.new(
      session_id: "test-session",
      language: "ru",
      broadcaster: broadcaster
    )
  end

  describe "#initialize" do
    it "creates or finds session" do
      expect(handler.session).to be_a(StsVoice::Session::State)
      expect(handler.session.id).to eq("test-session")
    end

    it "creates pipeline" do
      expect(handler.pipeline).to be_a(StsVoice::Pipeline::Orchestrator)
    end
  end

  describe "#stream_name" do
    it "returns channel stream name" do
      expect(handler.stream_name).to eq("voice:test-session")
    end
  end

  describe "#start" do
    it "broadcasts session_ready" do
      handler.start

      event = events.find { |e, _| e == :session_ready }
      expect(event).to be_present
      expect(event[1][:session_id]).to eq("test-session")
    end
  end

  describe "#handle_audio" do
    it "triggers voice_started on first audio" do
      handler.handle_audio("audio_data")

      expect(handler.session.state_machine.state).to eq(:listening)
    end

    it "decodes base64 audio" do
      expect(handler.pipeline).to receive(:process_audio_chunk).with("decoded")
      handler.session.state_machine.trigger(:voice_started)

      handler.handle_audio(Base64.strict_encode64("decoded"))
    end
  end

  describe "#barge_in" do
    it "calls pipeline barge_in" do
      expect(handler.pipeline).to receive(:barge_in!)
      handler.barge_in
    end
  end

  describe "#set_language" do
    it "updates session language" do
      handler.set_language("en")

      expect(handler.session.language).to eq("en")
    end

    it "broadcasts language_changed" do
      handler.set_language("en")

      event = events.find { |e, _| e == :language_changed }
      expect(event[1][:language]).to eq("en")
    end
  end

  describe "#stop" do
    it "cancels pipeline" do
      expect(handler.pipeline).to receive(:cancel_all!)
      handler.stop
    end

    it "removes session" do
      handler.stop
      expect(StsVoice::Session::Manager.find("test-session")).to be_nil
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/sts_voice/protocol/handler_spec.rb`
Expected: FAIL

**Step 3: Implement Handler**

```ruby
# lib/sts_voice/protocol/handler.rb
module StsVoice
  module Protocol
    class Handler
      attr_reader :session, :pipeline

      def initialize(session_id:, language:, broadcaster:)
        @broadcaster = broadcaster
        @session = Session::Manager.find_or_create(
          session_id,
          language: language
        )
        @pipeline = Pipeline::Orchestrator.new(
          session: @session,
          broadcaster: broadcaster
        )
      end

      def stream_name
        "voice:#{@session.id}"
      end

      def start
        @broadcaster.call(:session_ready, {
          session_id: @session.id,
          state: @session.current_state,
          language: @session.language
        })
      end

      def stop
        @pipeline.cancel_all!
        Session::Manager.remove(@session.id)
      end

      def handle_audio(base64_or_binary)
        audio = decode_audio(base64_or_binary)

        if @session.state_machine.idle?
          @session.state_machine.trigger(:voice_started)
        end

        @pipeline.process_audio_chunk(audio)
      end

      def finalize_speech
        @pipeline.finalize_speech
      end

      def barge_in
        @pipeline.barge_in!
      end

      def set_language(language)
        @session.language = language
        @broadcaster.call(:language_changed, { language: language })
      end

      private

      def decode_audio(data)
        if data.is_a?(String) && data.match?(/\A[A-Za-z0-9+\/\n]+=*\z/)
          Base64.decode64(data)
        else
          data
        end
      end
    end
  end
end
```

**Step 4: Add require to sts_voice.rb**

```ruby
require_relative "sts_voice/protocol/handler"
```

**Step 5: Run tests**

Run: `bundle exec rspec spec/lib/sts_voice/protocol/handler_spec.rb`
Expected: PASS

**Step 6: Commit**

```bash
git add lib/sts_voice/protocol/handler.rb spec/lib/sts_voice/protocol/handler_spec.rb lib/sts_voice.rb
git commit -m "Implement Protocol::Handler"
```

---

## Phase 6: ActionCable Channel

### Task 6.1: Create VoiceChannel

**Files:**
- Create: `app/channels/voice_channel.rb`
- Test: `spec/channels/voice_channel_spec.rb`

**Step 1: Write channel tests**

```ruby
# spec/channels/voice_channel_spec.rb
require "rails_helper"

RSpec.describe VoiceChannel, type: :channel do
  before do
    StsVoice::Session::Manager.clear!
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "#subscribed" do
    it "streams from voice channel" do
      subscribe(session_id: "test-123", language: "ru")

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("voice:test-123")
    end

    it "uses default session_id if not provided" do
      subscribe(language: "ru")

      expect(subscription).to be_confirmed
    end
  end

  describe "#audio_chunk" do
    before { subscribe(session_id: "test", language: "ru") }

    it "passes audio to handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:handle_audio).with("audio_data")

      perform :audio_chunk, audio: "audio_data"
    end
  end

  describe "#end_of_speech" do
    before { subscribe(session_id: "test", language: "ru") }

    it "calls finalize_speech on handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:finalize_speech)

      perform :end_of_speech
    end
  end

  describe "#stop_generation" do
    before { subscribe(session_id: "test", language: "ru") }

    it "calls barge_in on handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:barge_in)

      perform :stop_generation
    end
  end

  describe "#unsubscribed" do
    before { subscribe(session_id: "test", language: "ru") }

    it "stops handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:stop)

      subscription.unsubscribe_from_channel
    end
  end
end
```

**Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/channels/voice_channel_spec.rb`
Expected: FAIL

**Step 3: Implement VoiceChannel**

```ruby
# app/channels/voice_channel.rb
class VoiceChannel < ApplicationCable::Channel
  def subscribed
    @handler = StsVoice::Protocol::Handler.new(
      session_id: params[:session_id] || SecureRandom.uuid,
      language: params[:language] || "ru",
      broadcaster: method(:broadcast_event)
    )

    stream_from @handler.stream_name

    @handler.start
  end

  def unsubscribed
    @handler&.stop
  end

  def audio_chunk(data)
    @handler.handle_audio(data["audio"])
  end

  def end_of_speech
    @handler.finalize_speech
  end

  def stop_generation
    @handler.barge_in
  end

  def set_language(data)
    @handler.set_language(data["language"])
  end

  private

  def broadcast_event(event, payload = {})
    if payload.is_a?(String) && payload.encoding == Encoding::BINARY
      transmit({ event: "audio_chunk", binary: true })
      transmit(payload)
    else
      transmit({ event: event.to_s, **payload })
    end
  end
end
```

**Step 4: Run tests**

Run: `bundle exec rspec spec/channels/voice_channel_spec.rb`
Expected: PASS

**Step 5: Commit**

```bash
git add app/channels/voice_channel.rb spec/channels/voice_channel_spec.rb
git commit -m "Implement VoiceChannel ActionCable adapter"
```

---

## Phase 7: Frontend

### Task 7.1: Install Frontend Dependencies

**Files:**
- Modify: `package.json`

**Step 1: Add dependencies**

Run:
```bash
npm install @rails/actioncable zustand
npm install -D @types/rails__actioncable
```

**Step 2: Commit**

```bash
git add package.json package-lock.json
git commit -m "Add ActionCable and Zustand dependencies"
```

---

### Task 7.2: Create useVoiceChannel Hook

**Files:**
- Create: `app/frontend/hooks/useVoiceChannel.js`

**Step 1: Create hook**

```javascript
// app/frontend/hooks/useVoiceChannel.js
import { useEffect, useRef, useState, useCallback } from 'react'
import { createConsumer } from '@rails/actioncable'

export function useVoiceChannel({ language, onEvent }) {
  const [state, setState] = useState('idle')
  const [audioQueue, setAudioQueue] = useState([])
  const channelRef = useRef(null)
  const consumerRef = useRef(null)

  useEffect(() => {
    consumerRef.current = createConsumer()

    channelRef.current = consumerRef.current.subscriptions.create(
      { channel: 'VoiceChannel', language },
      {
        received(data) {
          if (data instanceof ArrayBuffer || data instanceof Blob) {
            setAudioQueue(prev => [...prev, data])
            return
          }

          const { event, ...payload } = data

          if (event === 'session_ready') {
            setState(payload.state)
          }

          if (event === 'state') {
            setState(payload.state)
          }

          onEvent?.(event, payload)
        },

        connected() {
          console.log('Voice channel connected')
        },

        disconnected() {
          console.log('Voice channel disconnected')
          setState('idle')
        }
      }
    )

    return () => {
      channelRef.current?.unsubscribe()
      consumerRef.current?.disconnect()
    }
  }, [language, onEvent])

  const sendAudio = useCallback((audioChunk) => {
    if (!channelRef.current) return

    const base64 = arrayBufferToBase64(audioChunk)
    channelRef.current.perform('audio_chunk', { audio: base64 })
  }, [])

  const endSpeech = useCallback(() => {
    channelRef.current?.perform('end_of_speech')
  }, [])

  const stopGeneration = useCallback(() => {
    channelRef.current?.perform('stop_generation')
    setAudioQueue([])
  }, [])

  const setLanguage = useCallback((lang) => {
    channelRef.current?.perform('set_language', { language: lang })
  }, [])

  const consumeAudio = useCallback(() => {
    if (audioQueue.length === 0) return null

    const [next, ...rest] = audioQueue
    setAudioQueue(rest)
    return next
  }, [audioQueue])

  return {
    state,
    audioQueue,
    sendAudio,
    endSpeech,
    stopGeneration,
    setLanguage,
    consumeAudio
  }
}

function arrayBufferToBase64(buffer) {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i])
  }
  return btoa(binary)
}
```

**Step 2: Commit**

```bash
git add app/frontend/hooks/useVoiceChannel.js
git commit -m "Add useVoiceChannel hook"
```

---

### Task 7.3: Create useVAD Hook

**Files:**
- Create: `app/frontend/hooks/useVAD.js`

**Step 1: Create hook**

```javascript
// app/frontend/hooks/useVAD.js
import { useEffect, useRef, useState, useCallback } from 'react'

const VAD_CONFIG = {
  sampleRate: 16000,
  chunkDuration: 300, // ms
  silenceThreshold: 0.01,
  silenceDuration: 1000, // ms before end_of_speech
  minSpeechDuration: 250 // ms
}

export function useVAD({ onSpeechStart, onAudioChunk, onSpeechEnd }) {
  const [isRecording, setIsRecording] = useState(false)
  const [isSpeaking, setIsSpeaking] = useState(false)

  const mediaStreamRef = useRef(null)
  const audioContextRef = useRef(null)
  const processorRef = useRef(null)

  const speechStartTimeRef = useRef(null)
  const silenceStartTimeRef = useRef(null)

  const startRecording = useCallback(async () => {
    if (isRecording) return

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: VAD_CONFIG.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      mediaStreamRef.current = stream
      audioContextRef.current = new AudioContext({ sampleRate: VAD_CONFIG.sampleRate })

      const source = audioContextRef.current.createMediaStreamSource(stream)
      processorRef.current = audioContextRef.current.createScriptProcessor(4096, 1, 1)

      let audioBuffer = []

      processorRef.current.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = getAmplitude(inputData)

        audioBuffer.push(...inputData)

        // Send chunks periodically
        const samplesPerChunk = VAD_CONFIG.sampleRate * VAD_CONFIG.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          onAudioChunk?.(floatTo16BitPCM(chunk))
        }

        // Simple VAD based on amplitude
        if (amplitude > VAD_CONFIG.silenceThreshold) {
          if (!speechStartTimeRef.current) {
            speechStartTimeRef.current = Date.now()
          }

          if (!isSpeaking && Date.now() - speechStartTimeRef.current > VAD_CONFIG.minSpeechDuration) {
            setIsSpeaking(true)
            onSpeechStart?.()
          }

          silenceStartTimeRef.current = null
        } else {
          if (isSpeaking) {
            if (!silenceStartTimeRef.current) {
              silenceStartTimeRef.current = Date.now()
            }

            if (Date.now() - silenceStartTimeRef.current > VAD_CONFIG.silenceDuration) {
              setIsSpeaking(false)
              speechStartTimeRef.current = null
              silenceStartTimeRef.current = null
              onSpeechEnd?.()
            }
          }
        }
      }

      source.connect(processorRef.current)
      processorRef.current.connect(audioContextRef.current.destination)

      setIsRecording(true)
    } catch (err) {
      console.error('Failed to start recording:', err)
    }
  }, [isRecording, isSpeaking, onSpeechStart, onAudioChunk, onSpeechEnd])

  const stopRecording = useCallback(() => {
    processorRef.current?.disconnect()
    mediaStreamRef.current?.getTracks().forEach(t => t.stop())
    audioContextRef.current?.close()

    setIsRecording(false)
    setIsSpeaking(false)
    speechStartTimeRef.current = null
    silenceStartTimeRef.current = null
  }, [])

  useEffect(() => {
    return () => stopRecording()
  }, [stopRecording])

  return { isRecording, isSpeaking, startRecording, stopRecording }
}

function getAmplitude(data) {
  let sum = 0
  for (let i = 0; i < data.length; i++) {
    sum += Math.abs(data[i])
  }
  return sum / data.length
}

function floatTo16BitPCM(float32Array) {
  const buffer = new ArrayBuffer(float32Array.length * 2)
  const view = new DataView(buffer)
  for (let i = 0; i < float32Array.length; i++) {
    const s = Math.max(-1, Math.min(1, float32Array[i]))
    view.setInt16(i * 2, s < 0 ? s * 0x8000 : s * 0x7FFF, true)
  }
  return buffer
}
```

**Step 2: Commit**

```bash
git add app/frontend/hooks/useVAD.js
git commit -m "Add useVAD hook for voice activity detection"
```

---

### Task 7.4: Create useAudioPlayer Hook

**Files:**
- Create: `app/frontend/hooks/useAudioPlayer.js`

**Step 1: Create hook**

```javascript
// app/frontend/hooks/useAudioPlayer.js
import { useEffect, useRef, useCallback, useState } from 'react'

export function useAudioPlayer({ onPlaybackStart, onPlaybackEnd }) {
  const [isPlaying, setIsPlaying] = useState(false)
  const audioContextRef = useRef(null)
  const queueRef = useRef([])
  const currentSourceRef = useRef(null)
  const isPlayingRef = useRef(false)

  const initContext = useCallback(() => {
    if (!audioContextRef.current) {
      audioContextRef.current = new AudioContext()
    }
    return audioContextRef.current
  }, [])

  const playNext = useCallback(async () => {
    if (queueRef.current.length === 0) {
      isPlayingRef.current = false
      setIsPlaying(false)
      onPlaybackEnd?.()
      return
    }

    const audioData = queueRef.current.shift()
    const ctx = initContext()

    try {
      const audioBuffer = await ctx.decodeAudioData(audioData.slice(0))
      const source = ctx.createBufferSource()
      source.buffer = audioBuffer
      source.connect(ctx.destination)

      currentSourceRef.current = source

      source.onended = () => {
        currentSourceRef.current = null
        playNext()
      }

      source.start()
    } catch (err) {
      console.error('Audio decode error:', err)
      playNext()
    }
  }, [initContext, onPlaybackEnd])

  const enqueue = useCallback((audioChunk) => {
    queueRef.current.push(audioChunk)

    if (!isPlayingRef.current) {
      isPlayingRef.current = true
      setIsPlaying(true)
      onPlaybackStart?.()
      playNext()
    }
  }, [playNext, onPlaybackStart])

  const stop = useCallback(() => {
    currentSourceRef.current?.stop()
    currentSourceRef.current = null
    queueRef.current = []
    isPlayingRef.current = false
    setIsPlaying(false)
  }, [])

  const clear = useCallback(() => {
    queueRef.current = []
  }, [])

  useEffect(() => {
    return () => {
      stop()
      audioContextRef.current?.close()
    }
  }, [stop])

  return { isPlaying, enqueue, stop, clear }
}
```

**Step 2: Commit**

```bash
git add app/frontend/hooks/useAudioPlayer.js
git commit -m "Add useAudioPlayer hook"
```

---

### Task 7.5: Create VoiceChat Components

**Files:**
- Create: `app/frontend/components/VoiceChat/index.jsx`
- Create: `app/frontend/components/VoiceChat/TranscriptLog.jsx`
- Create: `app/frontend/components/VoiceChat/StatusIndicator.jsx`
- Create: `app/frontend/components/VoiceChat/AudioRecorder.jsx`
- Create: `app/frontend/components/VoiceChat/AudioPlayer.jsx`

**Step 1: Create StatusIndicator**

```jsx
// app/frontend/components/VoiceChat/StatusIndicator.jsx
const STATE_CONFIG = {
  idle: { label: 'Ready', color: 'bg-gray-400' },
  listening: { label: 'Listening...', color: 'bg-green-500 animate-pulse' },
  processing: { label: 'Thinking...', color: 'bg-yellow-500 animate-pulse' },
  speaking: { label: 'Speaking...', color: 'bg-blue-500 animate-pulse' }
}

export default function StatusIndicator({ state, isRecording }) {
  const config = STATE_CONFIG[state] || STATE_CONFIG.idle

  return (
    <div className="flex items-center gap-2 mb-4 p-2">
      <div className={`w-3 h-3 rounded-full ${config.color}`} />
      <span className="text-sm text-gray-600">{config.label}</span>
      {isRecording && (
        <div className="ml-auto flex items-center gap-1">
          <div className="w-2 h-2 rounded-full bg-red-500 animate-pulse" />
          <span className="text-xs text-red-600">REC</span>
        </div>
      )}
    </div>
  )
}
```

**Step 2: Create TranscriptLog**

```jsx
// app/frontend/components/VoiceChat/TranscriptLog.jsx
export default function TranscriptLog({
  messages,
  partialText,
  isThinking,
  className
}) {
  return (
    <div className={className}>
      {messages.map((msg, i) => (
        <div
          key={i}
          className={`mb-3 p-3 rounded-lg ${
            msg.role === 'user'
              ? 'bg-blue-100 ml-8'
              : 'bg-gray-100 mr-8'
          }`}
        >
          <span className="text-xs text-gray-500 block mb-1">
            {msg.role === 'user' ? 'You' : 'Assistant'}
          </span>
          {msg.text}
        </div>
      ))}

      {partialText && (
        <div className="mb-3 p-3 rounded-lg bg-blue-50 ml-8 opacity-70">
          <span className="text-xs text-gray-500 block mb-1">You</span>
          {partialText}
          <span className="animate-pulse">|</span>
        </div>
      )}

      {isThinking && (
        <div className="mb-3 p-3 rounded-lg bg-gray-50 mr-8">
          <span className="text-xs text-gray-500 block mb-1">Assistant</span>
          <span className="flex gap-1">
            <span className="animate-bounce">.</span>
            <span className="animate-bounce" style={{ animationDelay: '0.1s' }}>.</span>
            <span className="animate-bounce" style={{ animationDelay: '0.2s' }}>.</span>
          </span>
        </div>
      )}
    </div>
  )
}
```

**Step 3: Create AudioRecorder**

```jsx
// app/frontend/components/VoiceChat/AudioRecorder.jsx
export default function AudioRecorder({
  state,
  isRecording,
  onStart,
  onStop,
  onBargeIn
}) {
  const isSpeaking = state === 'speaking'

  const handleClick = () => {
    if (isSpeaking) {
      onBargeIn()
    } else if (isRecording) {
      onStop()
    } else {
      onStart()
    }
  }

  return (
    <div className="flex justify-center py-4">
      <button
        onClick={handleClick}
        className={`w-16 h-16 rounded-full flex items-center justify-center transition-all ${
          isRecording
            ? 'bg-red-500 hover:bg-red-600'
            : isSpeaking
              ? 'bg-orange-500 hover:bg-orange-600'
              : 'bg-blue-500 hover:bg-blue-600'
        }`}
      >
        {isRecording ? (
          <StopIcon />
        ) : isSpeaking ? (
          <InterruptIcon />
        ) : (
          <MicIcon />
        )}
      </button>
    </div>
  )
}

function MicIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z" />
    </svg>
  )
}

function StopIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 24 24">
      <rect x="6" y="6" width="12" height="12" rx="1" />
    </svg>
  )
}

function InterruptIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M9 10a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1h-4a1 1 0 01-1-1v-4z" />
    </svg>
  )
}
```

**Step 4: Create AudioPlayer**

```jsx
// app/frontend/components/VoiceChat/AudioPlayer.jsx
import { useEffect } from 'react'
import { useAudioPlayer } from '../../hooks/useAudioPlayer'

export default function AudioPlayer({
  audioQueue,
  state,
  onPlaybackStart,
  onPlaybackEnd
}) {
  const { isPlaying, enqueue, stop } = useAudioPlayer({
    onPlaybackStart,
    onPlaybackEnd
  })

  useEffect(() => {
    audioQueue.forEach(chunk => enqueue(chunk))
  }, [audioQueue, enqueue])

  useEffect(() => {
    if (state === 'listening' && isPlaying) {
      stop()
    }
  }, [state, isPlaying, stop])

  if (!isPlaying) return null

  return (
    <div className="flex items-center justify-center gap-1 py-2">
      {[...Array(5)].map((_, i) => (
        <div
          key={i}
          className="w-1 bg-blue-500 rounded animate-pulse"
          style={{
            height: `${12 + Math.random() * 12}px`,
            animationDelay: `${i * 0.1}s`
          }}
        />
      ))}
    </div>
  )
}
```

**Step 5: Create main VoiceChat component**

```jsx
// app/frontend/components/VoiceChat/index.jsx
import { useState, useCallback } from 'react'
import { useVoiceChannel } from '../../hooks/useVoiceChannel'
import { useVAD } from '../../hooks/useVAD'
import AudioPlayer from './AudioPlayer'
import AudioRecorder from './AudioRecorder'
import StatusIndicator from './StatusIndicator'
import TranscriptLog from './TranscriptLog'

export default function VoiceChat({ language = 'ru' }) {
  const [messages, setMessages] = useState([])
  const [partialText, setPartialText] = useState('')
  const [isThinking, setIsThinking] = useState(false)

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

  const { state, sendAudio, endSpeech, stopGeneration, audioQueue } = useVoiceChannel({
    language,
    onEvent: handleEvent
  })

  const { isRecording, startRecording, stopRecording } = useVAD({
    onSpeechStart: () => {},
    onAudioChunk: sendAudio,
    onSpeechEnd: endSpeech
  })

  const handleBargeIn = useCallback(() => {
    stopGeneration()
    startRecording()
  }, [stopGeneration, startRecording])

  return (
    <div className="flex flex-col h-screen max-w-2xl mx-auto p-4">
      <StatusIndicator state={state} isRecording={isRecording} />

      <TranscriptLog
        messages={messages}
        partialText={partialText}
        isThinking={isThinking}
        className="flex-1 overflow-y-auto"
      />

      <AudioPlayer
        audioQueue={audioQueue}
        state={state}
        onPlaybackStart={() => {}}
        onPlaybackEnd={() => {}}
      />

      <AudioRecorder
        state={state}
        isRecording={isRecording}
        onStart={startRecording}
        onStop={stopRecording}
        onBargeIn={handleBargeIn}
      />
    </div>
  )
}
```

**Step 6: Commit**

```bash
git add app/frontend/components/VoiceChat/
git commit -m "Add VoiceChat React components"
```

---

### Task 7.6: Create Voice Page

**Files:**
- Create: `app/frontend/pages/Voice.jsx`
- Modify: `app/controllers/pages_controller.rb`
- Modify: `config/routes.rb`

**Step 1: Create Voice page**

```jsx
// app/frontend/pages/Voice.jsx
import VoiceChat from '../components/VoiceChat'

export default function Voice() {
  return (
    <div className="min-h-screen bg-gray-50">
      <VoiceChat language="ru" />
    </div>
  )
}
```

**Step 2: Add controller action**

```ruby
# app/controllers/pages_controller.rb
class PagesController < ApplicationController
  def home
    render inertia: 'Home', props: {
      message: 'Rails 8 + Vite + Inertia + React + Tailwind'
    }
  end

  def voice
    render inertia: 'Voice'
  end
end
```

**Step 3: Add route**

```ruby
# config/routes.rb
Rails.application.routes.draw do
  root "pages#home"
  get "voice", to: "pages#voice"

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
end
```

**Step 4: Register page in Inertia**

Update `app/frontend/entrypoints/application.jsx`:

```jsx
import { createInertiaApp } from '@inertiajs/react'
import { createRoot } from 'react-dom/client'

const pages = import.meta.glob('../pages/**/*.jsx', { eager: true })

createInertiaApp({
  resolve: (name) => {
    const page = pages[`../pages/${name}.jsx`]
    if (!page) {
      throw new Error(`Page not found: ${name}`)
    }
    return page
  },
  setup({ el, App, props }) {
    createRoot(el).render(<App {...props} />)
  },
})
```

**Step 5: Commit**

```bash
git add app/frontend/pages/Voice.jsx app/controllers/pages_controller.rb config/routes.rb app/frontend/entrypoints/application.jsx
git commit -m "Add Voice page with routing"
```

---

## Phase 8: Integration Testing

### Task 8.1: Create Integration Test

**Files:**
- Create: `spec/integration/voice_flow_spec.rb`

**Step 1: Write integration test**

```ruby
# spec/integration/voice_flow_spec.rb
require "rails_helper"

RSpec.describe "Voice conversation flow", type: :request do
  before do
    StsVoice::Session::Manager.clear!
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "full conversation cycle" do
    it "processes voice input and returns response" do
      # Stub OpenAI APIs
      stub_request(:post, "https://api.openai.com/v1/audio/transcriptions")
        .to_return(status: 200, body: { text: "Hello" }.to_json)

      stub_request(:post, "https://api.openai.com/v1/chat/completions")
        .to_return(status: 200, body: "data: {\"choices\":[{\"delta\":{\"content\":\"Hi there!\"}}]}\n\ndata: [DONE]\n")

      stub_request(:post, "https://api.openai.com/v1/audio/speech")
        .to_return(status: 200, body: "audio_data")

      # Create session
      session = StsVoice::Session::Manager.create(id: "test", language: "en")
      events = []
      broadcaster = ->(event, payload) { events << [event, payload] }

      # Create handler
      handler = StsVoice::Protocol::Handler.new(
        session_id: "test",
        language: "en",
        broadcaster: broadcaster
      )

      # Simulate voice input
      handler.session.state_machine.trigger(:voice_started)
      handler.handle_audio("audio_chunk")
      handler.finalize_speech

      # Verify events
      expect(events).to include([:user_message, { text: "Hello" }])
      expect(events).to include([:assistant_message, { text: "Hi there!" }])
      expect(events.any? { |e, _| e == :audio_chunk }).to be true
    end
  end
end
```

**Step 2: Run integration test**

Run: `bundle exec rspec spec/integration/voice_flow_spec.rb`
Expected: PASS

**Step 3: Commit**

```bash
git add spec/integration/voice_flow_spec.rb
git commit -m "Add voice flow integration test"
```

---

## Phase 9: Final Verification

### Task 9.1: Run All Tests

**Step 1: Run full test suite**

Run: `bundle exec rspec`
Expected: All tests PASS

**Step 2: Start development server**

Run: `bin/dev`
Expected: Server starts without errors

**Step 3: Test in browser**

1. Open http://localhost:3000/voice
2. Click microphone button
3. Speak "Hello"
4. Wait for response
5. Verify audio playback
6. Test barge-in by speaking during playback

**Step 4: Final commit**

```bash
git add -A
git commit -m "Complete Voice AI Assistant MVP implementation"
```

---

## Summary

| Phase | Tasks | Files Created |
|-------|-------|---------------|
| 1. Setup | 3 | Gemfile, directories, configuration |
| 2. Session | 3 | StateMachine, State, Manager |
| 3. Providers | 3 | Whisper, Chat, TTS |
| 4. Pipeline | 2 | BargeInHandler, Orchestrator |
| 5. Protocol | 1 | Handler |
| 6. ActionCable | 1 | VoiceChannel |
| 7. Frontend | 6 | Hooks + Components |
| 8. Integration | 1 | Integration test |
| 9. Verification | 1 | Final testing |

**Total: 21 tasks**
