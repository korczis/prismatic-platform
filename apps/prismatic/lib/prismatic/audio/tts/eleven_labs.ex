defmodule Prismatic.Audio.TTS.ElevenLabs do
  @moduledoc """
  ElevenLabs Text-to-Speech adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual ElevenLabs TTS integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] ElevenLabs API integration
  - [ ] Voice cloning support
  - [ ] Streaming synthesis
  - [ ] Multi-lingual v2 model
  - [ ] Voice design studio integration

  ## Future Configuration

      config :prismatic, Prismatic.Audio.TTS.ElevenLabs,
        api_key: System.get_env("ELEVENLABS_API_KEY"),
        model_id: "eleven_multilingual_v2",
        stability: 0.5,
        similarity_boost: 0.75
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
    [:mp3, :opus, :wav, :pcm]
  end

  @impl true
  @spec supported_languages() :: term()
  def supported_languages do
    # ElevenLabs multilingual v2 supports 29 languages
    [
      "en",
      "cs",
      "de",
      "fr",
      "es",
      "it",
      "pl",
      "pt",
      "hi",
      "ar",
      "zh",
      "ja",
      "ko",
      "nl",
      "tr",
      "sv",
      "id",
      "fil",
      "uk",
      "el",
      "ms",
      "ro",
      "da",
      "bg",
      "sk",
      "hr",
      "fi",
      "ta",
      "vi"
    ]
  end
end
