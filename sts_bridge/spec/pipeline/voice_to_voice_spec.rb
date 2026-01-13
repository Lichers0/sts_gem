# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Pipeline::VoiceToVoice do
  let(:audio_callback) { double("audio") }
  let(:pipeline) do
    described_class.new(
      callbacks: {
        on_transcript: ->(_) {},
        on_response: ->(_) {},
        on_audio: ->(chunk) { audio_callback.call(chunk) }
      }
    )
  end

  describe "#finalize" do
    it "calls on_audio callback with synthesized audio" do
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:start_stream).and_return(:handle)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:push_audio)
      allow_any_instance_of(StsBridge::Providers::OpenAI::STT)
        .to receive(:finalize).and_return("Hello")

      allow_any_instance_of(StsBridge::Providers::OpenAI::LLM)
        .to receive(:stream_completion) { |_, args| args[:on_chunk].call("Hi there!") }

      allow_any_instance_of(StsBridge::Providers::OpenAI::TTS)
        .to receive(:synthesize).and_return(["audio_chunk_1", "audio_chunk_2"].each)

      expect(audio_callback).to receive(:call).with("audio_chunk_1")
      expect(audio_callback).to receive(:call).with("audio_chunk_2")

      pipeline.push_audio("audio_data")
      pipeline.finalize
    end
  end
end
