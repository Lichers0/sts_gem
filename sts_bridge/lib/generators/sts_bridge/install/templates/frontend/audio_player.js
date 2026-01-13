export class AudioPlayer {
  constructor(options = {}) {
    this.onPlaybackStart = options.onPlaybackStart || (() => {})
    this.onPlaybackEnd = options.onPlaybackEnd || (() => {})
    this.onError = options.onError || (() => {})

    this.audioContext = null
    this.queue = []
    this.isPlaying = false
    this.currentSource = null
  }

  async init() {
    if (!this.audioContext) {
      this.audioContext = new AudioContext()
    }
    if (this.audioContext.state === 'suspended') {
      await this.audioContext.resume()
    }
  }

  enqueue(audioData) {
    this.queue.push(audioData)
    if (!this.isPlaying) {
      this._playNext()
    }
  }

  clear() {
    this.queue = []
    if (this.currentSource) {
      this.currentSource.stop()
      this.currentSource = null
    }
    this.isPlaying = false
  }

  async _playNext() {
    if (this.queue.length === 0) {
      this.isPlaying = false
      this.onPlaybackEnd()
      return
    }

    this.isPlaying = true
    this.onPlaybackStart()

    const audioData = this.queue.shift()

    try {
      await this.init()
      const audioBuffer = await this.audioContext.decodeAudioData(audioData.slice(0))

      this.currentSource = this.audioContext.createBufferSource()
      this.currentSource.buffer = audioBuffer
      this.currentSource.connect(this.audioContext.destination)

      this.currentSource.onended = () => {
        this.currentSource = null
        this._playNext()
      }

      this.currentSource.start()
    } catch (err) {
      this.onError(err.message)
      this._playNext()
    }
  }
}
