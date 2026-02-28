defmodule Prismatic.Audio.TTS.PiperLocal do
  @moduledoc """
  Local Piper TTS adapter for text-to-speech.

  This adapter provides local Piper integration for voice synthesis.
  Currently marked as experimental - requires local Piper installation.

  ## Implementation Status

  - [ ] Local Piper binary integration
  - [ ] Voice model management
  - [ ] GPU acceleration support
  - [ ] Batch processing
  - [ ] Model caching and optimization

  ## Future Configuration

      config :prismatic, Prismatic.Audio.TTS.PiperLocal,
        piper_bin: "/usr/local/bin/piper",
        models_path: "/path/to/piper/models",
        model: "en_US-lessac-medium",
        use_gpu: false
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  @impl true
  @spec synthesize(term(), term()) :: {:error, {:feature_disabled, atom(), String.t()}}
  def synthesize(_text, _opts \\ []) do
    {:error,
     {:feature_disabled, :piper_local,
      "Piper TTS requires local Piper installation. See docs/audio/piper-setup.md"}}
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
     {:feature_disabled, :piper_local,
      "Piper TTS requires local Piper installation. See docs/audio/piper-setup.md"}}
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
