defmodule Prismatic.Audio.TTS.PiperLocal do
  @moduledoc """
  Local Piper TTS adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual local Piper integration will be implemented in a future sprint.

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
