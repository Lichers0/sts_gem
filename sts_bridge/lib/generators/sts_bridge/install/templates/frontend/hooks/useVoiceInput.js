import { useState, useCallback } from 'react'

export function useVoiceInput(client) {
  const [isRecording, setIsRecording] = useState(false)
  const [transcript, setTranscript] = useState('')
  const [partial, setPartial] = useState('')

  const start = useCallback(async () => {
    setTranscript('')
    setPartial('')
    setIsRecording(true)
    await client.startRecording()
  }, [client])

  const stop = useCallback(() => {
    setIsRecording(false)
    client.stopRecording()
  }, [client])

  const setCallbacks = useCallback(() => {
    client.onTranscript = setTranscript
    client.onPartial = setPartial
  }, [client])

  return {
    isRecording,
    transcript,
    partial,
    start,
    stop,
    setCallbacks
  }
}
