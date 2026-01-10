import { useEffect, useRef } from 'react'
import { useAudioPlayer } from '../../hooks/useAudioPlayer'

export default function AudioPlayer({
  audioQueue,
  state,
  onPlaybackStart,
  onPlaybackEnd
}) {
  const { isPlaying, enqueue, stop } = useAudioPlayer({
    onPlaybackStart,
    onPlaybackEnd
  })

  const processedCountRef = useRef(0)

  useEffect(() => {
    // Reset counter if queue was cleared (e.g., barge-in)
    if (audioQueue.length < processedCountRef.current) {
      processedCountRef.current = 0
    }

    // Only enqueue new chunks that haven't been processed yet
    const newChunks = audioQueue.slice(processedCountRef.current)
    newChunks.forEach(chunk => enqueue(chunk))
    processedCountRef.current = audioQueue.length
  }, [audioQueue, enqueue])

  useEffect(() => {
    if (state === 'listening' && isPlaying) {
      stop()
    }
  }, [state, isPlaying, stop])

  return null
}
