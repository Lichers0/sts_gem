# lib/sts_voice/session/manager.rb
module StsVoice
  module Session
    class Manager
      class << self
        def store
          @store ||= InMemoryStore.new
        end

        def use_store(store_instance)
          @store = store_instance
        end

        def create(id: nil, **options)
          id ||= generate_id
          session = State.new(id: id, **options)
          store.set(id, session)
          session
        end

        def find(id)
          store.get(id)
        end

        def find_or_create(id, **options)
          find(id) || create(id: id, **options)
        end

        def remove(id)
          store.delete(id)
        end

        def exists?(id)
          store.exists?(id)
        end

        def active_count
          store.size
        end

        def cleanup_expired!(ttl = 3600)
          store.each do |id, session|
            remove(id) if session.expired?(ttl)
          end
        end

        def all
          store.all
        end

        def clear!
          store.clear!
        end

        private

        def generate_id
          SecureRandom.uuid
        end
      end
    end
  end
end
