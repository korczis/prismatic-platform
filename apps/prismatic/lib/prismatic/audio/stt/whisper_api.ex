defmodule Prismatic.Audio.STT.WhisperAPI do
  @moduledoc """
  OpenAI Whisper API adapter for Speech-to-Text transcription.

  Production-ready implementation using OpenAI's Whisper API for high-quality
  speech recognition with support for 99+ languages.

  ## Implementation Status

  - [x] OpenAI Whisper API integration
  - [x] Automatic language detection
  - [x] Verbose JSON response with segments
  - [x] Confidence score calculation
  - [x] Word-level timestamps (via segments)
  - [ ] Translation to English (future)

  ## Configuration

      config :prismatic, Prismatic.Audio.STT.WhisperAPI,
        api_key: System.get_env("OPENAI_API_KEY"),
        model: "whisper-1",
        endpoint: "https://api.openai.com/v1/audio/transcriptions"

  ## Usage

      audio = %{data: <<binary>>, format: :wav, sample_rate: 16000, channels: 1}
      {:ok, transcript} = WhisperAPI.transcribe(audio, language: "en")
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  require Logger

  @base_url "https://api.openai.com/v1/audio/transcriptions"
  @model "whisper-1"

  @impl true
  @spec transcribe(map(), keyword()) :: {:ok, map()} | {:error, atom() | tuple()}
  def transcribe(audio, opts \\ []) do
    case api_key() do
      nil ->
        Logger.warning("[WhisperAPI] No OPENAI_API_KEY configured")
        {:error, :adapter_unavailable}

      _key ->
        do_transcribe(audio, opts)
    end
  end

  defp do_transcribe(audio, opts) do
    language = Keyword.get(opts, :language)
    response_format = "verbose_json"
    temperature = Keyword.get(opts, :temperature, 0.2)

    # Determine file extension from audio format
    file_ext = audio_format_to_extension(audio.format)
    filename = "audio.#{file_ext}"

    Logger.debug("[WhisperAPI] Transcribing audio",
      size: byte_size(audio.data),
      language: language,
      format: audio.format
    )

    multipart =
      [
        {:file, audio.data, {"form-data", [name: "file", filename: filename]}},
        {"model", @model},
        {"response_format", response_format},
        {"temperature", to_string(temperature)}
      ]
      |> maybe_add_field("language", language)

    case Req.post(base_url(),
           form_multipart: multipart,
           headers: [{"Authorization", "Bearer #{api_key()}"}],
           receive_timeout: 30_000
         ) do
      {:ok, %{status: 200, body: body}} ->
        Logger.info("[WhisperAPI] Transcription successful",
          text_length: String.length(Map.get(body, "text") || "")
        )

        {:ok, parse_response(body)}

      {:ok, %{status: 401}} ->
        Logger.error("[WhisperAPI] Invalid API key")
        {:error, :invalid_config}

      {:ok, %{status: 429}} ->
        Logger.error("[WhisperAPI] Rate limit exceeded")
        {:error, :quota_exceeded}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[WhisperAPI] Transcription failed",
          status: status,
          error: inspect(body)
        )

        {:error, :transcription_failed}

      {:error, %Req.TransportError{reason: :timeout}} ->
        Logger.error("[WhisperAPI] Request timeout")
        {:error, :timeout}

      {:error, reason} ->
        Logger.error("[WhisperAPI] Request failed", reason: inspect(reason))
        {:error, :adapter_unavailable}
    end
  end

  @impl true
  @spec health_check() :: :ok | :error
  def health_check do
    case api_key() do
      nil -> :error
      _key -> :ok
    end
  end

  @impl true
  @spec supported_formats() :: [atom()]
  def supported_formats do
    [:webm, :wav, :opus, :mp3, :flac, :m4a, :mp4, :mpeg, :mpga, :oga, :ogg]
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

  # Private helpers

  defp parse_response(body) do
    segments = Map.get(body, "segments", [])

    %{
      text: Map.get(body, "text", ""),
      confidence: calculate_confidence(segments),
      language: Map.get(body, "language"),
      words: parse_word_timings(segments),
      segments: parse_segments(segments)
    }
  end

  defp parse_segments(nil), do: nil
  defp parse_segments([]), do: nil

  defp parse_segments(segments) when is_list(segments) do
    Enum.map(segments, fn segment ->
      %{
        text: Map.get(segment, "text", "") |> String.trim(),
        start_ms: round((Map.get(segment, "start", 0) || 0) * 1000),
        end_ms: round((Map.get(segment, "end", 0) || 0) * 1000),
        confidence: segment_confidence(segment)
      }
    end)
  end

  defp parse_word_timings(nil), do: nil
  defp parse_word_timings([]), do: nil

  defp parse_word_timings(segments) when is_list(segments) do
    # Extract words from segments with timing
    segments
    |> Enum.flat_map(fn segment ->
      words = Map.get(segment, "words", []) || []

      Enum.map(words, fn word ->
        %{
          word: Map.get(word, "word", ""),
          start_ms: round((Map.get(word, "start", 0) || 0) * 1000),
          end_ms: round((Map.get(word, "end", 0) || 0) * 1000),
          confidence: Map.get(word, "probability", 1.0) || 1.0
        }
      end)
    end)
    |> case do
      [] -> nil
      words -> words
    end
  end

  defp segment_confidence(segment) do
    # no_speech_prob is probability of no speech, so confidence = 1 - no_speech_prob
    case Map.get(segment, "no_speech_prob") do
      nil -> 1.0
      prob when is_number(prob) -> Float.round(1.0 - prob, 4)
      _ -> 1.0
    end
  end

  defp calculate_confidence(nil), do: 1.0
  defp calculate_confidence([]), do: 1.0

  defp calculate_confidence(segments) when is_list(segments) do
    confidences =
      segments
      |> Enum.map(&segment_confidence/1)
      |> Enum.reject(&is_nil/1)

    case confidences do
      [] -> 1.0
      confs -> Float.round(Enum.sum(confs) / length(confs), 4)
    end
  end

  defp audio_format_to_extension(:webm), do: "webm"
  defp audio_format_to_extension(:wav), do: "wav"
  defp audio_format_to_extension(:opus), do: "opus"
  defp audio_format_to_extension(:mp3), do: "mp3"
  defp audio_format_to_extension(:flac), do: "flac"
  defp audio_format_to_extension(:m4a), do: "m4a"
  defp audio_format_to_extension(:mp4), do: "mp4"
  defp audio_format_to_extension(:ogg), do: "ogg"
  defp audio_format_to_extension(_), do: "wav"

  defp maybe_add_field(multipart, _key, nil), do: multipart
  defp maybe_add_field(multipart, key, value), do: multipart ++ [{key, value}]

  defp api_key do
    Application.get_env(:prismatic, __MODULE__)[:api_key] ||
      System.get_env("OPENAI_API_KEY")
  end

  defp base_url do
    Application.get_env(:prismatic, __MODULE__)[:endpoint] || @base_url
  end
end
