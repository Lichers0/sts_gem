# StsBridge

Мост голос-текст и текст-голос для Rails приложений.

## Возможности

- **Несколько режимов pipeline:**
  - `transcribe_only` - Аудио → Текст
  - `voice_to_text` - Аудио → Текст → Ответ LLM
  - `voice_to_voice` - Аудио → Текст → LLM → Аудио
  - `speak_only` - Текст → Аудио

- **Гибкая запись:**
  - VAD (Voice Activity Detection) - автоматическая
  - Push-to-talk - ручное управление

- **Headless фронтенд:**
  - Vanilla JS класс `BridgeClient`
  - React hooks для простой интеграции

## Быстрый старт

```bash
# Добавить в Gemfile
gem 'sts_bridge', path: '../sts_bridge'

# Установить
rails generate sts_bridge:install

# Установить API ключ
export OPENAI_API_KEY=your_key
```

## Документация

- [Установка](installation.md)
- [Конфигурация](configuration.md)
- [Режимы Pipeline](modes.md)
- [Интеграция фронтенда](frontend.md)
