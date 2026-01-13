import { useState, useCallback, useMemo } from 'react'
import { AudioPlayer } from '../audio_player'

export function useVoiceOutput(client) {
  const [isSpeaking, setIsSpeaking] = useState(false)
  const [response, setResponse] = useState('')

  const audioPlayer = useMemo(() => new AudioPlayer({
    onPlaybackStart: () => setIsSpeaking(true),
    onPlaybackEnd: () => setIsSpeaking(false)
  }), [])

  const speak = useCallback((text) => {
    client.speak(text)
  }, [client])

  const stop = useCallback(() => {
    audioPlayer.clear()
    client.stopSpeaking()
    setIsSpeaking(false)
  }, [client, audioPlayer])

  const setCallbacks = useCallback(() => {
    client.onResponse = setResponse
    client.onAudio = (data) => audioPlayer.enqueue(data)
  }, [client, audioPlayer])

  return {
    isSpeaking,
    response,
    speak,
    stop,
    setCallbacks
  }
}
