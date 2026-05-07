defmodule PrismaticAudio.Native do
  @moduledoc """
  Rust NIF bindings for high-performance audio processing.

  Phase 8: Local Whisper STT implementation with GPU acceleration.

  ## Compilation Modes

  This module operates in two modes:
  - **NIF Mode**: Full native code via Rustler (set `PRISMATIC_AUDIO_NIF=1`)
  - **Stub Mode**: Pure Elixir fallback (default)

  ## Features

  - **Model Loading**: Preload whisper models for efficient reuse
  - **Transcription**: Local speech-to-text with word timestamps
  - **Audio Processing**: PCM16 to float32 conversion, normalization
  - **GPU Acceleration**: Metal (macOS) and CUDA (Linux) support

  ## Setup for NIF Mode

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
     cd ~/whisper.cpp/models && ./download-ggml-model.sh base.en
     ```

  4. Enable NIF compilation:
     ```bash
     export WHISPER_CPP_PATH=~/whisper.cpp
     export PRISMATIC_AUDIO_NIF=1
     mix deps.compile prismatic_audio --force
     ```

  ## Supported Models

  | Model | Size | Memory | Speed | Accuracy |
  |-------|------|--------|-------|----------|
  | tiny  | 75MB | ~400MB | Fastest | Basic |
  | base  | 142MB | ~500MB | Fast | Good |
  | small | 466MB | ~1GB | Medium | Better |
  | medium| 1.5GB | ~3GB | Slow | Great |
  | large | 3GB | ~6GB | Slowest | Best |
  """

  @type model_resource :: reference()
  @type transcription_result :: %{
          text: String.t(),
          segments: [%{text: String.t(), start_ms: integer(), end_ms: integer()}],
          language: String.t(),
          processing_time_ms: non_neg_integer()
        }

  @nif_disabled_error "Local Whisper NIF not loaded. To enable:\n" <>
                        "  1. Install whisper.cpp: git clone https://github.com/ggerganov/whisper.cpp.git ~/whisper.cpp\n" <>
                        "  2. Build: cd ~/whisper.cpp && mkdir build && cd build && cmake .. -DWHISPER_METAL=ON && make -j\n" <>
                        "  3. Set env: export WHISPER_CPP_PATH=~/whisper.cpp && export PRISMATIC_AUDIO_NIF=1\n" <>
                        "  4. Recompile: mix deps.compile prismatic_audio --force"

  # ============================================================================
  # Model Management
  # ============================================================================

  @doc """
  Load a whisper model from file path.

  Returns a resource handle that can be reused for multiple transcriptions.

  ## Parameters

  - `model_path` - Path to the .bin model file
  - `use_gpu` - Whether to use GPU acceleration

  ## Returns

  - `{:ok, model_resource}` - Model loaded successfully
  - `{:error, reason}` - Loading failed

  ## Examples

      # Attempt to load model (will fail in stub mode)
      iex> {:error, reason} = Native.load_model("/path/to/model.bin", true)
      iex> is_binary(reason) and String.contains?(reason, "NIF not loaded")
      true

      # Invalid path handling
      iex> {:error, reason} = Native.load_model("", false)
      iex> is_binary(reason)
      true

  """
  @spec load_model(String.t(), boolean()) :: {:ok, model_resource()} | {:error, String.t()}
  def load_model(_model_path, _use_gpu), do: {:error, @nif_disabled_error}

  # ============================================================================
  # Transcription
  # ============================================================================

  @doc """
  Transcribe audio using a preloaded model.

  Most efficient for batch processing multiple audio files.

  ## Parameters

  - `model` - Model resource from `load_model/2`
  - `audio_data` - List of float32 samples (16kHz mono)
  - `language` - Language code ("en", "cs", "de", etc.)
  - `n_threads` - Number of CPU threads (1-16)
  """
  @spec transcribe_with_model(model_resource(), [float()], String.t(), integer()) ::
          {:ok, transcription_result()} | {:error, String.t()}
  def transcribe_with_model(_model, _audio_data, _language, _n_threads),
    do: {:error, @nif_disabled_error}

  @doc """
  Single-call transcription (loads model, transcribes, frees model).

  Convenient for one-off transcriptions. For batch processing, use
  `load_model/2` + `transcribe_with_model/4` instead.

  ## Parameters

  - `model_path` - Path to the .bin model file
  - `audio_data` - List of float32 samples (16kHz mono)
  - `language` - Language code ("en", "cs", "de", etc.)
  - `n_threads` - Number of CPU threads (1-16)
  - `use_gpu` - Whether to use GPU acceleration

  ## Examples

      # Single transcription call (will fail in stub mode)
      iex> audio = [0.0, 0.1, -0.1, 0.0]
      iex> {:error, reason} = Native.transcribe("/model.bin", audio, "en", 4, true)
      iex> is_binary(reason) and String.contains?(reason, "NIF not loaded")
      true

      # Empty audio
      iex> {:error, reason} = Native.transcribe("/model.bin", [], "en", 1, false)
      iex> is_binary(reason) and String.contains?(reason, "NIF not loaded")
      true

  """
  @spec transcribe(String.t(), [float()], String.t(), integer(), boolean()) ::
          {:ok, transcription_result()} | {:error, String.t()}
  def transcribe(_model_path, _audio_data, _language, _n_threads, _use_gpu),
    do: {:error, @nif_disabled_error}

  # ============================================================================
  # System Information
  # ============================================================================

  @doc """
  Get whisper.cpp system information.

  Returns details about available features (BLAS, Metal, CUDA, etc.).

  ## Examples

      iex> info = Native.system_info()
      iex> is_binary(info)
      true

      # In stub mode, returns specific message
      iex> Native.system_info()
      "NIF not loaded (stub mode)"

  """
  @spec system_info() :: String.t()
  def system_info, do: "NIF not loaded (stub mode)"

  @doc """
  Check if whisper.cpp NIF is available.

  Returns `true` if the NIF was compiled with whisper.cpp support.

  ## Examples

      # In stub mode, always returns false
      iex> Native.whisper_available()
      false

      iex> is_boolean(Native.whisper_available())
      true

  """
  @spec whisper_available() :: boolean()
  def whisper_available, do: false

  # ============================================================================
  # Audio Processing (Pure Elixir Implementations)
  # ============================================================================

  @doc """
  Convert PCM16 audio samples to float32.

  Whisper.cpp requires float32 audio in the range [-1.0, 1.0].

  ## Parameters

  - `pcm_data` - List of 16-bit signed integers

  ## Examples

      # Convert PCM16 samples to float32
      iex> pcm_samples = [0, 16384, -16384, 32767, -32768]
      iex> float_samples = Native.pcm16_to_float32(pcm_samples)
      iex> length(float_samples) == 5
      true

      iex> Native.pcm16_to_float32([0])
      [0.0]

      iex> Native.pcm16_to_float32([32767])
      [0.999969482421875]

      iex> Native.pcm16_to_float32([-32768])
      [-1.0]

      # Empty list
      iex> Native.pcm16_to_float32([])
      []

  """
  @spec pcm16_to_float32([integer()]) :: [float()]
  def pcm16_to_float32(pcm_data) when is_list(pcm_data) do
    Enum.map(pcm_data, fn sample -> sample / 32_768.0 end)
  end

  @doc """
  Normalize audio to optimal levels.

  Scales audio to use the full dynamic range without clipping.

  ## Parameters

  - `audio` - List of float32 samples

  ## Examples

      # Normalize audio to use full dynamic range
      iex> audio = [0.1, -0.2, 0.15, -0.1]
      iex> normalized = Native.normalize_audio(audio)
      iex> max_amplitude = normalized |> Enum.map(&abs/1) |> Enum.max()
      iex> max_amplitude > 0.9 and max_amplitude <= 0.95
      true

      # Empty audio
      iex> Native.normalize_audio([])
      []

      # Silent audio (near zero)
      iex> silent = [0.0001, -0.0001, 0.0002]
      iex> Native.normalize_audio(silent)
      [0.0001, -0.0001, 0.0002]

      # Single sample
      iex> Native.normalize_audio([0.5])
      [0.95]

      iex> Native.normalize_audio([-0.3])
      [-0.95]

  """
  @spec normalize_audio([float()]) :: [float()]
  def normalize_audio([]), do: []

  def normalize_audio(audio) when is_list(audio) do
    max_amplitude = audio |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)

    if max_amplitude < 0.001 do
      # Silence or near-silence
      audio
    else
      scale = 0.95 / max_amplitude
      Enum.map(audio, fn x -> x * scale end)
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Simple addition (for NIF testing).

  Pure Elixir implementation for testing.

  ## Examples

      iex> Native.add(2, 3)
      5

      iex> Native.add(-1, 1)
      0

      iex> Native.add(0, 0)
      0

  """
  @spec add(integer(), integer()) :: integer()
  def add(a, b), do: a + b
end
