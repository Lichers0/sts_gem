# lib/sts_voice/session/state_machine.rb
module StsVoice
  module Session
    class StateMachine
      STATES = %i[idle listening processing speaking].freeze

      TRANSITIONS = {
        idle:       { voice_started: :listening },
        listening:  { end_of_speech: :processing, silence_timeout: :idle, error: :idle },
        processing: { first_audio: :speaking, barge_in: :listening, error: :idle },
        speaking:   { audio_ended: :idle, barge_in: :listening, error: :idle }
      }.freeze

      attr_reader :state, :session, :previous_state

      def initialize(session)
        @session = session
        @state = :idle
        @previous_state = nil
        @listeners = Hash.new { |h, k| h[k] = [] }
        @mutex = Mutex.new
      end

      def trigger(event)
        @mutex.synchronize do
          new_state = TRANSITIONS.dig(@state, event)
          return false unless new_state

          @previous_state = @state
          @state = new_state
          @session.touch!

          emit(:state_changed, @previous_state, @state)
          emit(event)

          true
        end
      end

      def on(event, &block)
        @listeners[event] << block
      end

      def off(event, &block)
        @listeners[event].delete(block)
      end

      def can?(event)
        TRANSITIONS.dig(@state, event).present?
      end

      def idle?
        @state == :idle
      end

      def listening?
        @state == :listening
      end

      def processing?
        @state == :processing
      end

      def speaking?
        @state == :speaking
      end

      def reset!
        @mutex.synchronize do
          @previous_state = @state
          @state = :idle
          emit(:reset)
        end
      end

      private

      def emit(event, *args)
        @listeners[event].each do |callback|
          callback.call(*args)
        rescue => e
          StsVoice.logger&.error("StateMachine callback error: #{e.message}")
        end
      end
    end
  end
end
