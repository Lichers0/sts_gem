export default function DebugPanel({
  connectionStatus,
  chunksSent,
  audioLevel,
  isSpeaking,
  lastError,
  vadError
}) {
  const connectionColors = {
    connected: 'bg-green-500',
    connecting: 'bg-yellow-500 animate-pulse',
    disconnected: 'bg-red-500',
    rejected: 'bg-red-700'
  }

  return (
    <div className="bg-gray-800 text-white text-xs p-3 rounded-lg mb-4 font-mono">
      <div className="grid grid-cols-2 gap-2">
        {/* Connection Status */}
        <div className="flex items-center gap-2">
          <div className={`w-2 h-2 rounded-full ${connectionColors[connectionStatus]}`} />
          <span>WS: {connectionStatus}</span>
        </div>

        {/* Chunks Sent */}
        <div>
          Chunks: <span className="text-green-400">{chunksSent}</span>
        </div>

        {/* Speaking Status */}
        <div className="flex items-center gap-2">
          <div className={`w-2 h-2 rounded-full ${isSpeaking ? 'bg-green-500 animate-pulse' : 'bg-gray-500'}`} />
          <span>Speaking: {isSpeaking ? 'Yes' : 'No'}</span>
        </div>

        {/* Audio Level */}
        <div className="flex items-center gap-2">
          <span>Level:</span>
          <div className="flex-1 bg-gray-600 rounded h-2 overflow-hidden">
            <div
              className="h-full bg-green-500 transition-all duration-75"
              style={{ width: `${audioLevel}%` }}
            />
          </div>
        </div>
      </div>

      {/* Error Display */}
      {(lastError || vadError) && (
        <div className="mt-2 p-2 bg-red-900 rounded text-red-200">
          {lastError || vadError}
        </div>
      )}
    </div>
  )
}
