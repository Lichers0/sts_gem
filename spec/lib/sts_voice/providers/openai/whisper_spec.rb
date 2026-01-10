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

    it "sends authorization header" do
      stub_request(:post, "https://api.openai.com/v1/audio/transcriptions")
        .with(headers: { "Authorization" => "Bearer test-key" })
        .to_return(
          status: 200,
          body: { text: "Привет" }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      provider.finalize(handle)

      expect(WebMock).to have_requested(:post, "https://api.openai.com/v1/audio/transcriptions")
        .with(headers: { "Authorization" => "Bearer test-key" })
    end
  end
end
