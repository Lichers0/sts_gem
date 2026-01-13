# frozen_string_literal: true

require "spec_helper"

RSpec.describe StsBridge::Channel do
  describe ".new" do
    it "creates appropriate pipeline for mode" do
      channel = described_class.new(mode: :transcribe_only)
      expect(channel.pipeline).to be_a(StsBridge::Pipeline::TranscribeOnly)
    end

    it "defaults to voice_to_voice mode" do
      channel = described_class.new
      expect(channel.pipeline).to be_a(StsBridge::Pipeline::VoiceToVoice)
    end

    it "raises error for unknown mode" do
      expect { described_class.new(mode: :unknown) }
        .to raise_error(StsBridge::PipelineError, /Unknown pipeline mode/)
    end
  end
end
