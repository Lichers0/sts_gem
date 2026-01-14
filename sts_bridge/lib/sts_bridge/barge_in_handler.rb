# frozen_string_literal: true

module StsBridge
  class BargeInHandler
    attr_reader :session, :interrupted_response

    # @param session [StsBridge::Session::State] The session to handle barge-in for
    # @param on_interrupt [Proc, nil] Callback when interrupt occurs
    def initialize(session:, on_interrupt: nil)
      @session = session
      @on_interrupt = on_interrupt
      @interrupted_response = nil
      @interrupt_position = 0
      @orchestrator = nil

      setup_listeners
    end

    # Set orchestrator reference (called by Orchestrator after initialization)
    # @param orchestrator [StsBridge::Orchestrator]
    def orchestrator=(orchestrator)
      @orchestrator = orchestrator
    end

    # Check if current state allows interruption
    # @return [Boolean]
    def can_interrupt?
      return false unless @session.state_machine

      @session.state_machine.can?(:barge_in)
    end

    # Execute interrupt
    # @param broadcaster [Proc, nil] Optional broadcaster to notify
    # @return [Boolean] true if interrupt was successful
    def interrupt!(broadcaster: nil)
      return false unless can_interrupt?

      capture_interrupted_state

      @orchestrator&.cancel_all!
      @session.state_machine.trigger(:barge_in)

      if broadcaster
        broadcaster.call(:generation_stopped, {
          interrupted: true,
          partial_response: @interrupted_response
        })
      end

      @on_interrupt&.call(@interrupted_response)

      true
    end

    # Check if there was an interrupted response
    # @return [Boolean]
    def interrupted?
      !@interrupted_response.nil? && !@interrupted_response.empty?
    end

    # Clear interrupted state
    def clear_interrupted!
      @interrupted_response = nil
      @interrupt_position = 0
    end

    # Build context message for LLM about interrupted response
    # @return [Hash, nil] Message hash or nil if no interrupted response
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
      return unless @session.state_machine

      @session.state_machine.on(:state_changed) do |from, to|
        if from == :listening && to == :processing
          clear_interrupted!
        end
      end
    end

    def capture_interrupted_state
      @interrupted_response = @orchestrator&.current_response&.dup
      @interrupt_position = @interrupted_response&.length || 0
    end
  end
end
