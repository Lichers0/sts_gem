import { useEffect, useRef, useState, useCallback } from 'react'
import { createConsumer } from '@rails/actioncable'

export function useVoiceChannel({ language, onEvent }) {
  const [state, setState] = useState('idle')
  const [audioQueue, setAudioQueue] = useState([])
  const channelRef = useRef(null)
  const consumerRef = useRef(null)

  useEffect(() => {
    consumerRef.current = createConsumer()

    channelRef.current = consumerRef.current.subscriptions.create(
      { channel: 'VoiceChannel', language },
      {
        received(data) {
          if (data instanceof ArrayBuffer || data instanceof Blob) {
            setAudioQueue(prev => [...prev, data])
            return
          }

          const { event, ...payload } = data

          if (event === 'session_ready') {
            setState(payload.state)
          }

          if (event === 'state') {
            setState(payload.state)
          }

          onEvent?.(event, payload)
        },

        connected() {
          console.log('Voice channel connected')
        },

        disconnected() {
          console.log('Voice channel disconnected')
          setState('idle')
        }
      }
    )

    return () => {
      channelRef.current?.unsubscribe()
      consumerRef.current?.disconnect()
    }
  }, [language, onEvent])

  const sendAudio = useCallback((audioChunk) => {
    if (!channelRef.current) return

    const base64 = arrayBufferToBase64(audioChunk)
    channelRef.current.perform('audio_chunk', { audio: base64 })
  }, [])

  const endSpeech = useCallback(() => {
    channelRef.current?.perform('end_of_speech')
  }, [])

  const stopGeneration = useCallback(() => {
    channelRef.current?.perform('stop_generation')
    setAudioQueue([])
  }, [])

  const setLanguage = useCallback((lang) => {
    channelRef.current?.perform('set_language', { language: lang })
  }, [])

  const consumeAudio = useCallback(() => {
    if (audioQueue.length === 0) return null

    const [next, ...rest] = audioQueue
    setAudioQueue(rest)
    return next
  }, [audioQueue])

  return {
    state,
    audioQueue,
    sendAudio,
    endSpeech,
    stopGeneration,
    setLanguage,
    consumeAudio
  }
}

function arrayBufferToBase64(buffer) {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i])
  }
  return btoa(binary)
}
