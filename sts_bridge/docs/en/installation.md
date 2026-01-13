# Installation

## Requirements

- Ruby >= 3.1
- Rails >= 7.0
- OpenAI API key

## Step 1: Add gem to Gemfile

```ruby
gem 'sts_bridge', path: '../sts_bridge'
# or from git:
# gem 'sts_bridge', git: 'https://github.com/org/sts_bridge'
```

## Step 2: Run generator

```bash
rails generate sts_bridge:install
```

This creates:
- `config/initializers/sts_bridge.rb` - configuration
- `app/channels/bridge_channel.rb` - ActionCable channel
- `app/frontend/sts_bridge/` - frontend files

## Step 3: Set OpenAI API key

```bash
export OPENAI_API_KEY=your_key_here
```

## Step 4: Import frontend

```javascript
// Vanilla JS
import { BridgeClient } from './sts_bridge/client'

// React
import { useBridge } from './sts_bridge/hooks'
```
