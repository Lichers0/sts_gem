# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::VoiceToText do
  let(:transcript_callback) { double("transcript") }
  let(:response_callback) { double("response") }
  let(:pipeline) do
    described_class.new(
      callbacks: {
        on_transcript: ->(text) { transcript_callback.call(text) },
        on_response: ->(text) { response_callback.call(text) }
      }
    )
  end

  describe "#finalize" do
    it "calls on_transcript and on_response callbacks" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("What is Ruby?")

      allow_any_instance_of(StsBridge::Providers::OpenAI::LLM)
        .to receive(:stream_completion) do |_, args|
          args[:on_chunk].call("Ruby is ")
          args[:on_chunk].call("a language.")
        end

      expect(transcript_callback).to receive(:call).with("What is Ruby?")
      expect(response_callback).to receive(:call).with("Ruby is a language.")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
