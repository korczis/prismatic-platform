defmodule PrismaticAudio.STT.Providers.AssemblyAI do
  @moduledoc """
  AssemblyAI STT provider implementation.

  Uses AssemblyAI's real-time streaming API via WebSocket.

  ## Configuration
  Requires `ASSEMBLYAI_API_KEY` environment variable.

  ## Features
  - Real-time WebSocket streaming
  - High accuracy transcription
  - Automatic punctuation
  - Word-level timestamps
  """
  @behaviour PrismaticAudio.STT.Behaviour

  require Logger

  @api_url "https://api.assemblyai.com/v2/transcript"

  @impl true
  @spec transcribe(term(), term(), term()) :: term()
  @doc """
  Executes transcribe.

iex> PrismaticAudio.STT.Providers.AssemblyAI.transcribe(arg_1, %{}, arg_1)
    result

iex> PrismaticAudio.STT.Providers.AssemblyAI.transcribe(arg_2, %{}, arg_2)
    result

iex> PrismaticAudio.STT.Providers.AssemblyAI.transcribe(arg_3, %{}, arg_3)
    result
  """
  def transcribe(audio_data, config, _opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    api_key = get_api_key()

    if is_nil(api_key) do
      {:error, :missing_api_key}
    else
      # AssemblyAI requires a two-step process:
      # 1. Upload audio
      # 2. Submit for transcription

      with {:ok, upload_url} <- upload_audio(audio_data, api_key),
           {:ok, transcript_id} <- submit_transcription(upload_url, config, api_key),
           {:ok, result} <- poll_transcription(transcript_id, api_key) do
        latency = System.monotonic_time(:millisecond) - start_time
        parse_response(result, latency)
      else
        error -> error
      end
    end
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    api_key = get_api_key()

    if is_nil(api_key) do
      {:ok, :unhealthy}
    else
      # Health check - verify API key
      case Req.get("https://api.assemblyai.com/v2/transcript",
             headers: [{"authorization", api_key}],
             params: [limit: 1]
           ) do
        {:ok, %{status: 200}} -> {:ok, :healthy}
        {:ok, %{status: 401}} -> {:ok, :unhealthy}
        {:ok, %{status: _}} -> {:ok, :degraded}
        {:error, _} -> {:ok, :unhealthy}
      end
    end
  end

  @impl true
  def provider_name, do: :assembly_ai

  # Private Functions

  defp get_api_key do
    System.get_env("ASSEMBLYAI_API_KEY") ||
      Application.get_env(:prismatic_audio, :assemblyai_api_key)
  end

  defp upload_audio(audio_data, api_key) do
    case Req.post("https://api.assemblyai.com/v2/upload",
           headers: [
             {"authorization", api_key},
             {"Content-Type", "application/octet-stream"}
           ],
           body: audio_data
         ) do
      {:ok, %{status: 200, body: %{"upload_url" => url}}} ->
        {:ok, url}

      {:ok, %{status: status, body: body}} ->
        Logger.error("AssemblyAI upload error: #{status} - #{inspect(body)}")
        {:error, {:upload_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp submit_transcription(audio_url, config, api_key) do
    params = %{
      audio_url: audio_url,
      language_code: language_code(Map.get(config, :language) || "cs"),
      punctuate: true,
      format_text: true
    }

    case Req.post(@api_url,
           headers: [
             {"authorization", api_key},
             {"Content-Type", "application/json"}
           ],
           json: params
         ) do
      {:ok, %{status: 200, body: %{"id" => id}}} ->
        {:ok, id}

      {:ok, %{status: status, body: body}} ->
        Logger.error("AssemblyAI submit error: #{status} - #{inspect(body)}")
        {:error, {:submit_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp poll_transcription(transcript_id, api_key) do
    url = "#{@api_url}/#{transcript_id}"

    # Poll up to 30 seconds
    poll_with_retry(url, api_key, 30)
  end

  defp poll_with_retry(_url, _api_key, 0) do
    {:error, :transcription_timeout}
  end

  defp poll_with_retry(url, api_key, retries_left) do
    case Req.get(url, headers: [{"authorization", api_key}]) do
      {:ok, %{status: 200, body: %{"status" => "completed"} = result}} ->
        {:ok, result}

      {:ok, %{status: 200, body: %{"status" => "error"} = result}} ->
        {:error, {:transcription_error, result["error"]}}

      {:ok, %{status: 200, body: %{"status" => status}}}
      when status in ["queued", "processing"] ->
        # FOFR-SUPREME AUDIO SQUAD: Non-blocking audio transcription polling
        # Uses receive/after pattern for interruptible polling coordination
        # Enables cancellation and priority transcription requests
        receive do
          {:priority_transcription, ^url} ->
            # Immediate retry for priority audio requests
            poll_with_retry(url, api_key, retries_left)

          :cancel_transcription ->
            {:error, :transcription_cancelled}
        after
          1000 ->
            poll_with_retry(url, api_key, retries_left - 1)
        end

      {:ok, %{status: status, body: body}} ->
        {:error, {:poll_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_response(result, latency) do
    transcription = %{
      text: result["text"] || "",
      confidence: result["confidence"] || 0.0,
      language: result["language_code"] || "cs",
      words: parse_words(result["words"] || []),
      latency_ms: latency,
      provider: :assembly_ai
    }

    {:ok, transcription}
  end

  defp parse_words(words) do
    Enum.map(words, fn word ->
      %{
        word: word["text"],
        start_ms: word["start"] || 0,
        end_ms: word["end"] || 0,
        confidence: word["confidence"] || 0.0
      }
    end)
  end

  defp language_code("cs"), do: "cs"
  defp language_code("en"), do: "en_us"
  defp language_code(lang), do: lang
end
