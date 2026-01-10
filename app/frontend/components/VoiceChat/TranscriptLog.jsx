import { useEffect, useRef } from 'react'

export default function TranscriptLog({
  messages,
  partialText,
  isThinking,
  className
}) {
  const scrollRef = useRef(null)

  useEffect(() => {
    scrollRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages, partialText, isThinking])

  return (
    <div className={className}>
      {messages.map((msg, i) => (
        <div
          key={i}
          className={`mb-3 p-3 rounded-lg ${
            msg.role === 'user'
              ? 'bg-blue-100 ml-8'
              : 'bg-gray-100 mr-8'
          }`}
        >
          <span className="text-xs text-gray-500 block mb-1">
            {msg.role === 'user' ? 'You' : 'Assistant'}
          </span>
          {msg.text}
        </div>
      ))}

      {partialText && (
        <div className="mb-3 p-3 rounded-lg bg-blue-50 ml-8 opacity-70">
          <span className="text-xs text-gray-500 block mb-1">You</span>
          {partialText}
          <span className="animate-pulse">|</span>
        </div>
      )}

      {isThinking && (
        <div className="mb-3 p-3 rounded-lg bg-gray-50 mr-8">
          <span className="text-xs text-gray-500 block mb-1">Assistant</span>
          <span className="flex gap-1">
            <span className="animate-bounce">.</span>
            <span className="animate-bounce" style={{ animationDelay: '0.1s' }}>.</span>
            <span className="animate-bounce" style={{ animationDelay: '0.2s' }}>.</span>
          </span>
        </div>
      )}

      <div ref={scrollRef} />
    </div>
  )
}
