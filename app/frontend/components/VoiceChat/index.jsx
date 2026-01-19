import { useState, useCallback } from 'react'
import { useVoiceChannel } from '../../hooks/useVoiceChannel'
import { useVAD } from '../../hooks/useVAD'
import AudioPlayer from './AudioPlayer'
import AudioRecorder from './AudioRecorder'
import StatusIndicator from './StatusIndicator'
import TranscriptLog from './TranscriptLog'
import DebugPanel from './DebugPanel'

export default function VoiceChat({ language = 'ru' }) {
  const [messages, setMessages] = useState([])
  const [partialText, setPartialText] = useState('')
  const [isThinking, setIsThinking] = useState(false)
  const [isPlaying, setIsPlaying] = useState(false)

  const handleEvent = useCallback((event, payload) => {
    console.log('[VoiceChat] Event:', event, payload)

    switch (event) {
      case 'transcript_partial':
        setPartialText(payload.text)
        break

      case 'user_message':
        setMessages(prev => [...prev, { role: 'user', text: payload.text }])
        setPartialText('')
        setIsThinking(true)
        break

      case 'assistant_message':
        setMessages(prev => [...prev, { role: 'assistant', text: payload.text }])
        setIsThinking(false)
        break

      case 'generation_stopped':
        setIsThinking(false)
        break
    }
  }, [])

  const {
    state,
    connectionStatus,
    chunksSent,
    lastError,
    vadConfig,
    sendAudio,
    endSpeech,
    stopGeneration,
    audioQueue,
    clearAudioQueue
  } = useVoiceChannel({
    language,
    onEvent: handleEvent
  })

  const {
    isRecording,
    isSpeaking,
    audioLevel,
    error: vadError,
    startRecording,
    stopRecording
  } = useVAD({
    onSpeechStart: () => console.log('[VoiceChat] Speech started'),
    onAudioChunk: sendAudio,
    onSpeechEnd: endSpeech,
    config: vadConfig
  })

  const handleBargeIn = useCallback(() => {
    stopGeneration()
    startRecording()
  }, [stopGeneration, startRecording])

  return (
    <div className="flex flex-col h-screen max-w-2xl mx-auto p-4">
      <DebugPanel
        connectionStatus={connectionStatus}
        chunksSent={chunksSent}
        audioLevel={audioLevel}
        isSpeaking={isSpeaking}
        lastError={lastError}
        vadError={vadError}
      />

      <StatusIndicator state={state} isRecording={isRecording} isPlaying={isPlaying} />

      <TranscriptLog
        messages={messages}
        partialText={partialText}
        isThinking={isThinking}
        className="flex-1 overflow-y-auto"
      />

      <AudioPlayer
        audioQueue={audioQueue}
        state={state}
        onPlaybackStart={() => setIsPlaying(true)}
        onPlaybackEnd={() => setIsPlaying(false)}
      />

      <AudioRecorder
        isRecording={isRecording}
        isPlaying={isPlaying}
        onStart={startRecording}
        onStop={stopRecording}
        onBargeIn={handleBargeIn}
      />
    </div>
  )
}
