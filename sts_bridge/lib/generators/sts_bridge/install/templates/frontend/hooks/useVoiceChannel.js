import { useEffect, useRef, useState, useCallback } from 'react'
import { createConsumer } from '@rails/actioncable'

/**
 * WebSocket channel hook for voice communication
 *
 * @param {Object} options
 * @param {string} options.language - Language code (default: 'ru')
 * @param {string} options.sessionId - Session ID (optional, auto-generated if not provided)
 * @param {string} options.channelName - Channel name (default: 'VoiceChannel')
 * @param {Function} options.onEvent - Callback for all events
 * @returns {Object} Channel state and methods
 */
export function useVoiceChannel({ language = 'ru', sessionId, channelName = 'VoiceChannel', onEvent }) {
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

    const params = { channel: channelName, language }
    if (sessionId) params.session_id = sessionId

    channelRef.current = consumerRef.current.subscriptions.create(
      params,
      {
        received(data) {
          if (data instanceof ArrayBuffer || data instanceof Blob) {
            setAudioQueue(prev => [...prev, data])
            return
          }

          const { event, ...payload } = data

          if (event === 'audio_chunk' && payload.audio) {
            const binary = atob(payload.audio)
            const bytes = new Uint8Array(binary.length)
            for (let i = 0; i < binary.length; i++) {
              bytes[i] = binary.charCodeAt(i)
            }
            setAudioQueue(prev => [...prev, bytes.buffer])
            return
          }

          if (event === 'session_ready') {
            setState(payload.state)
            if (payload.vad_config) {
              setVadConfig(payload.vad_config)
            }
          }

          if (event === 'state') {
            setState(payload.state)
          }

          if (event === 'generation_stopped') {
            setAudioQueue([])
          }

          if (event === 'error') {
            console.error('[WS] Error:', payload)
            setLastError(payload.message || 'Unknown error')
          }

          onEvent?.(event, payload)
        },

        connected() {
          setConnectionStatus('connected')
          setLastError(null)
        },

        disconnected() {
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
  }, [language, sessionId, channelName, onEvent])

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
    channelRef.current?.perform('end_of_speech')
  }, [])

  const stopGeneration = useCallback(() => {
    channelRef.current?.perform('stop_generation')
    setAudioQueue([])
  }, [])

  const clearAudioQueue = useCallback(() => {
    setAudioQueue([])
  }, [])

  const setLanguage = useCallback((lang) => {
    channelRef.current?.perform('set_language', { language: lang })
  }, [])

  const speak = useCallback((text) => {
    channelRef.current?.perform('speak', { text })
  }, [])

  const generate = useCallback((prompt) => {
    channelRef.current?.perform('generate', { prompt })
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
    speak,
    generate,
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

export default useVoiceChannel
