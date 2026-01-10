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
      # Create session, then travel forward in time
      state
      travel_to(2.hours.from_now) do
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
