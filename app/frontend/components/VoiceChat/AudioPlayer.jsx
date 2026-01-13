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
    // Queue was cleared (e.g., barge-in) - stop playback immediately
    if (audioQueue.length === 0 && processedCountRef.current > 0) {
      console.log('[AudioPlayer] Queue cleared, stopping playback')
      stop()
      processedCountRef.current = 0
      return
    }

    // Reset counter if queue was cleared
    if (audioQueue.length < processedCountRef.current) {
      processedCountRef.current = 0
    }

    // Only enqueue new chunks that haven't been processed yet
    const newChunks = audioQueue.slice(processedCountRef.current)
    newChunks.forEach(chunk => enqueue(chunk))
    processedCountRef.current = audioQueue.length
  }, [audioQueue, enqueue, stop])

  return null
}
