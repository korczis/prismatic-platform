defmodule Prismatic.Audio.STT.WhisperLocal do
  @moduledoc """
  Local Whisper model adapter for speech-to-text.

  This adapter provides local Whisper.cpp integration for transcription via
  Rust NIF bindings. Requires whisper.cpp installation and model download.

  ## Features

  - **Privacy-First**: All processing happens on-device
  - **Zero API Costs**: No per-request charges
  - **Offline-Capable**: Works without internet connection
  - **GPU Accelerated**: Metal (macOS) and CUDA (Linux) support
  - **Multi-Language**: 99+ languages supported

  ## Setup

  1. Clone whisper.cpp:
     ```bash
     git clone https://github.com/ggerganov/whisper.cpp.git ~/whisper.cpp
     ```

  2. Build whisper.cpp:
     ```bash
     cd ~/whisper.cpp && mkdir build && cd build
     cmake .. -DWHISPER_METAL=ON  # For Apple Silicon
     make -j
     ```

  3. Download a model:
     ```bash
     cd ~/whisper.cpp/models
     ./download-ggml-model.sh base.en
     ```

  4. Set environment:
     ```bash
     export WHISPER_CPP_PATH=~/whisper.cpp
     export WHISPER_MODEL_PATH=~/whisper.cpp/models/ggml-base.en.bin
     ```

  5. Recompile:
     ```bash
     mix deps.compile prismatic_audio --force
     ```

  ## Configuration

      config :prismatic, Prismatic.Audio.STT.WhisperLocal,
        model_path: System.get_env("WHISPER_MODEL_PATH"),
        model_size: :base,
        use_gpu: true,
        n_threads: 4

  ## Model Sizes

  | Model | Size | Memory | Speed | Accuracy |
  |-------|------|--------|-------|----------|
  | tiny  | 75MB | ~400MB | ~10x realtime | Basic |
  | base  | 142MB | ~500MB | ~7x realtime | Good |
  | small | 466MB | ~1GB | ~4x realtime | Better |
  | medium| 1.5GB | ~3GB | ~2x realtime | Great |
  | large | 3GB | ~6GB | ~1x realtime | Best |
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  require Logger

  # Default configuration
  @default_model_size :base
  @default_n_threads 4
  @default_use_gpu true

  # Model filename patterns
  @model_patterns %{
    tiny: "ggml-tiny",
    "tiny.en": "ggml-tiny.en",
    base: "ggml-base",
    "base.en": "ggml-base.en",
    small: "ggml-small",
    "small.en": "ggml-small.en",
    medium: "ggml-medium",
    large: "ggml-large-v3"
  }

  @impl true
  @spec transcribe(Prismatic.Audio.audio_binary(), keyword()) ::
          {:ok, Prismatic.Audio.transcript()} | {:error, term()}
  def transcribe(audio, opts \\ []) do
    with {:ok, config} <- build_config(opts),
         {:ok, model_path} <- get_model_path(config),
         {:ok, float32_audio} <- prepare_audio(audio),
         {:ok, result} <- perform_transcription(model_path, float32_audio, config) do
      {:ok, format_result(result)}
    else
      {:error, :not_configured} ->
        {:error,
         {:feature_disabled, :whisper_local,
          "Local Whisper transcription requires whisper.cpp installation. See docs/audio/whisper-setup.md"}}

      {:error, :model_not_found} ->
        {:error,
         {:feature_disabled, :whisper_local,
          "Whisper model not found. Download with: cd ~/whisper.cpp/models && ./download-ggml-model.sh base.en"}}

      {:error, :nif_not_loaded} ->
        {:error,
         {:feature_disabled, :whisper_local,
          "Whisper NIF not compiled. Set WHISPER_CPP_PATH and run: mix deps.compile prismatic_audio --force"}}

      {:error, reason} = error ->
        Logger.error("[WhisperLocal] Transcription failed: #{inspect(reason)}")
        error
    end
  end

  @impl true
  @spec health_check() :: :ok | :error
  def health_check do
    with {:ok, _config} <- build_config([]),
         {:ok, _path} <- get_model_path(%{model_size: @default_model_size}),
         true <- nif_available?() do
      :ok
    else
      _ -> :error
    end
  end

  @impl true
  @spec supported_formats() :: [Prismatic.Audio.audio_format()]
  def supported_formats do
    [:wav, :opus, :webm, :mp3, :flac, :m4a]
  end

  @impl true
  @spec supported_languages() :: [String.t()]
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

  # ============================================================================
  # Configuration
  # ============================================================================

  @spec build_config(keyword()) :: {:ok, map()} | {:error, :not_configured}
  defp build_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    model_path =
      Keyword.get(opts, :model_path) ||
        Keyword.get(app_config, :model_path) ||
        System.get_env("WHISPER_MODEL_PATH")

    model_size =
      Keyword.get(opts, :model_size) ||
        Keyword.get(app_config, :model_size, @default_model_size)

    use_gpu =
      Keyword.get(opts, :use_gpu) ||
        Keyword.get(app_config, :use_gpu, @default_use_gpu)

    n_threads =
      Keyword.get(opts, :n_threads) ||
        Keyword.get(app_config, :n_threads, @default_n_threads)

    language =
      Keyword.get(opts, :language) ||
        Keyword.get(app_config, :language, "en")

    {:ok,
     %{
       model_path: model_path,
       model_size: model_size,
       use_gpu: use_gpu,
       n_threads: n_threads,
       language: language
     }}
  end

  @spec get_model_path(map()) :: {:ok, String.t()} | {:error, :model_not_found}
  defp get_model_path(%{model_path: path}) when is_binary(path) and path != "" do
    if File.exists?(path) do
      {:ok, path}
    else
      {:error, :model_not_found}
    end
  end

  defp get_model_path(%{model_size: size}) do
    find_model_file(size)
  end

  defp get_model_path(_), do: {:error, :model_not_found}

  @spec find_model_file(atom()) :: {:ok, String.t()} | {:error, :model_not_found}
  defp find_model_file(model_size) do
    base_name = Map.get(@model_patterns, model_size, "ggml-#{model_size}")
    home = System.get_env("HOME", "/tmp")

    search_paths = [
      Path.join([home, "whisper.cpp", "models", "#{base_name}.bin"]),
      Path.join([home, ".local", "share", "whisper", "#{base_name}.bin"]),
      "/usr/local/share/whisper/#{base_name}.bin",
      "/opt/whisper/models/#{base_name}.bin"
    ]

    Enum.find_value(search_paths, {:error, :model_not_found}, fn path ->
      if File.exists?(path), do: {:ok, path}
    end)
  end

  # ============================================================================
  # Audio Processing
  # ============================================================================

  @spec prepare_audio(Prismatic.Audio.audio_binary()) :: {:ok, [float()]} | {:error, term()}
  defp prepare_audio(%{data: data, format: format, sample_rate: sample_rate}) do
    try do
      float32 =
        data
        |> convert_to_float32(format)
        |> maybe_resample(sample_rate)

      {:ok, float32}
    rescue
      e ->
        Logger.error("[WhisperLocal] Audio preparation failed: #{inspect(e)}")
        {:error, {:audio_error, e}}
    end
  end

  defp prepare_audio(data) when is_binary(data) do
    # Assume PCM16 16kHz mono
    float32 = for <<sample::signed-little-16 <- data>>, do: sample / 32_768.0
    {:ok, float32}
  end

  @spec convert_to_float32(binary(), atom()) :: [float()]
  defp convert_to_float32(data, :wav) do
    # WAV files are typically PCM16
    for <<sample::signed-little-16 <- data>>, do: sample / 32_768.0
  end

  defp convert_to_float32(data, _format) do
    # Default: assume PCM16
    for <<sample::signed-little-16 <- data>>, do: sample / 32_768.0
  end

  @spec maybe_resample([float()], integer()) :: [float()]
  defp maybe_resample(audio, 16_000), do: audio

  defp maybe_resample(audio, sample_rate) when sample_rate > 16_000 do
    ratio = div(sample_rate, 16_000)
    Enum.take_every(audio, ratio)
  end

  defp maybe_resample(audio, _), do: audio

  # ============================================================================
  # Transcription
  # ============================================================================

  @spec perform_transcription(String.t(), [float()], map()) ::
          {:ok, map()} | {:error, term()}
  defp perform_transcription(model_path, audio_data, config) do
    if nif_available?() do
      try do
        # Use PrismaticAudio.Native for actual transcription via runtime dispatch
        # to avoid compile-time warning when the NIF module is not available
        result =
          apply(PrismaticAudio.Native, :transcribe, [
            model_path,
            audio_data,
            config.language,
            config.n_threads,
            config.use_gpu
          ])

        case result do
          {:ok, data} -> {:ok, data}
          {:error, reason} -> {:error, {:transcription_failed, reason}}
        end
      rescue
        e in ErlangError ->
          if e.original == :nif_not_loaded do
            {:error, :nif_not_loaded}
          else
            {:error, {:nif_error, e}}
          end

        e ->
          {:error, {:unexpected_error, e}}
      end
    else
      {:error, :nif_not_loaded}
    end
  end

  @spec nif_available?() :: boolean()
  defp nif_available? do
    if Code.ensure_loaded?(PrismaticAudio.Native) and
         function_exported?(PrismaticAudio.Native, :whisper_available, 0) do
      try do
        apply(PrismaticAudio.Native, :whisper_available, [])
      rescue
        _ -> false
      end
    else
      false
    end
  end

  # ============================================================================
  # Result Formatting
  # ============================================================================

  @spec format_result(map()) :: Prismatic.Audio.transcript()
  defp format_result(result) do
    %{
      text: to_string(Map.get(result, :text, "")),
      confidence: 0.95,
      language: to_string(Map.get(result, :language, "en")),
      words: format_words(Map.get(result, :segments, [])),
      segments: nil
    }
  end

  @spec format_words([tuple()]) :: [Prismatic.Audio.word_timing()] | nil
  defp format_words([]), do: nil

  defp format_words(segments) when is_list(segments) do
    segments
    |> Enum.flat_map(fn segment ->
      # Each segment is a tuple of tuples from Rust
      text =
        case segment do
          {{"text", t}, _, _} -> t
          _ -> ""
        end

      start_ms =
        case segment do
          {_, {"start_ms", s}, _} -> s
          _ -> 0
        end

      end_ms =
        case segment do
          {_, _, {"end_ms", e}} -> e
          _ -> 0
        end

      # Split segment text into words for word-level timing
      words = String.split(text, ~r/\s+/, trim: true)
      word_count = length(words)

      if word_count > 0 do
        duration = end_ms - start_ms
        word_duration = div(duration, word_count)

        words
        |> Enum.with_index()
        |> Enum.map(fn {word, idx} ->
          %{
            word: word,
            start_ms: start_ms + idx * word_duration,
            end_ms: start_ms + (idx + 1) * word_duration,
            confidence: 0.95
          }
        end)
      else
        []
      end
    end)
  end

  defp format_words(_), do: nil
end
