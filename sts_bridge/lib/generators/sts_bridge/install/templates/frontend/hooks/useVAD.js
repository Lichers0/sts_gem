import { useEffect, useRef, useState, useCallback, useMemo } from 'react'

const VAD_DEFAULTS = {
  sampleRate: 16000,
  chunkDuration: 300, // ms
  silenceThreshold: 0.01,
  silenceDuration: 500, // ms before end_of_speech
  minSpeechDuration: 250 // ms
}

/**
 * Voice Activity Detection hook
 * Captures audio from microphone and detects speech
 *
 * @param {Object} options
 * @param {Function} options.onSpeechStart - Called when speech starts
 * @param {Function} options.onAudioChunk - Called with audio chunk (ArrayBuffer)
 * @param {Function} options.onSpeechEnd - Called when speech ends (silence detected)
 * @param {Object} options.config - Override VAD config
 * @returns {Object} { isRecording, isSpeaking, audioLevel, error, startRecording, stopRecording }
 */
export function useVAD({ onSpeechStart, onAudioChunk, onSpeechEnd, config = {} }) {
  const [isRecording, setIsRecording] = useState(false)
  const [isSpeaking, setIsSpeaking] = useState(false)
  const [audioLevel, setAudioLevel] = useState(0)
  const [error, setError] = useState(null)

  // Merge backend config (snake_case) with defaults
  const vadConfig = useMemo(() => ({
    ...VAD_DEFAULTS,
    ...(config?.silence_duration && { silenceDuration: config.silence_duration })
  }), [config?.silence_duration])

  const mediaStreamRef = useRef(null)
  const audioContextRef = useRef(null)
  const processorRef = useRef(null)

  const speechStartTimeRef = useRef(null)
  const silenceStartTimeRef = useRef(null)
  const isSpeakingRef = useRef(false)
  const speechEndedRef = useRef(false)

  const startRecording = useCallback(async () => {
    if (isRecording) return

    setError(null)
    speechEndedRef.current = false

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: vadConfig.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      mediaStreamRef.current = stream
      audioContextRef.current = new AudioContext({ sampleRate: vadConfig.sampleRate })

      const source = audioContextRef.current.createMediaStreamSource(stream)
      processorRef.current = audioContextRef.current.createScriptProcessor(4096, 1, 1)

      let audioBuffer = []

      processorRef.current.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = getAmplitude(inputData)

        setAudioLevel(Math.min(100, amplitude * 1000))

        audioBuffer.push(...inputData)

        const samplesPerChunk = vadConfig.sampleRate * vadConfig.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          if (!speechEndedRef.current) {
            onAudioChunk?.(floatTo16BitPCM(chunk))
          }
        }

        if (amplitude > vadConfig.silenceThreshold) {
          if (!speechStartTimeRef.current) {
            speechStartTimeRef.current = Date.now()
            speechEndedRef.current = false
          }

          if (!isSpeakingRef.current && Date.now() - speechStartTimeRef.current > vadConfig.minSpeechDuration) {
            isSpeakingRef.current = true
            setIsSpeaking(true)
            onSpeechStart?.()
          }

          silenceStartTimeRef.current = null
        } else {
          if (isSpeakingRef.current) {
            if (!silenceStartTimeRef.current) {
              silenceStartTimeRef.current = Date.now()
            }

            if (Date.now() - silenceStartTimeRef.current > vadConfig.silenceDuration) {
              isSpeakingRef.current = false
              setIsSpeaking(false)
              speechStartTimeRef.current = null
              silenceStartTimeRef.current = null
              speechEndedRef.current = true
              onSpeechEnd?.()
            }
          }
        }
      }

      source.connect(processorRef.current)
      processorRef.current.connect(audioContextRef.current.destination)

      setIsRecording(true)
    } catch (err) {
      console.error('[VAD] Failed to start recording:', err)
      setError(err.message || 'Microphone access denied')
    }
  }, [isRecording, onSpeechStart, onAudioChunk, onSpeechEnd, vadConfig])

  const stopRecording = useCallback(() => {
    processorRef.current?.disconnect()
    mediaStreamRef.current?.getTracks().forEach(t => t.stop())
    audioContextRef.current?.close()

    setIsRecording(false)
    setIsSpeaking(false)
    setAudioLevel(0)
    isSpeakingRef.current = false
    speechStartTimeRef.current = null
    silenceStartTimeRef.current = null
    speechEndedRef.current = false
  }, [])

  useEffect(() => {
    return () => stopRecording()
  }, [stopRecording])

  return { isRecording, isSpeaking, audioLevel, error, startRecording, stopRecording }
}

function getAmplitude(data) {
  let sum = 0
  for (let i = 0; i < data.length; i++) {
    sum += Math.abs(data[i])
  }
  return sum / data.length
}

function floatTo16BitPCM(float32Array) {
  const buffer = new ArrayBuffer(float32Array.length * 2)
  const view = new DataView(buffer)
  for (let i = 0; i < float32Array.length; i++) {
    const s = Math.max(-1, Math.min(1, float32Array[i]))
    view.setInt16(i * 2, s < 0 ? s * 0x8000 : s * 0x7FFF, true)
  }
  return buffer
}

export default useVAD
