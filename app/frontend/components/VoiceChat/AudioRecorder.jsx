export default function AudioRecorder({
  state,
  isRecording,
  onStart,
  onStop,
  onBargeIn
}) {
  const isSpeaking = state === 'speaking'

  const handleClick = () => {
    if (isSpeaking) {
      onBargeIn()
    } else if (isRecording) {
      onStop()
    } else {
      onStart()
    }
  }

  return (
    <div className="flex justify-center py-4">
      <button
        onClick={handleClick}
        className={`w-16 h-16 rounded-full flex items-center justify-center transition-all ${
          isRecording
            ? 'bg-red-500 hover:bg-red-600'
            : isSpeaking
              ? 'bg-orange-500 hover:bg-orange-600'
              : 'bg-blue-500 hover:bg-blue-600'
        }`}
      >
        {isRecording ? (
          <StopIcon />
        ) : isSpeaking ? (
          <InterruptIcon />
        ) : (
          <MicIcon />
        )}
      </button>
    </div>
  )
}

function MicIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z" />
    </svg>
  )
}

function StopIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 24 24">
      <rect x="6" y="6" width="12" height="12" rx="1" />
    </svg>
  )
}

function InterruptIcon() {
  return (
    <svg className="w-6 h-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2}
        d="M9 10a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1h-4a1 1 0 01-1-1v-4z" />
    </svg>
  )
}
