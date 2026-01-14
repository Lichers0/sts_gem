import { useEffect, useRef, useCallback, useState } from 'react'

/**
 * Audio playback hook for streaming audio chunks
 *
 * @param {Object} options
 * @param {Function} options.onPlaybackStart - Called when playback starts
 * @param {Function} options.onPlaybackEnd - Called when playback ends
 * @returns {Object} { isPlaying, enqueue, stop, clear }
 */
export function useAudioPlayer({ onPlaybackStart, onPlaybackEnd }) {
  const [isPlaying, setIsPlaying] = useState(false)
  const audioContextRef = useRef(null)
  const queueRef = useRef([])
  const currentSourceRef = useRef(null)
  const isPlayingRef = useRef(false)

  const initContext = useCallback(() => {
    if (!audioContextRef.current) {
      audioContextRef.current = new AudioContext()
    }
    return audioContextRef.current
  }, [])

  const playNext = useCallback(async () => {
    if (queueRef.current.length === 0) {
      isPlayingRef.current = false
      setIsPlaying(false)
      onPlaybackEnd?.()
      return
    }

    const audioData = queueRef.current.shift()
    const ctx = initContext()

    try {
      const audioBuffer = await ctx.decodeAudioData(audioData.slice(0))
      const source = ctx.createBufferSource()
      source.buffer = audioBuffer
      source.connect(ctx.destination)

      currentSourceRef.current = source

      source.onended = () => {
        currentSourceRef.current = null
        playNext()
      }

      source.start()
    } catch (err) {
      console.error('Audio decode error:', err)
      playNext()
    }
  }, [initContext, onPlaybackEnd])

  const enqueue = useCallback((audioChunk) => {
    queueRef.current.push(audioChunk)

    if (!isPlayingRef.current) {
      isPlayingRef.current = true
      setIsPlaying(true)
      onPlaybackStart?.()
      playNext()
    }
  }, [playNext, onPlaybackStart])

  const stop = useCallback(() => {
    currentSourceRef.current?.stop()
    currentSourceRef.current = null
    queueRef.current = []
    isPlayingRef.current = false
    setIsPlaying(false)
  }, [])

  const clear = useCallback(() => {
    queueRef.current = []
  }, [])

  useEffect(() => {
    return () => {
      stop()
      audioContextRef.current?.close()
    }
  }, [stop])

  return { isPlaying, enqueue, stop, clear }
}

export default useAudioPlayer
