# Установка

## Требования

- Ruby >= 3.1
- Rails >= 7.0
- OpenAI API ключ

## Шаг 1: Добавить gem в Gemfile

```ruby
gem 'sts_bridge', path: '../sts_bridge'
# или из git:
# gem 'sts_bridge', git: 'https://github.com/org/sts_bridge'
```

## Шаг 2: Запустить генератор

```bash
rails generate sts_bridge:install
```

Создаёт:
- `config/initializers/sts_bridge.rb` - конфигурация
- `app/channels/bridge_channel.rb` - ActionCable канал
- `app/frontend/sts_bridge/` - файлы фронтенда

## Шаг 3: Установить OpenAI API ключ

```bash
export OPENAI_API_KEY=your_key_here
```

## Шаг 4: Импортировать фронтенд

```javascript
// Vanilla JS
import { BridgeClient } from './sts_bridge/client'

// React
import { useBridge } from './sts_bridge/hooks'
```
