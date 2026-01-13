# frozen_string_literal: true

require "base64"

module StsBridge
  class Channel
    PIPELINES = {
      transcribe_only: Pipeline::TranscribeOnly,
      voice_to_text: Pipeline::VoiceToText,
      voice_to_voice: Pipeline::VoiceToVoice,
      speak_only: Pipeline::SpeakOnly
    }.freeze

    attr_reader :pipeline, :mode

    def initialize(mode: :voice_to_voice, on_transcript: nil, on_response: nil, on_audio: nil, on_partial: nil, messages: [])
      @mode = mode.to_sym

      pipeline_class = PIPELINES[@mode]
      raise PipelineError, "Unknown pipeline mode: #{@mode}" unless pipeline_class

      callbacks = {
        on_transcript: on_transcript,
        on_response: on_response,
        on_audio: on_audio,
        on_partial: on_partial
      }.compact

      @pipeline = pipeline_class.new(callbacks: callbacks, messages: messages)
    end

    def push_audio(base64_audio)
      audio = Base64.decode64(base64_audio)
      @pipeline.push_audio(audio)
    end

    def finalize
      @pipeline.finalize
    end

    def speak(text)
      @pipeline.speak(text)
    end

    def stop
      @pipeline.cancel!
    end

    def disconnect
      @pipeline.cancel!
    end
  end
end
