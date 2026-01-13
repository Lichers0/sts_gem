import { createConsumer } from '@rails/actioncable'

export class BridgeClient {
  constructor(options = {}) {
    this.mode = options.mode || 'voice_to_voice'
    this.recordingMode = options.recordingMode || 'vad' // 'vad' | 'push_to_talk'
    this.language = options.language || 'ru'

    // Callbacks
    this.onTranscript = options.onTranscript || (() => {})
    this.onResponse = options.onResponse || (() => {})
    this.onAudio = options.onAudio || (() => {})
    this.onPartial = options.onPartial || (() => {})
    this.onStateChange = options.onStateChange || (() => {})
    this.onReady = options.onReady || (() => {})
    this.onError = options.onError || (() => {})

    this.state = 'disconnected'
    this.consumer = null
    this.channel = null

    // Audio recording
    this.mediaStream = null
    this.audioContext = null
    this.processor = null
    this.isRecording = false

    // VAD state
    this.speechStartTime = null
    this.silenceStartTime = null
    this.isSpeaking = false
    this.speechEnded = false

    // VAD config
    this.vadConfig = {
      sampleRate: 16000,
      chunkDuration: 300,
      silenceThreshold: 0.01,
      silenceDuration: 1000,
      minSpeechDuration: 250
    }
  }

  connect() {
    if (this.state !== 'disconnected') return

    this._setState('connecting')
    this.consumer = createConsumer()

    this.channel = this.consumer.subscriptions.create(
      { channel: 'BridgeChannel', mode: this.mode, language: this.language },
      {
        received: (data) => this._handleMessage(data),
        connected: () => this._setState('connected'),
        disconnected: () => this._setState('disconnected'),
        rejected: () => {
          this._setState('disconnected')
          this.onError('Connection rejected')
        }
      }
    )
  }

  disconnect() {
    this.stopRecording()
    this.channel?.unsubscribe()
    this.consumer?.disconnect()
    this._setState('disconnected')
  }

  async startRecording() {
    if (this.isRecording) return

    try {
      this.mediaStream = await navigator.mediaDevices.getUserMedia({
        audio: {
          sampleRate: this.vadConfig.sampleRate,
          channelCount: 1,
          echoCancellation: true,
          noiseSuppression: true
        }
      })

      this.audioContext = new AudioContext({ sampleRate: this.vadConfig.sampleRate })
      const source = this.audioContext.createMediaStreamSource(this.mediaStream)
      this.processor = this.audioContext.createScriptProcessor(4096, 1, 1)

      this.speechEnded = false
      this.isRecording = true
      this._setState('recording')

      let audioBuffer = []

      this.processor.onaudioprocess = (e) => {
        const inputData = e.inputBuffer.getChannelData(0)
        const amplitude = this._getAmplitude(inputData)

        audioBuffer.push(...inputData)

        const samplesPerChunk = this.vadConfig.sampleRate * this.vadConfig.chunkDuration / 1000
        if (audioBuffer.length >= samplesPerChunk) {
          const chunk = new Float32Array(audioBuffer.splice(0, samplesPerChunk))
          if (!this.speechEnded) {
            this._sendAudio(this._floatTo16BitPCM(chunk))
          }
        }

        if (this.recordingMode === 'vad') {
          this._processVAD(amplitude)
        }
      }

      source.connect(this.processor)
      this.processor.connect(this.audioContext.destination)
    } catch (err) {
      this.onError(err.message || 'Microphone access denied')
    }
  }

  stopRecording() {
    if (!this.isRecording) return

    this.processor?.disconnect()
    this.mediaStream?.getTracks().forEach(t => t.stop())
    this.audioContext?.close()

    this.isRecording = false
    this.isSpeaking = false
    this.speechStartTime = null
    this.silenceStartTime = null

    // For push_to_talk mode, send end signal
    if (this.recordingMode === 'push_to_talk' && !this.speechEnded) {
      this.speechEnded = true
      this.channel?.send({ type: 'end' })
      this._setState('processing')
    }
  }

  speak(text) {
    if (!text || !text.trim()) return
    this.channel?.send({ type: 'speak', text: text })
    this._setState('speaking')
  }

  stopSpeaking() {
    this.channel?.send({ type: 'stop' })
    this._setState('idle')
  }

  getState() {
    return this.state
  }

  // Private methods

  _setState(newState) {
    if (this.state !== newState) {
      this.state = newState
      this.onStateChange(newState)
    }
  }

  _handleMessage(data) {
    const { event, ...payload } = data

    switch (event) {
      case 'ready':
        this._setState('idle')
        this.onReady(payload)
        break
      case 'transcript':
        this.onTranscript(payload.text)
        break
      case 'response':
        this.onResponse(payload.text)
        break
      case 'audio':
        const binary = atob(payload.data)
        const bytes = new Uint8Array(binary.length)
        for (let i = 0; i < binary.length; i++) {
          bytes[i] = binary.charCodeAt(i)
        }
        this.onAudio(bytes.buffer)
        break
      case 'partial':
        this.onPartial(payload.text)
        break
      case 'error':
        this.onError(payload.message)
        break
    }
  }

  _sendAudio(audioBuffer) {
    const base64 = this._arrayBufferToBase64(audioBuffer)
    this.channel?.send({ type: 'audio', data: base64 })
  }

  _processVAD(amplitude) {
    if (amplitude > this.vadConfig.silenceThreshold) {
      if (!this.speechStartTime) {
        this.speechStartTime = Date.now()
        this.speechEnded = false
      }

      if (!this.isSpeaking && Date.now() - this.speechStartTime > this.vadConfig.minSpeechDuration) {
        this.isSpeaking = true
      }

      this.silenceStartTime = null
    } else {
      if (this.isSpeaking) {
        if (!this.silenceStartTime) {
          this.silenceStartTime = Date.now()
        }

        if (Date.now() - this.silenceStartTime > this.vadConfig.silenceDuration) {
          this.isSpeaking = false
          this.speechStartTime = null
          this.silenceStartTime = null
          this.speechEnded = true
          this.channel?.send({ type: 'end' })
          this._setState('processing')
        }
      }
    }
  }

  _getAmplitude(data) {
    let sum = 0
    for (let i = 0; i < data.length; i++) {
      sum += Math.abs(data[i])
    }
    return sum / data.length
  }

  _floatTo16BitPCM(float32Array) {
    const buffer = new ArrayBuffer(float32Array.length * 2)
    const view = new DataView(buffer)
    for (let i = 0; i < float32Array.length; i++) {
      const s = Math.max(-1, Math.min(1, float32Array[i]))
      view.setInt16(i * 2, s < 0 ? s * 0x8000 : s * 0x7FFF, true)
    }
    return buffer
  }

  _arrayBufferToBase64(buffer) {
    const bytes = new Uint8Array(buffer)
    let binary = ''
    for (let i = 0; i < bytes.byteLength; i++) {
      binary += String.fromCharCode(bytes[i])
    }
    return btoa(binary)
  }
}
