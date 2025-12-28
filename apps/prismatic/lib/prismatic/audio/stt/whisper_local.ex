defmodule Prismatic.Audio.STT.WhisperLocal do
  @moduledoc """
  Local Whisper model adapter for speech-to-text.

  This adapter provides local Whisper.cpp integration for transcription.
  Currently marked as experimental - requires local Whisper installation.

  ## Implementation Status

  - [ ] Local Whisper.cpp integration
  - [ ] Multiple model sizes (tiny, base, small, medium, large)
  - [ ] GPU acceleration support (CUDA, Metal)
  - [ ] Batch processing for efficiency
  - [ ] Model caching and optimization

  ## Future Configuration

      config :prismatic, Prismatic.Audio.STT.WhisperLocal,
        model_path: "/path/to/whisper/models",
        model_size: "medium",
        device: "cuda",  # cuda, metal, or cpu
        quantization: "q4_0"
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  @impl true
  @spec transcribe(term(), term()) :: {:error, {:feature_disabled, atom(), String.t()}}
  def transcribe(_audio, _opts \\ []) do
    {:error,
     {:feature_disabled, :whisper_local,
      "Local Whisper transcription requires Whisper.cpp installation. See docs/audio/whisper-setup.md"}}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    :error
  end

  @impl true
  @spec supported_formats() :: term()
  def supported_formats do
    [:wav, :opus, :webm, :mp3, :flac, :m4a]
  end

  @impl true
  @spec supported_languages() :: term()
  def supported_languages do
    # Whisper supports 99 languages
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
      "sk",
      "sl",
      "hr",
      "bg",
      "lt",
      "lv",
      "et",
      "ca",
      "is",
      "af",
      "sw",
      "tl"
    ]
  end
end
