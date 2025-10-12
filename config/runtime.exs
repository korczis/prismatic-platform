import Config

if config_env() == :prod do
  # Production configuration from environment variables
  config :prismatic_audio,
    deepgram_api_key: System.get_env("DEEPGRAM_API_KEY"),
    assemblyai_api_key: System.get_env("ASSEMBLYAI_API_KEY")
end
