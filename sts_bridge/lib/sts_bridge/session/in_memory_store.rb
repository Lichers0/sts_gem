# frozen_string_literal: true

require "concurrent"

module StsBridge
  module Session
    class InMemoryStore
      def initialize
        @sessions = Concurrent::Map.new
      end

      def get(id)
        @sessions[id]
      end

      def set(id, session)
        @sessions[id] = session
      end

      def delete(id)
        @sessions.delete(id)
      end

      def exists?(id)
        @sessions.key?(id)
      end

      def size
        @sessions.size
      end

      def each(&block)
        @sessions.each(&block)
      end

      def all
        @sessions.values
      end

      def clear!
        @sessions.clear
      end
    end
  end
end
