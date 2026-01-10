const STATE_CONFIG = {
  idle: { label: 'Ready', color: 'bg-gray-400' },
  listening: { label: 'Listening...', color: 'bg-green-500 animate-pulse' },
  processing: { label: 'Thinking...', color: 'bg-yellow-500 animate-pulse' },
  speaking: { label: 'Speaking...', color: 'bg-blue-500 animate-pulse' }
}

export default function StatusIndicator({ state, isRecording }) {
  const config = STATE_CONFIG[state] || STATE_CONFIG.idle

  return (
    <div className="flex items-center gap-2 mb-4 p-2">
      <div className={`w-3 h-3 rounded-full ${config.color}`} />
      <span className="text-sm text-gray-600">{config.label}</span>
      {isRecording && (
        <div className="ml-auto flex items-center gap-1">
          <div className="w-2 h-2 rounded-full bg-red-500 animate-pulse" />
          <span className="text-xs text-red-600">REC</span>
        </div>
      )}
    </div>
  )
}
