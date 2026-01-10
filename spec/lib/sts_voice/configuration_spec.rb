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
  end

  describe "#stt_provider" do
    it "returns Whisper provider class" do
      expect(config.stt_provider).to eq(StsVoice::Providers::OpenAI::Whisper)
    end
  end

  describe "#llm_provider" do
    it "returns Chat provider class" do
      expect(config.llm_provider).to eq(StsVoice::Providers::OpenAI::Chat)
    end
  end

  describe "#tts_provider" do
    it "returns TTS provider class" do
      expect(config.tts_provider).to eq(StsVoice::Providers::OpenAI::TTS)
    end
  end
end
