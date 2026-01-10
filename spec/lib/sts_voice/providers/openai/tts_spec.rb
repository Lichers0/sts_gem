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

    it "sends authorization header" do
      stub_request(:post, "https://api.openai.com/v1/audio/speech")
        .with(headers: { "Authorization" => "Bearer test-key" })
        .to_return(status: 200, body: "audio")

      provider.synthesize(text: "Привет", voice: nil, language: "ru").to_a

      expect(WebMock).to have_requested(:post, "https://api.openai.com/v1/audio/speech")
        .with(headers: { "Authorization" => "Bearer test-key" })
    end
  end

  describe "#cancel!" do
    it "sets cancelled flag" do
      provider.cancel!

      expect(provider.instance_variable_get(:@cancelled)).to be true
    end
  end
end
