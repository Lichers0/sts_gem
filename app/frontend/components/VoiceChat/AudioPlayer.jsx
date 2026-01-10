import { useEffect } from 'react'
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

  useEffect(() => {
    audioQueue.forEach(chunk => enqueue(chunk))
  }, [audioQueue, enqueue])

  useEffect(() => {
    if (state === 'listening' && isPlaying) {
      stop()
    }
  }, [state, isPlaying, stop])

  if (!isPlaying) return null

  return (
    <div className="flex items-center justify-center gap-1 py-2">
      {[...Array(5)].map((_, i) => (
        <div
          key={i}
          className="w-1 bg-blue-500 rounded animate-pulse"
          style={{
            height: `${12 + Math.random() * 12}px`,
            animationDelay: `${i * 0.1}s`
          }}
        />
      ))}
    </div>
  )
}
