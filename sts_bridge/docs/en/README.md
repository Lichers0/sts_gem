# StsBridge

Voice-to-text and text-to-voice bridge for Rails applications.

## Features

- **Multiple Pipeline Modes:**
  - `transcribe_only` - Audio → Text
  - `voice_to_text` - Audio → Text → LLM Response
  - `voice_to_voice` - Audio → Text → LLM → Audio
  - `speak_only` - Text → Audio

- **Flexible Recording:**
  - VAD (Voice Activity Detection) - automatic
  - Push-to-talk - manual control

- **Headless Frontend:**
  - Vanilla JS `BridgeClient` class
  - React hooks for easy integration

## Quick Start

```bash
# Add to Gemfile
gem 'sts_bridge', path: '../sts_bridge'

# Install
rails generate sts_bridge:install

# Set API key
export OPENAI_API_KEY=your_key
```

## Documentation

- [Installation](installation.md)
- [Configuration](configuration.md)
- [Pipeline Modes](modes.md)
- [Frontend Integration](frontend.md)
