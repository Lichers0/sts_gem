# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::TranscribeOnly do
  let(:transcript_callback) { double("callback") }
  let(:pipeline) do
    described_class.new(
      callbacks: { on_transcript: ->(text) { transcript_callback.call(text) } }
    )
  end

  describe "#finalize" do
    it "calls on_transcript callback with transcribed text" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("Hello world")

      expect(transcript_callback).to receive(:call).with("Hello world")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
