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
