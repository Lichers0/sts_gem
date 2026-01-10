# spec/channels/voice_channel_spec.rb
require "rails_helper"

RSpec.describe VoiceChannel, type: :channel do
  before do
    StsVoice::Session::Manager.clear!
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
  end

  describe "#subscribed" do
    it "streams from voice channel" do
      subscribe(session_id: "test-123", language: "ru")

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("voice:test-123")
    end

    it "uses default session_id if not provided" do
      subscribe(language: "ru")

      expect(subscription).to be_confirmed
    end
  end

  describe "#audio_chunk" do
    before { subscribe(session_id: "test", language: "ru") }

    it "passes audio to handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:handle_audio).with("audio_data")

      perform :audio_chunk, audio: "audio_data"
    end
  end

  describe "#end_of_speech" do
    before { subscribe(session_id: "test", language: "ru") }

    it "calls finalize_speech on handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:finalize_speech)

      perform :end_of_speech
    end
  end

  describe "#stop_generation" do
    before { subscribe(session_id: "test", language: "ru") }

    it "calls barge_in on handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:barge_in)

      perform :stop_generation
    end
  end

  describe "#unsubscribed" do
    before { subscribe(session_id: "test", language: "ru") }

    it "stops handler" do
      expect_any_instance_of(StsVoice::Protocol::Handler)
        .to receive(:stop)

      subscription.unsubscribe_from_channel
    end
  end
end
