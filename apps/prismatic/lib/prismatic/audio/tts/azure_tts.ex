defmodule Prismatic.Audio.TTS.AzureTTS do
  @moduledoc """
  Azure Cognitive Services Text-to-Speech adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual Azure TTS integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] Azure Speech SDK integration
  - [ ] Neural voice support
  - [ ] SSML markup support
  - [ ] Custom voice models
  - [ ] Streaming synthesis

  ## Future Configuration

      config :prismatic, Prismatic.Audio.TTS.AzureTTS,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "eastus",
        endpoint: "https://eastus.tts.speech.microsoft.com"
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  @impl true
  @spec synthesize(term(), term()) :: term()
  def synthesize(_text, _opts \\ []) do
    {:error, :not_implemented}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    :error
  end

  @impl true
  @spec list_voices(term()) :: list()
  def list_voices(_opts \\ []) do
    {:error, :not_implemented}
  end

  @impl true
  @spec supported_formats() :: term()
  def supported_formats do
    [:wav, :opus, :mp3, :ogg, :webm]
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
