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
