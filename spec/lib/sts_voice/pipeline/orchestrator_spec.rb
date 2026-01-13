# spec/lib/sts_voice/pipeline/orchestrator_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Pipeline::Orchestrator do
  def wait_for_generation(orchestrator, timeout: 5)
    thread = orchestrator.instance_variable_get(:@generation_thread)
    thread&.join(timeout)
  end

  let(:session) { StsVoice::Session::State.new(id: "test", language: "en") }
  let(:events) { [] }
  let(:broadcaster) { ->(event, payload) { events << [event, payload] } }

  let(:stt) { instance_double(StsVoice::Providers::OpenAI::Whisper) }
  let(:llm) { instance_double(StsVoice::Providers::OpenAI::Chat) }
  let(:tts) { instance_double(StsVoice::Providers::OpenAI::TTS) }
  let(:stt_handle) { double("stt_handle") }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
    allow(StsVoice.config).to receive(:stt_provider).and_return(StsVoice::Providers::OpenAI::Whisper)
    allow(StsVoice.config).to receive(:llm_provider).and_return(StsVoice::Providers::OpenAI::Chat)
    allow(StsVoice.config).to receive(:tts_provider).and_return(StsVoice::Providers::OpenAI::TTS)

    allow(StsVoice::Providers::OpenAI::Whisper).to receive(:new).and_return(stt)
    allow(StsVoice::Providers::OpenAI::Chat).to receive(:new).and_return(llm)
    allow(StsVoice::Providers::OpenAI::TTS).to receive(:new).and_return(tts)

    allow(stt).to receive(:start_stream).and_return(stt_handle)
    allow(stt).to receive(:on_partial)
    allow(stt).to receive(:push_audio)
    allow(stt).to receive(:finalize).and_return("Hello")

    allow(llm).to receive(:stream_completion) do |args|
      args[:on_chunk].call("Hi there!")
    end

    allow(tts).to receive(:synthesize).and_return(["audio_data"].each)
    allow(tts).to receive(:cancel!)

    allow(llm).to receive(:cancel!)
  end

  subject(:orchestrator) { described_class.new(session: session, broadcaster: broadcaster) }

  describe "#process_audio_chunk" do
    before do
      session.state_machine.trigger(:voice_started)
    end

    it "passes audio to STT provider" do
      expect(stt).to receive(:push_audio).with(stt_handle, "audio_data")

      orchestrator.process_audio_chunk("audio_data")
    end

    it "triggers interrupt when audio during processing" do
      session.state_machine.trigger(:end_of_speech)
      expect(session.state_machine.state).to eq(:processing)

      # Audio during processing should trigger interrupt and start new STT stream
      expect(stt).to receive(:start_stream).and_return(stt_handle)
      expect(stt).to receive(:push_audio).with(stt_handle, "new_audio")

      orchestrator.process_audio_chunk("new_audio")

      # State should transition to listening via barge_in
      expect(session.state_machine.state).to eq(:listening)
    end
  end

  describe "#finalize_speech" do
    before do
      session.state_machine.trigger(:voice_started)
      orchestrator.process_audio_chunk("audio")
    end

    it "broadcasts user_message with transcript" do
      orchestrator.finalize_speech
      wait_for_generation(orchestrator)

      user_message = events.find { |e, _| e == :user_message }
      expect(user_message).to be_present
      expect(user_message[1][:text]).to eq("Hello")
    end

    it "broadcasts assistant_message" do
      orchestrator.finalize_speech
      wait_for_generation(orchestrator)

      assistant_message = events.find { |e, _| e == :assistant_message }
      expect(assistant_message).to be_present
      expect(assistant_message[1][:text]).to eq("Hi there!")
    end

    it "adds messages to session" do
      orchestrator.finalize_speech
      wait_for_generation(orchestrator)

      expect(session.messages.size).to eq(2)
      expect(session.messages[0][:role]).to eq(:user)
      expect(session.messages[1][:role]).to eq(:assistant)
    end
  end

  describe "#barge_in!" do
    it "interrupts via barge_in_handler" do
      session.state_machine.trigger(:voice_started)
      session.state_machine.trigger(:end_of_speech)
      session.state_machine.trigger(:first_audio)

      orchestrator.barge_in!

      expect(session.state_machine.state).to eq(:listening)
    end
  end

  describe "#cancel_all!" do
    it "sets cancelled flag and cancels TTS" do
      expect(tts).to receive(:cancel!)

      orchestrator.cancel_all!

      expect(orchestrator.instance_variable_get(:@cancelled)).to be true
    end
  end

  describe "#current_response" do
    it "returns current accumulated response" do
      expect(orchestrator.current_response).to eq("")
    end
  end
end
