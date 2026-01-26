defmodule Prismatic.Audio.TTS.AzureTTS do
  @moduledoc """
  Azure Cognitive Services Text-to-Speech adapter.

  This adapter provides Azure Text-to-Speech integration with neural voice support,
  SSML markup, and streaming synthesis capabilities.

  ## Configuration

      config :prismatic, Prismatic.Audio.TTS.AzureTTS,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "eastus"

  ## Environment Variables

  - `AZURE_SPEECH_KEY` - Azure Speech Services subscription key
  - `AZURE_SPEECH_REGION` - Azure region (default: "eastus")

  ## Features

  - Neural voice synthesis with 100+ voices
  - SSML markup support for fine-grained control
  - Audio format selection (WAV, MP3, OGG, etc.)
  - Speed, pitch, and volume adjustment
  - Streaming synthesis for long texts

  ## Example

      # Configure in config/runtime.exs
      config :prismatic, Prismatic.Audio.TTS.AzureTTS,
        subscription_key: System.get_env("AZURE_SPEECH_KEY"),
        region: "westeurope"

      # Use the adapter
      {:ok, audio} = AzureTTS.synthesize("Hello world", voice: "en-US-JennyNeural")
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  require Logger

  # Azure Speech Service endpoints
  @token_endpoint "https://{region}.api.cognitive.microsoft.com/sts/v1.0/issueToken"
  @tts_endpoint "https://{region}.tts.speech.microsoft.com/cognitiveservices/v1"
  @voices_endpoint "https://{region}.tts.speech.microsoft.com/cognitiveservices/voices/list"

  # Default configuration
  @default_region "eastus"
  @default_voice "en-US-JennyNeural"
  @default_format "audio-16khz-128kbitrate-mono-mp3"
  @token_cache_ttl :timer.minutes(9)

  # Audio format mapping
  @format_mapping %{
    wav: "riff-16khz-16bit-mono-pcm",
    mp3: "audio-16khz-128kbitrate-mono-mp3",
    ogg: "ogg-16khz-16bit-mono-opus",
    opus: "ogg-16khz-16bit-mono-opus",
    webm: "webm-16khz-16bit-mono-opus"
  }

  @impl true
  @spec synthesize(String.t(), keyword()) ::
          {:ok, Prismatic.Audio.audio_binary()} | {:error, term()}
  def synthesize(text, opts \\ []) do
    with {:ok, config} <- get_config(),
         {:ok, token} <- get_access_token(config),
         {:ok, audio_data} <- perform_synthesis(text, token, config, opts) do
      {:ok, audio_data}
    else
      {:error, :not_configured} ->
        {:error,
         {:feature_disabled, :azure_tts,
          "Azure TTS requires AZURE_SPEECH_KEY configuration. See docs/audio/azure-setup.md"}}

      {:error, reason} ->
        Logger.error("Azure TTS synthesis failed: #{inspect(reason)}")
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
  @spec list_voices(keyword()) ::
          {:ok, [Prismatic.Audio.voice_config()]} | {:error, term()}
  def list_voices(opts \\ []) do
    with {:ok, config} <- get_config(),
         {:ok, token} <- get_access_token(config),
         {:ok, voices} <- fetch_voices(token, config, opts) do
      {:ok, voices}
    else
      {:error, :not_configured} ->
        {:error,
         {:feature_disabled, :azure_tts,
          "Azure TTS requires AZURE_SPEECH_KEY configuration. See docs/audio/azure-setup.md"}}

      {:error, reason} ->
        Logger.error("Azure TTS list voices failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec supported_formats() :: [Prismatic.Audio.audio_format()]
  def supported_formats do
    [:wav, :opus, :mp3, :ogg, :webm]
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
    cache_key = {:azure_tts_token, config.region}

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

  @spec perform_synthesis(String.t(), String.t(), map(), keyword()) ::
          {:ok, Prismatic.Audio.audio_binary()} | {:error, term()}
  defp perform_synthesis(text, token, config, opts) do
    url = String.replace(@tts_endpoint, "{region}", config.region)
    voice = Keyword.get(opts, :voice, @default_voice)
    format = Keyword.get(opts, :format, :mp3)
    speed = Keyword.get(opts, :speed, 1.0)
    pitch = Keyword.get(opts, :pitch, 0)

    output_format = Map.get(@format_mapping, format, @default_format)
    ssml = build_ssml(text, voice, speed, pitch)

    headers = [
      {"Authorization", "Bearer #{token}"},
      {"Content-Type", "application/ssml+xml"},
      {"X-Microsoft-OutputFormat", output_format},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    case Req.post(url, headers: headers, body: ssml, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: audio_data}} when is_binary(audio_data) ->
        audio_binary = %{
          data: audio_data,
          format: format,
          sample_rate: get_sample_rate(format),
          channels: 1,
          duration_ms: estimate_duration(text)
        }

        {:ok, audio_binary}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("Azure TTS synthesis failed: status=#{status}, body=#{inspect(body)}")
        {:error, {:synthesis_error, status, body}}

      {:error, reason} ->
        Logger.error("Azure TTS synthesis error: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  @spec fetch_voices(String.t(), map(), keyword()) ::
          {:ok, [Prismatic.Audio.voice_config()]} | {:error, term()}
  defp fetch_voices(token, config, opts) do
    url = String.replace(@voices_endpoint, "{region}", config.region)
    language_filter = Keyword.get(opts, :language)

    headers = [
      {"Authorization", "Bearer #{token}"}
    ]

    case Req.get(url, headers: headers) do
      {:ok, %Req.Response{status: 200, body: voices}} when is_list(voices) ->
        formatted_voices =
          voices
          |> maybe_filter_by_language(language_filter)
          |> Enum.map(&format_voice/1)

        {:ok, formatted_voices}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("Azure TTS list voices failed: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("Azure TTS list voices error: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  @spec build_ssml(String.t(), String.t(), float(), integer()) :: String.t()
  defp build_ssml(text, voice, speed, pitch) do
    # Escape XML special characters
    escaped_text = escape_xml(text)

    # Build prosody attributes
    prosody_attrs = build_prosody_attrs(speed, pitch)

    """
    <speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'>
      <voice name='#{voice}'>
        <prosody #{prosody_attrs}>
          #{escaped_text}
        </prosody>
      </voice>
    </speak>
    """
  end

  @spec build_prosody_attrs(float(), integer()) :: String.t()
  defp build_prosody_attrs(speed, pitch) do
    attrs = []

    attrs =
      if speed != 1.0 do
        rate_percent = round((speed - 1.0) * 100)
        sign = if rate_percent >= 0, do: "+", else: ""
        ["rate='#{sign}#{rate_percent}%'" | attrs]
      else
        attrs
      end

    attrs =
      if pitch != 0 do
        sign = if pitch >= 0, do: "+", else: ""
        ["pitch='#{sign}#{pitch}Hz'" | attrs]
      else
        attrs
      end

    Enum.join(attrs, " ")
  end

  @spec escape_xml(String.t()) :: String.t()
  defp escape_xml(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&apos;")
  end

  @spec maybe_filter_by_language([map()], String.t() | nil) :: [map()]
  defp maybe_filter_by_language(voices, nil), do: voices

  defp maybe_filter_by_language(voices, language) do
    Enum.filter(voices, fn voice ->
      locale = Map.get(voice, "Locale", "")
      String.starts_with?(String.downcase(locale), String.downcase(language))
    end)
  end

  @spec format_voice(map()) :: Prismatic.Audio.voice_config()
  defp format_voice(voice) do
    %{
      voice_id: Map.get(voice, "ShortName", "unknown"),
      language: Map.get(voice, "Locale", "en-US"),
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    }
  end

  @spec get_sample_rate(atom()) :: pos_integer()
  defp get_sample_rate(:wav), do: 16_000
  defp get_sample_rate(:mp3), do: 16_000
  defp get_sample_rate(:ogg), do: 16_000
  defp get_sample_rate(:opus), do: 16_000
  defp get_sample_rate(:webm), do: 16_000
  defp get_sample_rate(_), do: 16_000

  @spec estimate_duration(String.t()) :: pos_integer()
  defp estimate_duration(text) do
    # Rough estimate: ~150 words per minute, ~5 chars per word
    words = String.length(text) / 5
    round(words / 150 * 60_000)
  end
end
