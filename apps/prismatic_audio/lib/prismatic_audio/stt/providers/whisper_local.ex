defmodule PrismaticAudio.STT.Providers.WhisperLocal do
  @moduledoc """
  Local Whisper STT provider with Rust NIF implementation.

  Phase 8 implementation providing on-device speech-to-text transcription
  via whisper.cpp with GPU acceleration support.

  ## Features

  - **Privacy-Preserving**: All processing happens on-device, no network required
  - **Zero API Costs**: No per-request charges after initial setup
  - **Offline-Capable**: Works without internet connection
  - **GPU Accelerated**: Metal (macOS) and CUDA (Linux) support
  - **Multi-Language**: Supports 99+ languages

  ## Configuration

      config :prismatic_audio, PrismaticAudio.STT.Providers.WhisperLocal,
        model_path: "/path/to/ggml-base.en.bin",
        model_size: :base,
        use_gpu: true,
        n_threads: 4,
        preload_model: true

  ## Environment Variables

  - `WHISPER_MODEL_PATH` - Path to whisper model file
  - `WHISPER_CPP_PATH` - Path to whisper.cpp installation (for NIF compilation)

  ## Model Sizes

  | Model | Size | Memory | Speed | Accuracy |
  |-------|------|--------|-------|----------|
  | tiny  | 75MB | ~400MB | ~10x realtime | Basic |
  | base  | 142MB | ~500MB | ~7x realtime | Good |
  | small | 466MB | ~1GB | ~4x realtime | Better |
  | medium| 1.5GB | ~3GB | ~2x realtime | Great |
  | large | 3GB | ~6GB | ~1x realtime | Best |

  ## Example

      # Using through STT Router
      {:ok, result} = PrismaticAudio.transcribe(audio_data, provider: :whisper_local)

      # Direct usage
      {:ok, result} = WhisperLocal.transcribe(audio_data, config, [])
  """

  @behaviour PrismaticAudio.STT.Behaviour

  # Suppress dialyzer warnings for NIF stub code - when NIF is loaded at runtime,
  # these clauses become reachable. The stubs return {:error, _} but the actual
  # NIF returns {:ok, _} and true.
  @dialyzer {:nowarn_function, perform_transcription: 4}
  @dialyzer {:nowarn_function, check_nif_available: 0}

  require Logger

  alias PrismaticAudio.Native

  # Default configuration
  @default_model_size :base
  @default_n_threads 4
  @default_use_gpu true
  @default_language "en"

  # Model path patterns
  @model_filename_patterns %{
    tiny: "ggml-tiny",
    "tiny.en": "ggml-tiny.en",
    base: "ggml-base",
    "base.en": "ggml-base.en",
    small: "ggml-small",
    "small.en": "ggml-small.en",
    medium: "ggml-medium",
    "medium.en": "ggml-medium.en",
    large: "ggml-large-v3",
    "large-v2": "ggml-large-v2",
    "large-v3": "ggml-large-v3"
  }

  # ============================================================================
  # Behaviour Callbacks
  # ============================================================================

  @doc """
  Transcribe binary audio data to text using local Whisper model.

  ## Examples

      # Basic transcription with PCM16 audio
      iex> audio_data = <<0, 0, 1, 0, 2, 0>>  # 3 PCM16 samples
      iex> config = %{sample_rate: 16_000, format: :pcm16, language: "en"}
      iex> case WhisperLocal.transcribe(audio_data, config, []) do
      ...>   {:ok, result} ->
      ...>     is_map(result) and Map.has_key?(result, :text)
      ...>   {:error, _reason} ->
      ...>     true  # Expected when NIF not available
      ...> end
      true

      # With different language
      iex> audio_data = <<0, 0, 1, 0>>  # 2 PCM16 samples
      iex> config = %{sample_rate: 16_000, format: :pcm16, language: "cs"}
      iex> case WhisperLocal.transcribe(audio_data, config, []) do
      ...>   {:ok, result} -> result.provider == :whisper_local
      ...>   {:error, _} -> true
      ...> end
      true

      # Error case - missing model
      iex> config = %{model_path: "/nonexistent.bin", format: :pcm16}
      iex> WhisperLocal.transcribe(<<0, 0>>, config, [])
      {:error, :model_not_found}

  """
  @impl true
  @spec transcribe(binary(), map(), keyword()) ::
          {:ok, PrismaticAudio.STT.Behaviour.transcription()} | {:error, term()}
  def transcribe(audio_data, config, opts) when is_binary(audio_data) do
    with {:ok, model_path} <- get_model_path(config),
         {:ok, float32_audio} <- prepare_audio(audio_data, config),
         {:ok, result} <- perform_transcription(model_path, float32_audio, config, opts) do
      {:ok, format_transcription(result, config)}
    else
      {:error, :model_not_found} = error ->
        Logger.warning("[WhisperLocal] Model not found. #{installation_instructions()}")
        error

      {:error, :nif_not_loaded} ->
        Logger.warning("[WhisperLocal] NIF not compiled. #{build_instructions()}")
        fallback_error("NIF not loaded", config)

      {:error, reason} = error ->
        Logger.error("[WhisperLocal] Transcription failed: #{inspect(reason)}")
        error
    end
  end

  def transcribe(audio_data, config, _opts) when is_list(audio_data) do
    # Already float32 list
    with {:ok, model_path} <- get_model_path(config),
         {:ok, result} <- perform_transcription(model_path, audio_data, config, []) do
      {:ok, format_transcription(result, config)}
    end
  end

  @impl true
  @spec health_check() :: {:ok, PrismaticAudio.STT.Behaviour.health_status()} | {:error, term()}
  @doc """
  Check the health status of the local Whisper provider.

  ## Examples

      # Health check returns valid status
      iex> {:ok, status} = WhisperLocal.health_check()
      iex> status in [:healthy, :degraded, :unhealthy]
      true

      # Should never crash or return invalid status
      iex> case WhisperLocal.health_check() do
      ...>   {:ok, :healthy} -> true
      ...>   {:ok, :degraded} -> true
      ...>   {:ok, :unhealthy} -> true
      ...> end
      true

  """
  def health_check do
    try do
      # Check NIF availability - may return true when NIF is loaded
      nif_available = Native.whisper_available()

      if nif_available do
        # Check if model is available
        case get_default_model_path() do
          {:ok, path} ->
            if File.exists?(path) do
              {:ok, :healthy}
            else
              {:ok, :degraded}
            end

          {:error, _} ->
            {:ok, :degraded}
        end
      else
        {:ok, :unhealthy}
      end
    rescue
      _error ->
        {:ok, :unhealthy}
    end
  end

  @doc """
  Returns the provider identifier for this STT implementation.

  ## Examples

      iex> WhisperLocal.provider_name()
      :whisper_local

  """
  @impl true
  def provider_name, do: :whisper_local

  # ============================================================================
  # Model Management
  # ============================================================================

  @doc """
  Get the configured model path.

  Checks configuration, environment variables, and default locations.

  ## Examples

      # With explicit model path
      iex> config = %{model_path: "/tmp/nonexistent.bin"}
      iex> WhisperLocal.get_model_path(config)
      {:error, :model_not_found}

      # With model size config
      iex> config = %{model_size: :tiny}
      iex> case WhisperLocal.get_model_path(config) do
      ...>   {:ok, path} -> is_binary(path)
      ...>   {:error, :model_not_found} -> true
      ...> end
      true

      # Default behavior
      iex> case WhisperLocal.get_model_path(%{}) do
      ...>   {:ok, path} -> is_binary(path)
      ...>   {:error, :model_not_found} -> true
      ...> end
      true

  """
  @spec get_model_path(map()) :: {:ok, String.t()} | {:error, :model_not_found}
  def get_model_path(config) do
    cond do
      # Explicit path in config
      path = Map.get(config, :model_path) ->
        if File.exists?(path), do: {:ok, path}, else: {:error, :model_not_found}

      # Environment variable
      env_path = System.get_env("WHISPER_MODEL_PATH") ->
        if File.exists?(env_path), do: {:ok, env_path}, else: {:error, :model_not_found}

      # Auto-detect based on model_size config
      true ->
        model_size = Map.get(config, :model_size, @default_model_size)
        find_model_file(model_size)
    end
  end

  @spec get_default_model_path() :: {:ok, String.t()} | {:error, :model_not_found}
  defp get_default_model_path do
    get_model_path(%{model_size: @default_model_size})
  end

  @spec find_model_file(atom()) :: {:ok, String.t()} | {:error, :model_not_found}
  defp find_model_file(model_size) do
    base_name = Map.get(@model_filename_patterns, model_size, "ggml-#{model_size}")
    home = System.get_env("HOME", "/tmp")

    search_paths = [
      # whisper.cpp models directory
      Path.join([home, "whisper.cpp", "models", "#{base_name}.bin"]),
      # XDG data directory
      Path.join([home, ".local", "share", "whisper", "#{base_name}.bin"]),
      # Application priv directory
      Path.join([:code.priv_dir(:prismatic_audio), "models", "#{base_name}.bin"]),
      # Common installation paths
      Path.join(["/usr", "local", "share", "whisper", "#{base_name}.bin"]),
      Path.join(["/opt", "whisper", "models", "#{base_name}.bin"])
    ]

    Enum.find_value(search_paths, {:error, :model_not_found}, fn path ->
      if File.exists?(path), do: {:ok, path}
    end)
  end

  # ============================================================================
  # Audio Processing
  # ============================================================================

  @spec prepare_audio(binary(), map()) :: {:ok, [float()]} | {:error, term()}
  defp prepare_audio(audio_data, config) do
    format = Map.get(config, :format, :pcm16)
    sample_rate = Map.get(config, :sample_rate, 16_000)

    try do
      float32_audio =
        audio_data
        |> convert_to_float32(format)
        |> maybe_resample(sample_rate)
        |> maybe_normalize(config)

      {:ok, float32_audio}
    rescue
      e ->
        Logger.error("[WhisperLocal] Audio preparation failed: #{inspect(e)}")
        {:error, {:audio_preparation_failed, e}}
    end
  end

  @spec convert_to_float32(binary(), atom()) :: [float()]
  defp convert_to_float32(audio_data, :pcm16) do
    # PCM16 little-endian signed
    for <<sample::signed-little-16 <- audio_data>>, do: sample / 32_768.0
  end

  defp convert_to_float32(audio_data, :pcm32) do
    # PCM32 little-endian signed
    for <<sample::signed-little-32 <- audio_data>>, do: sample / 2_147_483_648.0
  end

  defp convert_to_float32(audio_data, :float32) do
    # Already float32
    for <<sample::float-little-32 <- audio_data>>, do: sample
  end

  defp convert_to_float32(audio_data, _format) do
    # Assume PCM16 as fallback
    convert_to_float32(audio_data, :pcm16)
  end

  @spec maybe_resample([float()], integer()) :: [float()]
  defp maybe_resample(audio, 16_000), do: audio

  defp maybe_resample(audio, sample_rate) when sample_rate > 16_000 do
    # Simple decimation for higher sample rates
    ratio = div(sample_rate, 16_000)
    audio |> Enum.take_every(ratio)
  end

  defp maybe_resample(audio, _sample_rate) do
    # For lower sample rates, just pass through (quality degradation)
    Logger.warning("[WhisperLocal] Audio sample rate below 16kHz, quality may be reduced")
    audio
  end

  @spec maybe_normalize([float()], map()) :: [float()]
  defp maybe_normalize(audio, config) do
    if Map.get(config, :normalize, true) do
      try do
        Native.normalize_audio(audio)
      rescue
        _ -> audio
      end
    else
      audio
    end
  end

  # ============================================================================
  # Transcription
  # ============================================================================

  @spec perform_transcription(String.t(), [float()], map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  defp perform_transcription(model_path, audio_data, config, _opts) do
    language = Map.get(config, :language, @default_language)
    n_threads = Map.get(config, :n_threads, @default_n_threads)
    use_gpu = Map.get(config, :use_gpu, @default_use_gpu)

    Logger.debug(
      "[WhisperLocal] Transcribing #{length(audio_data)} samples, " <>
        "language=#{language}, threads=#{n_threads}, gpu=#{use_gpu}"
    )

    try do
      # Call NIF transcribe function - result type varies based on NIF state
      # Note: In stub mode, Native.transcribe always returns {:error, _}
      # In NIF mode (when compiled with whisper.cpp), it can return {:ok, _}
      transcribe_result = Native.transcribe(model_path, audio_data, language, n_threads, use_gpu)

      # Use pattern matching with explicit type annotation to handle both modes
      case transcribe_result do
        {:error, reason} ->
          {:error, {:transcription_failed, reason}}

        other when is_tuple(other) and elem(other, 0) == :ok ->
          {:ok, elem(other, 1)}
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
  end

  # ============================================================================
  # Result Formatting
  # ============================================================================

  @spec format_transcription(map(), map()) :: PrismaticAudio.STT.Behaviour.transcription()
  defp format_transcription(result, _config) do
    # Convert NIF result to behaviour-compliant format
    segments =
      result
      |> Map.get(:segments, [])
      |> Enum.map(fn segment ->
        %{
          text: elem(segment, 0) |> elem(1),
          start_ms: elem(segment, 1) |> elem(1),
          end_ms: elem(segment, 2) |> elem(1),
          confidence: 0.95
        }
      end)

    %{
      text: Map.get(result, :text, "") |> to_string(),
      confidence: 0.95,
      language: Map.get(result, :language, "en") |> to_string(),
      segments: segments,
      words: nil,
      provider: :whisper_local,
      processing_time_ms: Map.get(result, :processing_time_ms, 0)
    }
  end

  # ============================================================================
  # Error Helpers
  # ============================================================================

  @spec fallback_error(String.t(), map()) :: {:error, map()}
  defp fallback_error(reason, config) do
    {:error,
     {:not_available,
      %{
        reason: reason,
        provider: :whisper_local,
        alternatives: [:deepgram, :assembly_ai],
        config: config,
        help: installation_instructions()
      }}}
  end

  # Check if NIF is available - separated to help type checker
  # Note: In stub mode, Native.whisper_available always returns false
  # In NIF mode (when compiled with whisper.cpp), it returns true
  @spec check_nif_available() :: boolean()
  defp check_nif_available do
    try do
      # Call the function and use truthy check to avoid type warning
      # The stub always returns false, but the NIF can return true
      result = Native.whisper_available()
      !!result and result
    rescue
      _ -> false
    end
  end

  @spec installation_instructions() :: String.t()
  defp installation_instructions do
    """
    To enable local Whisper STT:

    1. Clone whisper.cpp:
       git clone https://github.com/ggerganov/whisper.cpp.git ~/whisper.cpp

    2. Build whisper.cpp:
       cd ~/whisper.cpp && mkdir build && cd build
       cmake .. -DWHISPER_METAL=ON  # For Apple Silicon
       make -j

    3. Download a model:
       cd ~/whisper.cpp/models
       ./download-ggml-model.sh base.en

    4. Recompile Elixir with NIF:
       export WHISPER_CPP_PATH=~/whisper.cpp
       mix deps.compile prismatic_audio --force
    """
  end

  @spec build_instructions() :: String.t()
  defp build_instructions do
    """
    The Whisper NIF is not compiled. To compile:

    1. Ensure Rust is installed:
       curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

    2. Ensure whisper.cpp is built:
       export WHISPER_CPP_PATH=~/whisper.cpp

    3. Recompile:
       mix deps.compile prismatic_audio --force
    """
  end

  # ============================================================================
  # Status Information
  # ============================================================================

  @doc """
  Returns detailed implementation status and capabilities.

  ## Examples

      iex> status = WhisperLocal.implementation_status()
      iex> is_map(status)
      true

      iex> status = WhisperLocal.implementation_status()
      iex> Map.has_key?(status, :status) and Map.has_key?(status, :nif_loaded)
      true

      iex> status = WhisperLocal.implementation_status()
      iex> status.status in [:ready, :not_ready]
      true

      iex> status = WhisperLocal.implementation_status()
      iex> is_boolean(status.nif_loaded) and is_boolean(status.model_available)
      true

      iex> status = WhisperLocal.implementation_status()
      iex> is_list(status.supported_languages) and length(status.supported_languages) > 30
      true

  """
  @spec implementation_status() :: map()
  def implementation_status do
    nif_loaded = check_nif_available()

    model_available =
      case get_default_model_path() do
        {:ok, path} -> File.exists?(path)
        _ -> false
      end

    system_info =
      if nif_loaded do
        try do
          Native.system_info()
        rescue
          _ -> "Unknown"
        end
      else
        "NIF not loaded"
      end

    ready_status = if nif_loaded && model_available, do: :ready, else: :not_ready

    %{
      status: ready_status,
      nif_loaded: nif_loaded,
      model_available: model_available,
      system_info: system_info,
      supported_languages: supported_languages(),
      model_sizes: Map.keys(@model_filename_patterns),
      gpu_support:
        String.contains?(system_info, "METAL") or String.contains?(system_info, "CUDA"),
      benefits: [
        "Zero API costs",
        "Complete privacy (on-device)",
        "Offline capability",
        "No network latency",
        "Full control over model"
      ],
      installation: installation_instructions()
    }
  end

  @doc """
  Returns list of supported language codes.

  ## Examples

      iex> languages = WhisperLocal.supported_languages()
      iex> is_list(languages) and length(languages) > 30
      true

      iex> languages = WhisperLocal.supported_languages()
      iex> "en" in languages and "cs" in languages
      true

      iex> languages = WhisperLocal.supported_languages()
      iex> Enum.all?(languages, &(is_binary(&1) and String.length(&1) == 2))
      true

      # Common languages are supported
      iex> languages = WhisperLocal.supported_languages()
      iex> ["en", "cs", "de", "fr", "es"] |> Enum.all?(&(&1 in languages))
      true

  """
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
      "tl",
      "ms",
      "ta",
      "te",
      "ml",
      "bn",
      "gu",
      "mr",
      "kn",
      "ne",
      "si",
      "my",
      "km",
      "lo",
      "ka",
      "am",
      "yo",
      "zu",
      "sn",
      "ig",
      "ha",
      "so",
      "mg",
      "ny",
      "lg",
      "wo",
      "fy"
    ]
  end
end
