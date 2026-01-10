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
