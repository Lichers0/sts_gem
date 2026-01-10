# spec/lib/sts_voice/session/manager_spec.rb
require "rails_helper"

RSpec.describe StsVoice::Session::Manager do
  before { described_class.clear! }

  describe ".create" do
    it "creates session with generated id" do
      session = described_class.create

      expect(session).to be_a(StsVoice::Session::State)
      expect(session.id).to be_present
    end

    it "creates session with given id" do
      session = described_class.create(id: "custom-id")

      expect(session.id).to eq("custom-id")
    end

    it "stores session" do
      session = described_class.create(id: "test-1")

      expect(described_class.find("test-1")).to eq(session)
    end
  end

  describe ".find" do
    it "returns nil for unknown id" do
      expect(described_class.find("unknown")).to be_nil
    end

    it "returns stored session" do
      created = described_class.create(id: "test-2")

      expect(described_class.find("test-2")).to eq(created)
    end
  end

  describe ".find_or_create" do
    it "creates new session if not exists" do
      session = described_class.find_or_create("new-id", language: "en")

      expect(session.id).to eq("new-id")
      expect(session.language).to eq("en")
    end

    it "returns existing session" do
      existing = described_class.create(id: "existing", language: "ru")
      found = described_class.find_or_create("existing", language: "en")

      expect(found).to eq(existing)
      expect(found.language).to eq("ru") # Original language preserved
    end
  end

  describe ".remove" do
    it "removes session" do
      described_class.create(id: "to-remove")
      described_class.remove("to-remove")

      expect(described_class.find("to-remove")).to be_nil
    end
  end

  describe ".active_count" do
    it "returns count of active sessions" do
      described_class.create
      described_class.create

      expect(described_class.active_count).to eq(2)
    end
  end

  describe ".cleanup_expired!" do
    it "removes expired sessions" do
      described_class.create(id: "old")

      travel_to(2.hours.from_now) do
        described_class.cleanup_expired!(3600)
      end

      expect(described_class.find("old")).to be_nil
    end

    it "keeps fresh sessions" do
      session = described_class.create(id: "fresh")

      described_class.cleanup_expired!(3600)

      expect(described_class.find("fresh")).to eq(session)
    end
  end
end
