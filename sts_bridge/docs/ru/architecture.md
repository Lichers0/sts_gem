# Модульная архитектура

StsBridge использует модульную архитектуру — подключайте только нужные компоненты.

## Компоненты

### Session (Сессия)

Управляет состоянием и историей разговора.

```ruby
# Создать сессию
session = StsBridge::Session::Manager.create(language: 'ru')

# Найти существующую
session = StsBridge::Session::Manager.find(session_id)

# Найти или создать
session = StsBridge::Session::Manager.find_or_create(session_id, language: 'ru')
```

**Данные сессии:**
- `id` — уникальный идентификатор
- `language` — код языка
- `voice` — голос TTS
- `messages` — история сообщений
- `current_state` — состояние state machine

### State Machine (Машина состояний)

Отслеживает поток разговора: `idle → listening → processing → speaking`

```ruby
session.state_machine.trigger(:voice_started)   # idle → listening
session.state_machine.trigger(:end_of_speech)   # listening → processing
session.state_machine.trigger(:first_audio)     # processing → speaking
session.state_machine.trigger(:audio_ended)     # speaking → idle
session.state_machine.trigger(:barge_in)        # любое → listening

# Проверить состояние
session.state_machine.idle?
session.state_machine.listening?
session.state_machine.processing?
session.state_machine.speaking?

# Проверить возможность перехода
session.state_machine.can?(:barge_in)
```

### Orchestrator (Оркестратор)

Главный движок обработки. Собирается из нужных провайдеров:

```ruby
# Полный voice-to-voice
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  broadcaster: ->(event, payload) { ... },
  stt: StsBridge::Providers::OpenAI::STT.new,
  llm: StsBridge::Providers::OpenAI::LLM.new,
  tts: StsBridge::Providers::OpenAI::TTS.new,
  barge_in_handler: StsBridge::BargeInHandler.new(session: session),
  options: { min_tts_words: 6, threaded: true }
)

# Только транскрибация (без LLM, без TTS)
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  stt: StsBridge::Providers::OpenAI::STT.new
)

# Только озвучка текста
orchestrator = StsBridge::Orchestrator.new(
  session: session,
  tts: StsBridge::Providers::OpenAI::TTS.new
)
```

**Автоопределение режимов:**

| STT | LLM | TTS | Режим |
|:---:|:---:|:---:|-------|
| ✓ | ✓ | ✓ | `voice_to_voice` |
| ✓ | ✓ | - | `voice_to_text` |
| ✓ | - | - | `transcribe_only` |
| - | ✓ | ✓ | `text_to_voice` |
| - | - | ✓ | `speak_only` |

**Методы:**

```ruby
orchestrator.mode              # Текущий режим
orchestrator.process_audio(chunk)  # Отправить аудио (требует STT)
orchestrator.finalize_speech       # Завершить запись (требует STT)
orchestrator.speak(text)           # Озвучить текст (требует TTS)
orchestrator.generate(prompt)      # Сгенерировать из текста (требует LLM)
orchestrator.barge_in!             # Прервать текущую операцию
orchestrator.cancel_all!           # Отменить все провайдеры
```

### BargeInHandler (Обработчик прерываний)

Обрабатывает прерывания, когда пользователь говорит во время ответа ИИ.

```ruby
handler = StsBridge::BargeInHandler.new(
  session: session,
  on_interrupt: ->(partial_response) {
    puts "Прервано! Было сказано: #{partial_response}"
  }
)

handler.can_interrupt?      # Можно ли прервать
handler.interrupt!          # Выполнить прерывание
handler.interrupted?        # Было ли прерывание
handler.build_context_message  # Контекст для LLM о прерывании
```

## События

События, отправляемые через broadcaster:

| Событие | Payload | Описание |
|---------|---------|----------|
| `session_ready` | `{ session_id, state, language, mode }` | Сессия инициализирована |
| `state` | `{ state }` | Состояние изменилось |
| `transcript_partial` | `{ text }` | Частичная транскрибация |
| `user_message` | `{ text }` | Финальное сообщение пользователя |
| `assistant_message` | `{ text }` | Ответ ИИ |
| `audio_chunk` | `binary` | Аудио для воспроизведения |
| `generation_stopped` | `{ interrupted, partial_response }` | Произошло прерывание |
| `error` | `{ message }` | Ошибка |

## Своё хранилище

Замена InMemoryStore на Redis:

```ruby
class RedisStore
  def initialize(redis = Redis.new)
    @redis = redis
  end

  def get(id)
    data = @redis.get("session:#{id}")
    Marshal.load(data) if data
  end

  def set(id, session)
    @redis.set("session:#{id}", Marshal.dump(session))
  end

  def delete(id)
    @redis.del("session:#{id}")
  end

  # ... остальные методы
end

# Использование
StsBridge::Session::Manager.use_store(RedisStore.new)
```
