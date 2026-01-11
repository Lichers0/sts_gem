# lib/sts_voice/session/state.rb
module StsVoice
  module Session
    class State
      attr_reader :id, :created_at
      attr_accessor :language, :voice, :metadata

      def initialize(id:, language: nil, voice: nil, metadata: {})
        @id = id
        @language = language || StsVoice.config.default_language
        @voice = voice || StsVoice.config.default_voice
        @metadata = metadata
        @messages = []
        @created_at = Time.current
        @last_activity_at = Time.current
        @state_machine = StateMachine.new(self)
      end

      def state_machine
        @state_machine
      end

      def current_state
        @state_machine.state
      end

      def messages
        @messages.dup.freeze
      end

      def add_message(role:, content:)
        @messages << {
          role: role.to_sym,
          content: content,
          timestamp: Time.current
        }
        touch!
        trim_messages_if_needed
      end

      def last_user_message
        @messages.reverse.find { |m| m[:role] == :user }
      end

      def last_assistant_message
        @messages.reverse.find { |m| m[:role] == :assistant }
      end

      def remove_last_user_message!
        idx = @messages.rindex { |m| m[:role] == :user }
        @messages.delete_at(idx) if idx
      end

      def clear_messages!
        @messages = []
      end

      def touch!
        @last_activity_at = Time.current
      end

      def idle_time
        Time.current - @last_activity_at
      end

      def expired?(ttl = 3600)
        idle_time > ttl
      end

      def to_h
        {
          id: @id,
          language: @language,
          voice: @voice,
          state: current_state,
          messages_count: @messages.size,
          created_at: @created_at,
          last_activity_at: @last_activity_at
        }
      end

      private

      def trim_messages_if_needed
        max_messages = StsVoice.config.max_context_messages || 20

        if @messages.size > max_messages
          @messages = @messages.last(max_messages)
        end
      end
    end
  end
end
