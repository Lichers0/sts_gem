require "sts_voice"

StsVoice.configure do |config|
  config.openai_api_key = Rails.application.credentials.dig(:openai, :api_key) || ENV["OPENAI_API_KEY"]
  config.default_language = "ru"
  config.system_prompt = <<~PROMPT
    You are a voice assistant. Keep responses brief and conversational.
  PROMPT
end
