import { useState, useEffect, useMemo, useCallback } from 'react'
import { BridgeClient } from '../client'
import { AudioPlayer } from '../audio_player'

export function useBridge(options = {}) {
  const [state, setState] = useState('disconnected')
  const [transcript, setTranscript] = useState('')
  const [response, setResponse] = useState('')
  const [partial, setPartial] = useState('')
  const [error, setError] = useState(null)

  const audioPlayer = useMemo(() => new AudioPlayer({
    onPlaybackStart: () => setState('speaking'),
    onPlaybackEnd: () => setState('idle'),
    onError: (err) => setError(err)
  }), [])

  const client = useMemo(() => new BridgeClient({
    ...options,
    onStateChange: setState,
    onTranscript: setTranscript,
    onResponse: setResponse,
    onPartial: setPartial,
    onAudio: (data) => audioPlayer.enqueue(data),
    onError: setError,
    onReady: () => setState('idle')
  }), [])

  useEffect(() => {
    client.connect()
    return () => client.disconnect()
  }, [client])

  const startRecording = useCallback(() => {
    setTranscript('')
    setResponse('')
    setPartial('')
    client.startRecording()
  }, [client])

  const stopRecording = useCallback(() => {
    client.stopRecording()
  }, [client])

  const speak = useCallback((text) => {
    client.speak(text)
  }, [client])

  const stopSpeaking = useCallback(() => {
    audioPlayer.clear()
    client.stopSpeaking()
  }, [client, audioPlayer])

  return {
    state,
    transcript,
    response,
    partial,
    error,
    startRecording,
    stopRecording,
    speak,
    stopSpeaking
  }
}
