import { useEffect, useRef, useState, useCallback } from 'react'

const VAD_CONFIG = {
  sampleRate: 16000,
  chunkDuration: 300, // ms
  silenceThreshold: 0.01,
  silenceDuration: 1000, // ms before end_of_speech
  minSpeechDuration: 250 // ms
}

export function useVAD({ onSpeechStart, onAudioChunk, onSpeechEnd }) {
  const [isRecording, setIsRecording] = useState(false)
  const [isSpeaking, setIsSpeaking] = useState(false)

  const mediaStreamRef = useRef(null)
  const audioContextRef = useRef(null)
  const processorRef = useRef(null)

  const speechStartTimeRef = useRef(null)
  const silenceStartTimeRef = useRef(null)

  const startRecording = useCallback(async () => {
    if (isRecording) return

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: VAD_CONFIG.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      mediaStreamRef.current = stream
      audioContextRef.current = new AudioContext({ sampleRate: VAD_CONFIG.sampleRate })

      const source = audioContextRef.current.createMediaStreamSource(stream)
      processorRef.current = audioContextRef.current.createScriptProcessor(4096, 1, 1)

      let audioBuffer = []

      processorRef.current.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = getAmplitude(inputData)

        audioBuffer.push(...inputData)

        // Send chunks periodically
        const samplesPerChunk = VAD_CONFIG.sampleRate * VAD_CONFIG.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          onAudioChunk?.(floatTo16BitPCM(chunk))
        }

        // Simple VAD based on amplitude
        if (amplitude > VAD_CONFIG.silenceThreshold) {
          if (!speechStartTimeRef.current) {
            speechStartTimeRef.current = Date.now()
          }

          if (!isSpeaking && Date.now() - speechStartTimeRef.current > VAD_CONFIG.minSpeechDuration) {
            setIsSpeaking(true)
            onSpeechStart?.()
          }

          silenceStartTimeRef.current = null
        } else {
          if (isSpeaking) {
            if (!silenceStartTimeRef.current) {
              silenceStartTimeRef.current = Date.now()
            }

            if (Date.now() - silenceStartTimeRef.current > VAD_CONFIG.silenceDuration) {
              setIsSpeaking(false)
              speechStartTimeRef.current = null
              silenceStartTimeRef.current = null
              onSpeechEnd?.()
            }
          }
        }
      }

      source.connect(processorRef.current)
      processorRef.current.connect(audioContextRef.current.destination)

      setIsRecording(true)
    } catch (err) {
      console.error('Failed to start recording:', err)
    }
  }, [isRecording, isSpeaking, onSpeechStart, onAudioChunk, onSpeechEnd])

  const stopRecording = useCallback(() => {
    processorRef.current?.disconnect()
    mediaStreamRef.current?.getTracks().forEach(t => t.stop())
    audioContextRef.current?.close()

    setIsRecording(false)
    setIsSpeaking(false)
    speechStartTimeRef.current = null
    silenceStartTimeRef.current = null
  }, [])

  useEffect(() => {
    return () => stopRecording()
  }, [stopRecording])

  return { isRecording, isSpeaking, startRecording, stopRecording }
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
