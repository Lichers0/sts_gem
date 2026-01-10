# app/channels/voice_channel.rb
class VoiceChannel < ApplicationCable::Channel
  def subscribed
    @handler = StsVoice::Protocol::Handler.new(
      session_id: params[:session_id] || SecureRandom.uuid,
      language: params[:language] || "ru",
      broadcaster: method(:broadcast_event)
    )

    stream_from @handler.stream_name

    @handler.start
  end

  def unsubscribed
    @handler&.stop
  end

  def audio_chunk(data)
    @handler.handle_audio(data["audio"])
  end

  def end_of_speech
    @handler.finalize_speech
  end

  def stop_generation
    @handler.barge_in
  end

  def set_language(data)
    @handler.set_language(data["language"])
  end

  private

  def broadcast_event(event, payload = {})
    if payload.is_a?(String) && payload.encoding == Encoding::BINARY
      # Encode binary audio as base64 for JSON transport
      transmit({ event: "audio_chunk", audio: Base64.strict_encode64(payload) })
    else
      transmit({ event: event.to_s, **payload })
    end
  end
end
