# lib/sts_voice/pipeline/barge_in_handler.rb
module StsVoice
  module Pipeline
    class BargeInHandler
      attr_reader :session, :orchestrator, :broadcaster, :interrupted_response

      def initialize(session:, orchestrator:, broadcaster:)
        @session = session
        @orchestrator = orchestrator
        @broadcaster = broadcaster
        @interrupted_response = nil
        @interrupt_position = 0

        setup_listeners
      end

      def can_interrupt?
        session.state_machine.can?(:barge_in)
      end

      def interrupt!
        return false unless can_interrupt?

        capture_interrupted_state
        orchestrator.cancel_all!
        session.state_machine.trigger(:barge_in)

        broadcaster.call(:generation_stopped, {
          interrupted: true,
          partial_response: @interrupted_response
        })

        true
      end

      def interrupted?
        @interrupted_response.present?
      end

      def clear_interrupted!
        @interrupted_response = nil
        @interrupt_position = 0
      end

      def build_context_message
        return nil unless interrupted?

        {
          role: :system,
          content: "[User interrupted previous response. " \
                   "Was said: \"#{@interrupted_response}\". " \
                   "Consider this in next response if relevant.]"
        }
      end

      private

      def setup_listeners
        session.state_machine.on(:state_changed) do |from, to|
          if from == :listening && to == :processing
            clear_interrupted!
          end
        end
      end

      def capture_interrupted_state
        @interrupted_response = orchestrator.current_response.dup
        @interrupt_position = @interrupted_response&.length || 0
      end
    end
  end
end
