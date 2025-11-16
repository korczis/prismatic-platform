defmodule Prismatic.Audio.STT.AzureSTT do
  @moduledoc """
  Azure Cognitive Services Speech-to-Text adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual Azure STT integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] Azure Speech SDK integration
  - [ ] Real-time transcription support
  - [ ] Speaker diarization
  - [ ] Custom model training support
  - [ ] Multi-language detection

  ## Future Configuration

      config :prismatic, Prismatic.Audio.STT.AzureSTT,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "eastus",
        endpoint: "https://eastus.api.cognitive.microsoft.com"
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  @impl true
  @spec transcribe(term(), term()) :: term()
  def transcribe(_audio, _opts \\ []) do
    {:error, :not_implemented}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    :error
  end

  @impl true
  @spec supported_formats() :: term()
  def supported_formats do
    [:wav, :opus, :webm, :mp3, :flac]
  end

  @impl true
  @spec supported_languages() :: term()
  def supported_languages do
    [
      "en",
      "cs",
      "de",
      "fr",
      "es",
      "it",
      "pl",
      "ru",
      "zh",
      "ja",
      "ko",
      "ar",
      "hi",
      "pt",
      "nl",
      "sv"
    ]
  end
end
