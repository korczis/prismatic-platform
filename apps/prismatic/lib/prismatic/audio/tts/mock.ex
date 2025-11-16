defmodule Prismatic.Audio.TTS.Mock do
  @moduledoc """
  Mock Text-to-Speech adapter for testing and Phase 1 development.

  This adapter simulates TTS processing with configurable delays and
  returns mock audio data for testing Voice I/O workflows without
  requiring real TTS engines.

  ## Configuration

      config :prismatic, Prismatic.Audio.TTS.Mock,
        delay_ms: 300,  # Simulated processing delay
        sample_rate: 22_050,  # Output sample rate
        format: :wav  # Default output format

  ## Features

  - Configurable processing delay (default: 300ms)
  - Generates empty PCM audio of appropriate length
  - Supports streaming mode
  - Multiple voice IDs for testing
  - Configurable output format

  ## Example

      {:ok, audio} = TTS.Mock.synthesize("Hello world", voice: "en_US-mock-medium")
      # => %{
      #   data: <<silence_binary>>,
      #   format: :wav,
      #   sample_rate: 22_050,
      #   channels: 1,
      #   duration_ms: 1000
      # }

      # Streaming mode
      {:ok, stream} = TTS.Mock.synthesize("Long text...", streaming: true)
      for chunk <- stream, do: send_audio_chunk(chunk)
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  require Logger

  @default_config [
    delay_ms: 300,
    sample_rate: 22_050,
    format: :wav
  ]

  @mock_voices [
    %{
      voice_id: "en_US-mock-medium",
      language: "en-US",
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    },
    %{
      voice_id: "cs_CZ-mock-medium",
      language: "cs-CZ",
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    },
    %{
      voice_id: "de_DE-mock-medium",
      language: "de-DE",
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    },
    %{
      voice_id: "fr_FR-mock-medium",
      language: "fr-FR",
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    }
  ]

  @impl true
  def synthesize(text, opts \\ []) do
    config = get_config()
    delay_ms = Keyword.get(opts, :delay_ms, config[:delay_ms])
    streaming = Keyword.get(opts, :streaming, false)

    # TODO(PLAT-2111): Replace Process.sleep with receive/after for interruptible simulation
    # Priority: low
    # Effort: 1h
    # Context: Mock TTS adapter uses blocking sleep to simulate synthesis delay
    # Impact: Blocks test processes during audio generation simulation
    # Alternative: Use receive do; after delay_ms -> :ok; end for interruptible delay
    # Simulate processing delay
    unless streaming, do: Process.sleep(delay_ms)

    if streaming do
      synthesize_streaming(text, opts)
    else
      synthesize_complete(text, opts)
    end
  end

  @impl true
  def health_check do
    # Mock adapter is always healthy
    :ok
  end

  @impl true
  def list_voices(opts \\ []) do
    # Filter voices by language if provided
    case Keyword.get(opts, :language) do
      nil ->
        {:ok, @mock_voices}

      language ->
        filtered =
          Enum.filter(@mock_voices, fn voice ->
            String.starts_with?(voice.language, language)
          end)

        {:ok, filtered}
    end
  end

  @impl true
  def supported_formats do
    [:wav, :opus, :mp3, :flac]
  end

  @impl true
  def supported_languages do
    Enum.map(@mock_voices, fn voice ->
      voice.language |> String.split("-") |> hd()
    end)
    |> Enum.uniq()
  end

  # Private helpers

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
  end

  defp synthesize_complete(text, opts) do
    config = get_config()
    sample_rate = Keyword.get(opts, :sample_rate, config[:sample_rate])
    format = Keyword.get(opts, :format, config[:format])

    # Estimate duration: 200ms per word
    word_count = text |> String.split(~r/\s+/) |> length()
    duration_ms = max(500, word_count * 200)

    # Generate silent PCM audio of appropriate length
    sample_count = div(sample_rate * duration_ms, 1000)
    audio_data = generate_silence(sample_count, format)

    audio = %{
      data: audio_data,
      format: format,
      sample_rate: sample_rate,
      channels: 1,
      duration_ms: duration_ms
    }

    Logger.debug(
      "[TTS.Mock] Generated audio: #{duration_ms}ms, #{byte_size(audio_data)} bytes, format: #{format}"
    )

    {:ok, audio}
  end

  defp synthesize_streaming(text, opts) do
    config = get_config()
    sample_rate = Keyword.get(opts, :sample_rate, config[:sample_rate])
    format = Keyword.get(opts, :format, config[:format])
    _chunk_duration_ms = Keyword.get(opts, :chunk_duration_ms, 200)

    # Split text into chunks (words)
    words = String.split(text, ~r/\s+/)

    # Create stream of audio chunks
    stream =
      Stream.map(words, fn word ->
        # Estimate chunk duration from word length
        word_duration_ms = max(100, String.length(word) * 80)

        # Generate silence for this chunk
        sample_count = div(sample_rate * word_duration_ms, 1000)
        audio_data = generate_silence(sample_count, format)

        # TODO(PLAT-2111): Replace Process.sleep with receive/after for interruptible simulation
        # Priority: low
        # Effort: 1h
        # Context: Mock TTS streaming uses blocking sleep to simulate word-by-word synthesis
        # Impact: Blocks stream in test mode, prevents graceful interruption
        # Alternative: Use receive do; after delay -> :ok; end within Stream.map
        # Simulate streaming delay
        Process.sleep(div(word_duration_ms, 2))

        %{
          data: audio_data,
          format: format,
          sample_rate: sample_rate,
          channels: 1,
          duration_ms: word_duration_ms
        }
      end)

    Logger.debug("[TTS.Mock] Created streaming audio: #{length(words)} chunks")

    {:ok, stream}
  end

  defp generate_silence(sample_count, format) do
    case format do
      :wav ->
        # 16-bit PCM silence (zeros)
        <<0::size(sample_count * 16)>>

      :opus ->
        # Opus silence frame (simplified mock)
        <<0::size(div(sample_count, 10))>>

      :mp3 ->
        # MP3 silence (simplified mock)
        <<0::size(div(sample_count, 8))>>

      :flac ->
        # FLAC silence (simplified mock)
        <<0::size(sample_count * 16)>>

      _ ->
        # Default to 16-bit PCM
        <<0::size(sample_count * 16)>>
    end
  end
end
