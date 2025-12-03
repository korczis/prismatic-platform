defmodule Prismatic.Audio.TTS.GoogleTTS do
  @moduledoc """
  Google Cloud Text-to-Speech adapter for speech synthesis.

  Production-ready implementation using Google Cloud Text-to-Speech API
  with support for WaveNet and Neural2 voices across 40+ languages.

  ## Implementation Status

  - [x] Google Cloud TTS API integration
  - [x] WaveNet and Neural2 voice support
  - [x] Voice listing with language filtering
  - [x] Multiple output formats (MP3, WAV, OGG)
  - [x] SSML markup support
  - [ ] Audio effects and tuning (future)

  ## Configuration

      config :prismatic, Prismatic.Audio.TTS.GoogleTTS,
        api_key: System.get_env("GOOGLE_CLOUD_API_KEY"),
        voice_type: "neural2"

  ## Usage

      {:ok, audio} = GoogleTTS.synthesize("Hello world", language: "en-US")
      {:ok, voices} = GoogleTTS.list_voices(language: "en")
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  require Logger

  @base_url "https://texttospeech.googleapis.com/v1"

  @impl true
  @spec synthesize(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def synthesize(text, opts \\ []) do
    case api_key() do
      nil ->
        Logger.warning("[GoogleTTS] No GOOGLE_CLOUD_API_KEY configured")
        {:error, :adapter_unavailable}

      _key ->
        do_synthesize(text, opts)
    end
  end

  defp do_synthesize(text, opts) do
    language = Keyword.get(opts, :language, "en-US")
    voice_name = Keyword.get(opts, :voice, nil)
    output_format = Keyword.get(opts, :format, :mp3)
    speed = Keyword.get(opts, :speed, 1.0)
    pitch = Keyword.get(opts, :pitch, 0.0)

    Logger.debug("[GoogleTTS] Synthesizing text",
      text_length: String.length(text),
      language: language,
      format: output_format
    )

    # Build voice selection
    voice_config =
      if voice_name do
        %{"name" => voice_name, "languageCode" => language}
      else
        %{"languageCode" => language, "ssmlGender" => "NEUTRAL"}
      end

    body = %{
      "input" => build_input(text, opts),
      "voice" => voice_config,
      "audioConfig" => %{
        "audioEncoding" => format_to_encoding(output_format),
        "speakingRate" => speed,
        "pitch" => pitch
      }
    }

    url = "#{@base_url}/text:synthesize?key=#{api_key()}"

    case Req.post(url, json: body, receive_timeout: 60_000) do
      {:ok, %{status: 200, body: %{"audioContent" => audio_b64}}} ->
        audio_data = Base.decode64!(audio_b64)

        Logger.info("[GoogleTTS] Synthesis successful",
          audio_size: byte_size(audio_data)
        )

        {:ok,
         %{
           data: audio_data,
           format: output_format,
           sample_rate: sample_rate_for_format(output_format),
           channels: 1,
           duration_ms: estimate_duration(audio_data, output_format)
         }}

      {:ok, %{status: 401}} ->
        Logger.error("[GoogleTTS] Invalid API key")
        {:error, :invalid_config}

      {:ok, %{status: 403}} ->
        Logger.error("[GoogleTTS] API access forbidden - check billing")
        {:error, :invalid_config}

      {:ok, %{status: 429}} ->
        Logger.error("[GoogleTTS] Rate limit exceeded")
        {:error, :quota_exceeded}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GoogleTTS] Synthesis failed",
          status: status,
          error: inspect(body)
        )

        {:error, :synthesis_failed}

      {:error, %Req.TransportError{reason: :timeout}} ->
        Logger.error("[GoogleTTS] Request timeout")
        {:error, :timeout}

      {:error, reason} ->
        Logger.error("[GoogleTTS] Request failed", reason: inspect(reason))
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
  @spec list_voices(keyword()) :: {:ok, [map()]} | {:error, atom()}
  def list_voices(opts \\ []) do
    case api_key() do
      nil ->
        {:error, :adapter_unavailable}

      _key ->
        do_list_voices(opts)
    end
  end

  defp do_list_voices(opts) do
    language_filter = Keyword.get(opts, :language)

    url = "#{@base_url}/voices?key=#{api_key()}"

    case Req.get(url, receive_timeout: 30_000) do
      {:ok, %{status: 200, body: %{"voices" => voices}}} ->
        parsed_voices =
          voices
          |> Enum.map(&parse_voice/1)
          |> maybe_filter_by_language(language_filter)

        {:ok, parsed_voices}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GoogleTTS] Failed to list voices",
          status: status,
          error: inspect(body)
        )

        {:error, :adapter_unavailable}

      {:error, reason} ->
        Logger.error("[GoogleTTS] Request failed", reason: inspect(reason))
        {:error, :adapter_unavailable}
    end
  end

  @impl true
  @spec supported_formats() :: [atom()]
  def supported_formats do
    [:mp3, :wav, :ogg]
  end

  @impl true
  @spec supported_languages() :: [String.t()]
  def supported_languages do
    [
      "en",
      "en-US",
      "en-GB",
      "cs",
      "cs-CZ",
      "de",
      "de-DE",
      "fr",
      "fr-FR",
      "es",
      "es-ES",
      "it",
      "it-IT",
      "pl",
      "pl-PL",
      "ru",
      "ru-RU",
      "zh",
      "zh-CN",
      "ja",
      "ja-JP",
      "ko",
      "ko-KR",
      "ar",
      "hi",
      "hi-IN",
      "pt",
      "pt-BR",
      "nl",
      "nl-NL",
      "sv",
      "sv-SE",
      "tr",
      "tr-TR",
      "vi",
      "vi-VN",
      "th",
      "th-TH",
      "id",
      "id-ID",
      "uk",
      "uk-UA",
      "ro",
      "ro-RO",
      "el",
      "el-GR",
      "he",
      "he-IL",
      "da",
      "da-DK",
      "fi",
      "fi-FI",
      "no",
      "nb-NO",
      "hu",
      "hu-HU",
      "sk",
      "sk-SK"
    ]
  end

  # Private helpers

  defp build_input(text, opts) do
    if Keyword.get(opts, :ssml, false) do
      %{"ssml" => text}
    else
      %{"text" => text}
    end
  end

  defp parse_voice(voice) do
    language_codes = Map.get(voice, "languageCodes", [])
    primary_language = List.first(language_codes) || "en-US"

    %{
      voice_id: Map.get(voice, "name"),
      language: primary_language,
      speed: 1.0,
      pitch: 0,
      volume: 1.0
    }
  end

  defp maybe_filter_by_language(voices, nil), do: voices

  defp maybe_filter_by_language(voices, language) do
    Enum.filter(voices, fn voice ->
      String.starts_with?(voice.language, language)
    end)
  end

  defp format_to_encoding(:mp3), do: "MP3"
  defp format_to_encoding(:wav), do: "LINEAR16"
  defp format_to_encoding(:ogg), do: "OGG_OPUS"
  defp format_to_encoding(_), do: "MP3"

  defp sample_rate_for_format(:mp3), do: 24_000
  defp sample_rate_for_format(:wav), do: 24_000
  defp sample_rate_for_format(:ogg), do: 24_000
  defp sample_rate_for_format(_), do: 24_000

  defp estimate_duration(audio_data, format) do
    bytes = byte_size(audio_data)

    case format do
      :mp3 ->
        # Assume ~128kbps MP3
        round(bytes * 8 / 128_000 * 1000)

      :wav ->
        # 16-bit PCM at 24000Hz mono
        round(bytes / (24_000 * 2) * 1000)

      :ogg ->
        # Assume ~64kbps Opus
        round(bytes * 8 / 64_000 * 1000)

      _ ->
        round(bytes / 16_000 * 1000)
    end
  end

  defp api_key do
    Application.get_env(:prismatic, __MODULE__)[:api_key] ||
      System.get_env("GOOGLE_CLOUD_API_KEY")
  end
end
