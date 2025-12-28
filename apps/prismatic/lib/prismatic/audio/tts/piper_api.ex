defmodule Prismatic.Audio.TTS.PiperAPI do
  @moduledoc """
  Piper TTS API adapter for text-to-speech.

  This adapter provides Piper REST API integration for voice synthesis.
  Currently marked as experimental - requires Piper API server configuration.

  ## Implementation Status

  - [ ] Piper REST API integration
  - [ ] Multiple voice model support
  - [ ] Fast synthesis for real-time applications
  - [ ] Quality/speed trade-off options
  - [ ] Multi-language support

  ## Future Configuration

      config :prismatic, Prismatic.Audio.TTS.PiperAPI,
        api_url: "http://localhost:5000",
        model: "en_US-lessac-medium",
        quality: "medium"
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  @impl true
  @spec synthesize(term(), term()) :: {:error, {:feature_disabled, atom(), String.t()}}
  def synthesize(_text, _opts \\ []) do
    {:error,
     {:feature_disabled, :piper_api,
      "Piper API requires server configuration. See docs/audio/piper-setup.md"}}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    :error
  end

  @impl true
  @spec list_voices(term()) :: {:error, {:feature_disabled, atom(), String.t()}}
  def list_voices(_opts \\ []) do
    {:error,
     {:feature_disabled, :piper_api,
      "Piper API requires server configuration. See docs/audio/piper-setup.md"}}
  end

  @impl true
  @spec supported_formats() :: term()
  def supported_formats do
    [:wav, :opus]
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
      "pt",
      "nl",
      "sv",
      "da",
      "fi",
      "no",
      "uk",
      "el"
    ]
  end
end
