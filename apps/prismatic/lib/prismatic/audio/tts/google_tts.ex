defmodule Prismatic.Audio.TTS.GoogleTTS do
  @moduledoc """
  Google Cloud Text-to-Speech adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual Google TTS integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] Google Cloud TTS API integration
  - [ ] WaveNet and Neural2 voice support
  - [ ] SSML markup support
  - [ ] Audio effects and tuning
  - [ ] Custom voice models

  ## Future Configuration

      config :prismatic, Prismatic.Audio.TTS.GoogleTTS,
        credentials: System.get_env("GOOGLE_APPLICATION_CREDENTIALS"),
        project_id: System.get_env("GOOGLE_CLOUD_PROJECT"),
        voice_type: "neural2"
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
    [:wav, :mp3, :ogg, :opus]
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
      "sv",
      "tr",
      "vi",
      "th",
      "id",
      "uk",
      "ro",
      "el",
      "he",
      "da",
      "fi",
      "no",
      "hu",
      "sk"
    ]
  end
end
