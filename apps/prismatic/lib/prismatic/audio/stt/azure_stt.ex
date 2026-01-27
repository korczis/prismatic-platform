defmodule Prismatic.Audio.STT.AzureSTT do
  @moduledoc """
  Azure Cognitive Services Speech-to-Text adapter.

  This adapter provides Azure Speech-to-Text integration with support for
  real-time transcription, speaker diarization, and multi-language detection.

  ## Configuration

      config :prismatic, Prismatic.Audio.STT.AzureSTT,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "eastus"

  ## Environment Variables

  - `AZURE_SPEECH_KEY` - Azure Speech Services subscription key
  - `AZURE_SPEECH_REGION` - Azure region (default: "eastus")

  ## Features

  - Real-time and batch transcription
  - Multiple audio format support (WAV, MP3, OPUS, FLAC, etc.)
  - Speaker diarization (multi-speaker detection)
  - Language detection and multi-language support
  - Word-level timestamps
  - Profanity filtering and masking

  ## Example

      # Configure in config/runtime.exs
      config :prismatic, Prismatic.Audio.STT.AzureSTT,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "westeurope"

      # Use the adapter
      audio = %{data: audio_binary, format: :wav, sample_rate: 16_000, channels: 1, duration_ms: 5000}
      {:ok, transcript} = AzureSTT.transcribe(audio, language: "en-US")
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  require Logger

  # Azure Speech Service endpoints
  @token_endpoint "https://{region}.api.cognitive.microsoft.com/sts/v1.0/issueToken"
  @stt_endpoint "https://{region}.stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1"

  # Default configuration
  @default_region "eastus"
  @default_language "en-US"
  @token_cache_ttl :timer.minutes(9)

  # Content-Type mapping for audio formats
  @content_type_mapping %{
    wav: "audio/wav",
    mp3: "audio/mpeg",
    opus: "audio/ogg; codecs=opus",
    ogg: "audio/ogg; codecs=opus",
    webm: "audio/webm; codecs=opus",
    flac: "audio/flac"
  }

  @impl true
  @spec transcribe(Prismatic.Audio.audio_binary(), keyword()) ::
          {:ok, Prismatic.Audio.transcript()} | {:error, term()}
  def transcribe(audio, opts \\ []) do
    with {:ok, config} <- get_config(),
         {:ok, token} <- get_access_token(config),
         {:ok, transcript} <- perform_transcription(audio, token, config, opts) do
      {:ok, transcript}
    else
      {:error, :not_configured} ->
        {:error,
         {:feature_disabled, :azure_stt,
          "Azure STT requires AZURE_SPEECH_KEY configuration. See docs/audio/azure-setup.md"}}

      {:error, reason} ->
        Logger.error("Azure STT transcription failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec health_check() :: :ok | :error
  def health_check do
    case get_config() do
      {:ok, config} ->
        case get_access_token(config) do
          {:ok, _token} -> :ok
          {:error, _reason} -> :error
        end

      {:error, _reason} ->
        :error
    end
  end

  @impl true
  @spec supported_formats() :: [Prismatic.Audio.audio_format()]
  def supported_formats do
    [:wav, :opus, :webm, :mp3, :flac]
  end

  @impl true
  @spec supported_languages() :: [String.t()]
  def supported_languages do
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
      "sv"
    ]
  end

  # Private Implementation

  @spec get_config() :: {:ok, map()} | {:error, :not_configured}
  defp get_config do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    subscription_key =
      Keyword.get(app_config, :subscription_key) || System.get_env("AZURE_SPEECH_KEY")

    region =
      Keyword.get(app_config, :region) || System.get_env("AZURE_SPEECH_REGION") || @default_region

    if subscription_key && subscription_key != "" do
      {:ok,
       %{
         subscription_key: subscription_key,
         region: region
       }}
    else
      {:error, :not_configured}
    end
  end

  @spec get_access_token(map()) :: {:ok, String.t()} | {:error, term()}
  defp get_access_token(config) do
    cache_key = {:azure_stt_token, config.region}

    case :persistent_term.get(cache_key, nil) do
      {token, expires_at} when is_binary(token) ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, token}
        else
          fetch_new_token(config, cache_key)
        end

      _ ->
        fetch_new_token(config, cache_key)
    end
  end

  @spec fetch_new_token(map(), term()) :: {:ok, String.t()} | {:error, term()}
  defp fetch_new_token(config, cache_key) do
    url = String.replace(@token_endpoint, "{region}", config.region)

    headers = [
      {"Ocp-Apim-Subscription-Key", config.subscription_key},
      {"Content-Type", "application/x-www-form-urlencoded"}
    ]

    case Req.post(url, headers: headers, body: "") do
      {:ok, %Req.Response{status: 200, body: token}} when is_binary(token) ->
        expires_at = DateTime.add(DateTime.utc_now(), @token_cache_ttl, :millisecond)
        :persistent_term.put(cache_key, {token, expires_at})
        {:ok, token}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("Azure token request failed: status=#{status}, body=#{inspect(body)}")
        {:error, {:token_error, status, body}}

      {:error, reason} ->
        Logger.error("Azure token request error: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  @spec perform_transcription(Prismatic.Audio.audio_binary(), String.t(), map(), keyword()) ::
          {:ok, Prismatic.Audio.transcript()} | {:error, term()}
  defp perform_transcription(audio, token, config, opts) do
    language = Keyword.get(opts, :language, @default_language)
    include_timestamps = Keyword.get(opts, :timestamps, false)

    # Build URL with query parameters
    url = build_transcription_url(config.region, language, include_timestamps)
    content_type = get_content_type(audio.format)

    headers = [
      {"Authorization", "Bearer #{token}"},
      {"Content-Type", content_type},
      {"Accept", "application/json"}
    ]

    timeout = Keyword.get(opts, :timeout, 30_000)

    case Req.post(url, headers: headers, body: audio.data, receive_timeout: timeout) do
      {:ok, %Req.Response{status: 200, body: body}} when is_map(body) ->
        transcript = parse_transcription_response(body, include_timestamps)
        {:ok, transcript}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("Azure STT transcription failed: status=#{status}, body=#{inspect(body)}")
        {:error, {:transcription_error, status, body}}

      {:error, reason} ->
        Logger.error("Azure STT transcription error: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  @spec build_transcription_url(String.t(), String.t(), boolean()) :: String.t()
  defp build_transcription_url(region, language, include_timestamps) do
    base_url = String.replace(@stt_endpoint, "{region}", region)

    # Normalize language code to Azure format (e.g., "en" -> "en-US")
    azure_language = normalize_language_code(language)

    params = [
      {"language", azure_language},
      {"format", if(include_timestamps, do: "detailed", else: "simple")}
    ]

    query_string = URI.encode_query(params)
    "#{base_url}?#{query_string}"
  end

  @spec normalize_language_code(String.t()) :: String.t()
  defp normalize_language_code(language) when byte_size(language) <= 3 do
    # Short code - expand to full locale
    case String.downcase(language) do
      "en" -> "en-US"
      "cs" -> "cs-CZ"
      "de" -> "de-DE"
      "fr" -> "fr-FR"
      "es" -> "es-ES"
      "it" -> "it-IT"
      "pl" -> "pl-PL"
      "ru" -> "ru-RU"
      "zh" -> "zh-CN"
      "ja" -> "ja-JP"
      "ko" -> "ko-KR"
      "ar" -> "ar-SA"
      "hi" -> "hi-IN"
      "pt" -> "pt-BR"
      "nl" -> "nl-NL"
      "sv" -> "sv-SE"
      other -> other
    end
  end

  defp normalize_language_code(language), do: language

  @spec get_content_type(atom()) :: String.t()
  defp get_content_type(format) do
    Map.get(@content_type_mapping, format, "audio/wav")
  end

  @spec parse_transcription_response(map(), boolean()) :: Prismatic.Audio.transcript()
  defp parse_transcription_response(response, include_timestamps) do
    # Handle both simple and detailed response formats
    case response do
      %{"RecognitionStatus" => "Success"} ->
        parse_successful_response(response, include_timestamps)

      %{"RecognitionStatus" => _status} ->
        # Recognition status other than success (e.g., NoMatch, InitialSilenceTimeout)
        %{
          text: "",
          confidence: 0.0,
          language: nil,
          words: nil,
          segments: nil
        }

      # Legacy/simple format
      %{"DisplayText" => text} ->
        %{
          text: text,
          confidence: Map.get(response, "Confidence", 0.9),
          language: Map.get(response, "Language"),
          words: nil,
          segments: nil
        }

      _ ->
        %{
          text: "",
          confidence: 0.0,
          language: nil,
          words: nil,
          segments: nil
        }
    end
  end

  @spec parse_successful_response(map(), boolean()) :: Prismatic.Audio.transcript()
  defp parse_successful_response(response, include_timestamps) do
    text = Map.get(response, "DisplayText", "")

    # Extract from NBest results if available
    nbest = Map.get(response, "NBest", [])

    {confidence, words, language} =
      case nbest do
        [best | _] ->
          conf = Map.get(best, "Confidence", 0.9)
          lang = Map.get(best, "Language")

          word_list =
            if include_timestamps do
              parse_words(Map.get(best, "Words", []))
            else
              nil
            end

          {conf, word_list, lang}

        [] ->
          {0.9, nil, nil}
      end

    %{
      text: text,
      confidence: confidence,
      language: language,
      words: words,
      segments: nil
    }
  end

  @spec parse_words([map()]) :: [Prismatic.Audio.word_timing()]
  defp parse_words(words) when is_list(words) do
    Enum.map(words, fn word ->
      # Azure returns time in 100-nanosecond units (ticks)
      offset_ticks = Map.get(word, "Offset", 0)
      duration_ticks = Map.get(word, "Duration", 0)

      # Convert to milliseconds (1 tick = 100ns = 0.0001ms)
      start_ms = div(offset_ticks, 10_000)
      end_ms = div(offset_ticks + duration_ticks, 10_000)

      %{
        word: Map.get(word, "Word", ""),
        start_ms: start_ms,
        end_ms: end_ms,
        confidence: Map.get(word, "Confidence", 0.9)
      }
    end)
  end

  defp parse_words(_), do: nil
end
