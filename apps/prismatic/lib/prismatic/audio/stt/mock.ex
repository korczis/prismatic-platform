defmodule Prismatic.Audio.STT.Mock do
  @moduledoc """
  Mock Speech-to-Text adapter for testing and Phase 1 development.

  This adapter simulates STT processing with configurable delays and
  returns mock transcripts for testing Voice I/O workflows without
  requiring real STT engines.

  ## Configuration

      config :prismatic, Prismatic.Audio.STT.Mock,
        delay_ms: 500,  # Simulated processing delay
        confidence: 0.95,  # Default confidence score
        language: "en"  # Default language

  ## Features

  - Configurable processing delay (default: 500ms)
  - Deterministic mock transcripts for testing
  - Word-level timestamps (optional)
  - Segment support (optional)
  - Simulates confidence scores

  ## Example

      audio = %{
        data: <<binary_data>>,
        format: :webm,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 3000
      }

      {:ok, transcript} = STT.Mock.transcribe(audio, timestamps: true)
      # => %{
      #   text: "Mock transcript: This is a simulated transcription for testing purposes.",
      #   confidence: 0.95,
      #   language: "en",
      #   words: [...],
      #   segments: nil
      # }
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  require Logger

  @default_config [
    delay_ms: 500,
    confidence: 0.95,
    language: "en"
  ]

  @impl true
  def transcribe(audio, opts \\ []) do
    config = get_config()
    delay_ms = Keyword.get(opts, :delay_ms, config[:delay_ms])

    # TODO(PLAT-2112): Replace Process.sleep with receive/after for interruptible simulation
    # Priority: low
    # Effort: 1h
    # Context: Mock STT adapter uses blocking sleep to simulate transcription delay
    # Impact: Blocks test processes during audio transcription simulation
    # Alternative: Use receive do; after delay_ms -> :ok; end for interruptible delay
    # Simulate processing delay
    Process.sleep(delay_ms)

    # Generate mock transcript
    text = generate_mock_transcript(audio, opts)
    confidence = Keyword.get(opts, :confidence, config[:confidence])
    language = Keyword.get(opts, :language, config[:language])

    # Generate word-level timestamps if requested
    words =
      if Keyword.get(opts, :timestamps, false) do
        generate_word_timestamps(text)
      else
        nil
      end

    # Generate segments if requested
    segments =
      if Keyword.get(opts, :segments, false) do
        generate_segments(text)
      else
        nil
      end

    transcript = %{
      text: text,
      confidence: confidence,
      language: language,
      words: words,
      segments: segments
    }

    Logger.debug("[STT.Mock] Generated transcript: #{inspect(text)}")

    {:ok, transcript}
  end

  @impl true
  def health_check do
    # Mock adapter is always healthy
    :ok
  end

  @impl true
  def supported_formats do
    # Support all common formats for testing
    [:webm, :opus, :wav, :mp3, :flac]
  end

  @impl true
  def supported_languages do
    # Support common languages for testing
    ["en", "cs", "de", "fr", "es", "pl", "ru", "ja", "zh"]
  end

  # Private helpers

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
  end

  defp generate_mock_transcript(audio, opts) do
    # Extract duration for context
    duration_ms = audio.duration_ms || estimate_duration(audio)

    # Check if custom text provided
    case Keyword.get(opts, :mock_text) do
      nil ->
        # Generate deterministic transcript based on audio metadata
        "Mock transcript: This is a simulated transcription for testing purposes. " <>
          "Audio duration: #{duration_ms}ms, format: #{audio.format}, " <>
          "sample rate: #{audio.sample_rate}Hz, channels: #{audio.channels}."

      custom_text ->
        custom_text
    end
  end

  defp estimate_duration(audio) do
    # Estimate duration from binary size and sample rate
    # Assuming 16-bit PCM: bytes = (sample_rate * channels * 2 * duration_seconds)
    byte_size = byte_size(audio.data)
    bytes_per_second = audio.sample_rate * audio.channels * 2
    round(byte_size / bytes_per_second * 1000)
  end

  defp generate_word_timestamps(text) do
    # Split text into words
    words = String.split(text, ~r/\s+/)

    # Generate realistic timestamps (250ms per word average)
    {word_timings, _last_end} =
      Enum.map_reduce(words, 0, fn word, start_ms ->
        # Variable word duration based on word length
        word_duration = max(100, String.length(word) * 80)
        end_ms = start_ms + word_duration

        timing = %{
          word: word,
          start_ms: start_ms,
          end_ms: end_ms,
          confidence: 0.90 + :rand.uniform() * 0.09
        }

        {timing, end_ms + 50}
      end)

    word_timings
  end

  defp generate_segments(text) do
    # Split by sentences
    sentences =
      text
      |> String.split(~r/[.!?]+/)
      |> Enum.reject(&(String.trim(&1) == ""))

    # Generate segment timestamps
    {segment_timings, _last_end} =
      Enum.map_reduce(sentences, 0, fn sentence, start_ms ->
        # Estimate segment duration from word count
        word_count = length(String.split(sentence, ~r/\s+/))
        segment_duration = word_count * 300

        end_ms = start_ms + segment_duration

        timing = %{
          text: String.trim(sentence),
          start_ms: start_ms,
          end_ms: end_ms,
          confidence: 0.92 + :rand.uniform() * 0.07
        }

        {timing, end_ms + 200}
      end)

    segment_timings
  end
end
