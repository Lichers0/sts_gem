import { useEffect, useRef, useState, useCallback } from 'react'
import { createConsumer } from '@rails/actioncable'

export function useVoiceChannel({ language, onEvent }) {
  const [state, setState] = useState('idle')
  const [connectionStatus, setConnectionStatus] = useState('disconnected')
  const [audioQueue, setAudioQueue] = useState([])
  const [chunksSent, setChunksSent] = useState(0)
  const [lastError, setLastError] = useState(null)
  const [vadConfig, setVadConfig] = useState(null)
  const channelRef = useRef(null)
  const consumerRef = useRef(null)

  useEffect(() => {
    setConnectionStatus('connecting')
    consumerRef.current = createConsumer()

    channelRef.current = consumerRef.current.subscriptions.create(
      { channel: 'VoiceChannel', language },
      {
        received(data) {
          console.log('[WS] Received:', data)

          if (data instanceof ArrayBuffer || data instanceof Blob) {
            setAudioQueue(prev => [...prev, data])
            return
          }

          const { event, ...payload } = data

          if (event === 'audio_chunk' && payload.audio) {
            // Decode base64 audio to ArrayBuffer
            const binary = atob(payload.audio)
            const bytes = new Uint8Array(binary.length)
            for (let i = 0; i < binary.length; i++) {
              bytes[i] = binary.charCodeAt(i)
            }
            console.log('[WS] Received audio chunk:', bytes.length, 'bytes')
            setAudioQueue(prev => [...prev, bytes.buffer])
            return
          }

          if (event === 'session_ready') {
            console.log('[WS] Session ready:', payload)
            setState(payload.state)
            if (payload.vad_config) {
              setVadConfig(payload.vad_config)
            }
          }

          if (event === 'state') {
            setState(payload.state)
          }

          if (event === 'generation_stopped') {
            console.log('[WS] Generation stopped, clearing audio queue')
            setAudioQueue([])
          }

          if (event === 'error') {
            console.error('[WS] Error:', payload)
            setLastError(payload.message || 'Unknown error')
          }

          onEvent?.(event, payload)
        },

        connected() {
          console.log('[WS] Voice channel connected')
          setConnectionStatus('connected')
          setLastError(null)
        },

        disconnected() {
          console.log('[WS] Voice channel disconnected')
          setConnectionStatus('disconnected')
          setState('idle')
        },

        rejected() {
          console.error('[WS] Voice channel rejected')
          setConnectionStatus('rejected')
          setLastError('Connection rejected')
        }
      }
    )

    return () => {
      channelRef.current?.unsubscribe()
      consumerRef.current?.disconnect()
    }
  }, [language, onEvent])

  const sendAudio = useCallback((audioChunk) => {
    if (!channelRef.current) {
      console.warn('[WS] Cannot send audio: channel not ready')
      return
    }

    const base64 = arrayBufferToBase64(audioChunk)
    channelRef.current.perform('audio_chunk', { audio: base64 })
    setChunksSent(prev => prev + 1)
  }, [])

  const endSpeech = useCallback(() => {
    console.log('[WS] Sending end_of_speech')
    channelRef.current?.perform('end_of_speech')
  }, [])

  const stopGeneration = useCallback(() => {
    console.log('[WS] Sending stop_generation')
    channelRef.current?.perform('stop_generation')
    setAudioQueue([])
  }, [])

  const clearAudioQueue = useCallback(() => {
    console.log('[WS] Clearing audio queue')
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

  const resetChunkCounter = useCallback(() => {
    setChunksSent(0)
  }, [])

  return {
    state,
    connectionStatus,
    audioQueue,
    chunksSent,
    lastError,
    vadConfig,
    sendAudio,
    endSpeech,
    stopGeneration,
    clearAudioQueue,
    setLanguage,
    consumeAudio,
    resetChunkCounter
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
