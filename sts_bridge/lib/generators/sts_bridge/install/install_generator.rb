# frozen_string_literal: true

require "rails/generators"

module StsBridge
  module Generators
    class InstallGenerator < ::Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Install StsBridge configuration and files"

      def create_initializer
        template "initializer.rb.tt", "config/initializers/sts_bridge.rb"
      end

      def create_voice_channel
        template "voice_channel.rb.tt", "app/channels/voice_channel.rb"
      end

      def copy_frontend_files
        directory "frontend", "app/frontend/sts_bridge"
      end

      def show_post_install
        say "\n"
        say "StsBridge installed successfully!", :green
        say "\n"
        say "Next steps:"
        say "  1. Set OPENAI_API_KEY in your environment"
        say "  2. Import frontend hooks in your JavaScript:"
        say "     import { useVAD, useVoiceChannel, useAudioPlayer } from './sts_bridge/hooks'"
        say "  3. Connect to your VoiceChannel:"
        say "     const { sendAudio, endSpeech } = useVoiceChannel({ language: 'en' })"
        say "  4. Capture audio with VAD:"
        say "     const { startRecording } = useVAD({ onAudioChunk: sendAudio, onSpeechEnd: endSpeech })"
        say "\n"
      end
    end
  end
end
