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

      # Wait for async generation to complete
      handler.pipeline.instance_variable_get(:@generation_thread)&.join(5)

      # Verify events
      expect(events).to include([:user_message, { text: "Hello" }])
      expect(events).to include([:assistant_message, { text: "Hi there!" }])
      expect(events.any? { |e, _| e == :audio_chunk }).to be true
    end
  end
end
