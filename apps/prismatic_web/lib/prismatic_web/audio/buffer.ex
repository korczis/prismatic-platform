defmodule PrismaticWeb.Audio.Buffer do
  @moduledoc """
  Audio buffer for accumulating chunks before transcription.

  Manages audio data collection with automatic flushing based on:
  - Duration thresholds
  - Size thresholds
  - Voice activity detection (VAD)
  """

  defstruct chunks: [],
            duration_ms: 0,
            sample_rate: 16_000,
            started_at: nil,
            last_chunk_at: nil

  @type t :: %__MODULE__{
          chunks: [binary()],
          duration_ms: non_neg_integer(),
          sample_rate: pos_integer(),
          started_at: DateTime.t() | nil,
          last_chunk_at: DateTime.t() | nil
        }

  @min_duration_ms 1_000
  @max_duration_ms 30_000
  @silence_threshold_ms 2_000

  @doc """
  Create a new empty buffer.
  """
  @spec new(term()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      sample_rate: Keyword.get(opts, :sample_rate, 16_000)
    }
  end

  @doc """
  Append audio data to the buffer.

  Audio data should be raw PCM samples (list of integers or binary).
  """
  @spec append(term(), term(), term()) :: term()
  def append(%__MODULE__{} = buffer, audio_data, timestamp) when is_list(audio_data) do
    binary_data = :erlang.list_to_binary(for sample <- audio_data, do: <<sample::16-little>>)
    append(buffer, binary_data, timestamp)
  end

  @spec append(term(), term(), term()) :: term()
  def append(%__MODULE__{} = buffer, audio_data, _timestamp) when is_binary(audio_data) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    chunk_duration_ms = calculate_duration(audio_data, buffer.sample_rate)

    %{
      buffer
      | chunks: buffer.chunks ++ [audio_data],
        duration_ms: buffer.duration_ms + chunk_duration_ms,
        started_at: buffer.started_at || now,
        last_chunk_at: now
    }
  end

  @doc """
  Check if buffer is ready for transcription.

  Ready when:
  - Duration exceeds minimum threshold
  - Duration exceeds maximum threshold (force flush)
  - Silence detected (time since last chunk > threshold)
  """
  def ready?(%__MODULE__{duration_ms: duration}) when duration >= @max_duration_ms do
    true
  end

  def ready?(%__MODULE__{duration_ms: duration, last_chunk_at: last_chunk_at}) when duration >= @min_duration_ms do
    if last_chunk_at do
      silence_ms = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(last_chunk_at, :millisecond)
      silence_ms >= @silence_threshold_ms
    else
      false
    end
  end

  def ready?(_buffer), do: false

  @doc """
  Check if buffer has any data.
  """
  def has_data?(%__MODULE__{chunks: []}), do: false
  def has_data?(%__MODULE__{}), do: true

  @doc """
  Convert buffer to audio binary (WAV format).
  """
  @spec to_audio(t()) :: binary()
  def to_audio(%__MODULE__{chunks: chunks, sample_rate: sample_rate}) do
    pcm_data = IO.iodata_to_binary(chunks)
    create_wav(pcm_data, sample_rate)
  end

  @doc """
  Get buffer statistics.
  """
  @spec stats(term()) :: term()
  def stats(%__MODULE__{} = buffer) do
    %{
      chunk_count: length(buffer.chunks),
      duration_ms: buffer.duration_ms,
      duration_seconds: buffer.duration_ms / 1000,
      sample_rate: buffer.sample_rate,
      ready: ready?(buffer),
      started_at: buffer.started_at,
      last_chunk_at: buffer.last_chunk_at
    }
  end

  # Private Functions

  defp calculate_duration(audio_data, sample_rate) do
    # Each sample is 2 bytes (16-bit), mono channel
    sample_count = byte_size(audio_data) / 2
    round(sample_count / sample_rate * 1000)
  end

  defp create_wav(pcm_data, sample_rate) do
    num_channels = 1
    bits_per_sample = 16
    byte_rate = sample_rate * num_channels * bits_per_sample / 8
    block_align = num_channels * bits_per_sample / 8
    data_size = byte_size(pcm_data)

    # WAV file header
    <<
      # RIFF chunk
      "RIFF"::binary,
      # Chunk size (file size - 8)
      36 + data_size::32-little,
      "WAVE"::binary,
      # fmt sub-chunk
      "fmt "::binary,
      # Sub-chunk size (16 for PCM)
      16::32-little,
      # Audio format (1 = PCM)
      1::16-little,
      # Number of channels
      num_channels::16-little,
      # Sample rate
      sample_rate::32-little,
      # Byte rate
      round(byte_rate)::32-little,
      # Block align
      round(block_align)::16-little,
      # Bits per sample
      bits_per_sample::16-little,
      # data sub-chunk
      "data"::binary,
      # Data size
      data_size::32-little,
      # PCM data
      pcm_data::binary
    >>
  end
end
