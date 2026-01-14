# frozen_string_literal: true

# Voice channel for real-time voice processing
# Inherits from StsBridge::Rails::VoiceChannel for full functionality
#
# Available methods to override:
#   session_id        - customize session ID extraction
#   language          - customize language
#   stt_provider      - customize STT provider
#   llm_provider      - customize LLM provider
#   tts_provider      - customize TTS provider
#   barge_in_enabled? - enable/disable barge-in
#   orchestrator_options - customize orchestrator options
#
# Available actions from client:
#   audio_chunk(data)    - send audio data { audio: base64 }
#   end_of_speech        - signal end of speech
#   stop_generation      - interrupt/barge-in
#   set_language(data)   - change language { language: 'en' }
#   speak(data)          - speak text { text: 'Hello' }
#   generate(data)       - generate from prompt { prompt: 'Tell me...' }
#
class VoiceChannel < StsBridge::Rails::VoiceChannel
  # Uncomment and customize as needed:

  # def language
  #   params[:language] || current_user&.preferred_language || 'en'
  # end

  # def barge_in_enabled?
  #   true
  # end

  # def orchestrator_options
  #   { min_tts_words: 6, threaded: true }
  # end
end
