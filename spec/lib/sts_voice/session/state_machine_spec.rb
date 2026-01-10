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
