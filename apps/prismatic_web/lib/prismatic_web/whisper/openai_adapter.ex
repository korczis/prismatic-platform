defmodule PrismaticWeb.Whisper.OpenAIAdapter do
  @moduledoc """
  OpenAI Whisper API adapter for speech-to-text transcription.

  Phase 1 implementation using OpenAI's Whisper API.
  Provides production-grade transcription with minimal infrastructure.

  ## Configuration

      config :prismatic_web, PrismaticWeb.Whisper.OpenAIAdapter,
        api_key: System.get_env("OPENAI_API_KEY"),
        model: "whisper-1",
        base_url: "https://api.openai.com/v1/audio/transcriptions"

  ## Usage

      {:ok, result} = OpenAIAdapter.transcribe(audio_data,
        language: "en",
        response_format: "verbose_json"
      )
  """

  require Logger

  @base_url "https://api.openai.com/v1/audio/transcriptions"
  @model "whisper-1"

  @doc """
  Transcribe audio data using OpenAI Whisper API.

  ## Options

    * `:language` - Language code (e.g., "en", "es", "fr")
    * `:response_format` - "json" | "verbose_json" | "text" | "srt" | "vtt"
    * `:temperature` - Sampling temperature (0.0 to 1.0)
    * `:prompt` - Optional text to guide the model's style

  ## Returns

    * `{:ok, result}` - Successful transcription
    * `{:error, reason}` - Transcription failed
  """
  @spec transcribe(term(), term()) :: term()
  def transcribe(audio_data, opts \\ []) do
    language = Keyword.get(opts, :language)
    response_format = Keyword.get(opts, :response_format, "verbose_json")
    temperature = Keyword.get(opts, :temperature, 0.2)
    prompt = Keyword.get(opts, :prompt)

    Logger.debug("[OpenAIAdapter] Transcribing audio",
      size: byte_size(audio_data),
      language: language,
      format: response_format
    )

    multipart =
      [
        {:file, audio_data, {"audio.wav", [name: "file", filename: "audio.wav"]}},
        {:model, @model},
        {:response_format, response_format},
        {:temperature, to_string(temperature)}
      ]
      |> maybe_add_field(:language, language)
      |> maybe_add_field(:prompt, prompt)

    case Req.post(base_url(),
           multipart: multipart,
           headers: [{"Authorization", "Bearer #{api_key()}"}],
           receive_timeout: 30_000
         ) do
      {:ok, %{status: 200, body: body}} ->
        Logger.info("[OpenAIAdapter] Transcription successful",
          text_length: String.length(Map.get(body, "text") || "")
        )

        {:ok, parse_response(body, response_format)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[OpenAIAdapter] Transcription failed",
          status: status,
          error: inspect(body)
        )

        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("[OpenAIAdapter] Request failed", reason: inspect(reason))
        {:error, reason}
    end
  end

  @doc """
  Check if the adapter is configured and ready.
  """
  def ready? do
    api_key() != nil
  end

  # Private Functions

  defp parse_response(body, "verbose_json") do
    %{
      text: Map.get(body, "text"),
      language: Map.get(body, "language"),
      duration: Map.get(body, "duration"),
      segments: parse_segments(Map.get(body, "segments")),
      confidence: calculate_confidence(Map.get(body, "segments"))
    }
  end

  defp parse_response(body, _format) do
    %{
      text: Map.get(body, "text") || body,
      language: Map.get(body, "language"),
      duration: Map.get(body, "duration"),
      segments: [],
      confidence: 1.0
    }
  end

  defp parse_segments(nil), do: []

  defp parse_segments(segments) when is_list(segments) do
    Enum.map(segments, fn segment ->
      %{
        id: Map.get(segment, "id"),
        start: Map.get(segment, "start"),
        end: Map.get(segment, "end"),
        text: Map.get(segment, "text"),
        confidence: Map.get(segment, "no_speech_prob") && 1.0 - Map.get(segment, "no_speech_prob")
      }
    end)
  end

  defp calculate_confidence(nil), do: 1.0

  defp calculate_confidence(segments) when is_list(segments) and segments != [] do
    confidences =
      segments
      |> Enum.map(fn segment ->
        Map.get(segment, "no_speech_prob") && 1.0 - Map.get(segment, "no_speech_prob")
      end)
      |> Enum.reject(&is_nil/1)

    if confidences == [] do
      1.0
    else
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp calculate_confidence(_), do: 1.0

  defp maybe_add_field(multipart, _key, nil), do: multipart

  defp maybe_add_field(multipart, key, value) do
    multipart ++ [{key, value}]
  end

  defp api_key do
    Application.get_env(:prismatic_web, __MODULE__)[:api_key] ||
      System.get_env("OPENAI_API_KEY")
  end

  defp base_url do
    Application.get_env(:prismatic_web, __MODULE__)[:base_url] || @base_url
  end
end
