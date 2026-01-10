# spec/lib/sts_voice/providers/openai/chat_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Providers::OpenAI::Chat do
  subject(:provider) { described_class.new }

  before do
    allow(StsVoice.config).to receive(:openai_api_key).and_return("test-key")
    allow(StsVoice.config).to receive(:system_prompt).and_return("You are helpful.")
  end

  describe "#stream_completion" do
    let(:messages) { [{ role: :user, content: "Hello" }] }
    let(:chunks) { [] }
    let(:sentences) { [] }

    it "streams chunks from OpenAI" do
      sse_response = <<~SSE
        data: {"choices":[{"delta":{"content":"Hi"}}]}

        data: {"choices":[{"delta":{"content":" there"}}]}

        data: {"choices":[{"delta":{"content":"!"}}]}

        data: [DONE]
      SSE

      stub_request(:post, "https://api.openai.com/v1/chat/completions")
        .to_return(status: 200, body: sse_response)

      provider.stream_completion(
        messages: messages,
        on_chunk: ->(chunk) { chunks << chunk }
      )

      expect(chunks).to eq(["Hi", " there", "!"])
    end

    it "detects sentences for TTS" do
      sse_response = <<~SSE
        data: {"choices":[{"delta":{"content":"Hello"}}]}

        data: {"choices":[{"delta":{"content":"."}}]}

        data: {"choices":[{"delta":{"content":" How"}}]}

        data: {"choices":[{"delta":{"content":" are you?"}}]}

        data: [DONE]
      SSE

      stub_request(:post, "https://api.openai.com/v1/chat/completions")
        .to_return(status: 200, body: sse_response)

      provider.stream_completion(
        messages: messages,
        on_chunk: ->(chunk) { chunks << chunk },
        on_sentence: ->(sentence) { sentences << sentence }
      )

      expect(sentences).to include("Hello.")
    end
  end

  describe "#cancel!" do
    it "sets cancelled flag" do
      provider.cancel!

      expect(provider.instance_variable_get(:@cancelled)).to be true
    end
  end
end
