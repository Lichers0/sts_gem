import { useEffect, useRef, useState, useCallback, useMemo } from 'react'

const VAD_DEFAULTS = {
  sampleRate: 16000,
  chunkDuration: 300, // ms
  silenceThreshold: 0.01,
  silenceDuration: 500, // ms before end_of_speech
  minSpeechDuration: 250 // ms
}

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
  const speechEndedRef = useRef(false)  // Block chunks after end_of_speech

  const startRecording = useCallback(async () => {
    if (isRecording) return

    setError(null)
    speechEndedRef.current = false  // Reset on new recording

    try {
      console.log('[VAD] Requesting microphone access...')
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: vadConfig.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      console.log('[VAD] Microphone access granted')
      mediaStreamRef.current = stream
      audioContextRef.current = new AudioContext({ sampleRate: vadConfig.sampleRate })

      const source = audioContextRef.current.createMediaStreamSource(stream)
      processorRef.current = audioContextRef.current.createScriptProcessor(4096, 1, 1)

      let audioBuffer = []
      let chunkCount = 0

      processorRef.current.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = getAmplitude(inputData)

        // Update audio level for visualization (scale to 0-100)
        setAudioLevel(Math.min(100, amplitude * 1000))

        audioBuffer.push(...inputData)

        // Send chunks periodically (but not after speech ended)
        const samplesPerChunk = vadConfig.sampleRate * vadConfig.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          chunkCount++
          if (!speechEndedRef.current) {
            console.log(`[VAD] Sending chunk #${chunkCount}, amplitude: ${amplitude.toFixed(4)}`)
            onAudioChunk?.(floatTo16BitPCM(chunk))
          }
        }

        // Simple VAD based on amplitude
        if (amplitude > vadConfig.silenceThreshold) {
          if (!speechStartTimeRef.current) {
            speechStartTimeRef.current = Date.now()
            speechEndedRef.current = false  // Allow sending chunks immediately
            console.log('[VAD] Speech started (tentative), resetting speechEnded')
          }

          if (!isSpeakingRef.current && Date.now() - speechStartTimeRef.current > vadConfig.minSpeechDuration) {
            isSpeakingRef.current = true
            setIsSpeaking(true)
            console.log('[VAD] Speech confirmed')
            onSpeechStart?.()
          }

          silenceStartTimeRef.current = null
        } else {
          if (isSpeakingRef.current) {
            if (!silenceStartTimeRef.current) {
              silenceStartTimeRef.current = Date.now()
              console.log('[VAD] Silence started')
            }

            if (Date.now() - silenceStartTimeRef.current > vadConfig.silenceDuration) {
              isSpeakingRef.current = false
              setIsSpeaking(false)
              speechStartTimeRef.current = null
              silenceStartTimeRef.current = null
              speechEndedRef.current = true  // Block further chunks
              console.log('[VAD] Speech ended, triggering end_of_speech')
              onSpeechEnd?.()
            }
          }
        }
      }

      source.connect(processorRef.current)
      processorRef.current.connect(audioContextRef.current.destination)

      setIsRecording(true)
      console.log('[VAD] Recording started')
    } catch (err) {
      console.error('[VAD] Failed to start recording:', err)
      setError(err.message || 'Microphone access denied')
    }
  }, [isRecording, onSpeechStart, onAudioChunk, onSpeechEnd, vadConfig])

  const stopRecording = useCallback(() => {
    console.log('[VAD] Stopping recording')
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
