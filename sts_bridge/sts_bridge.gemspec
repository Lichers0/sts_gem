# frozen_string_literal: true

require_relative "lib/sts_bridge/version"

Gem::Specification.new do |spec|
  spec.name = "sts_bridge"
  spec.version = StsBridge::VERSION
  spec.authors = ["Denis"]
  spec.summary = "Voice-to-text and text-to-voice bridge for Rails"
  spec.description = "Pluggable voice processing pipelines with ActionCable integration"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.files = Dir.glob("{lib,generators}/**/*") + %w[README.md LICENSE.txt]
  spec.require_paths = ["lib"]

  spec.add_dependency "rails", ">= 7.0"
  spec.add_dependency "faraday", "~> 2.0"
  spec.add_dependency "faraday-multipart", "~> 1.0"
  spec.add_dependency "concurrent-ruby", "~> 1.2"

  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "webmock", "~> 3.18"
end
