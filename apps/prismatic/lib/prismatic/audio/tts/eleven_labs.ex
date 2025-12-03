defmodule Prismatic.Audio.TTS.ElevenLabs do
  @moduledoc """
  ElevenLabs Text-to-Speech adapter for high-quality speech synthesis.

  Production-ready implementation using ElevenLabs API for natural-sounding
  speech synthesis with support for multiple voices and languages.

  ## Implementation Status

  - [x] ElevenLabs API integration
  - [x] Voice listing
  - [x] Non-streaming synthesis
  - [x] Multi-lingual v2 model support
  - [ ] Streaming synthesis (future)
  - [ ] Voice cloning support (future)

  ## Configuration

      config :prismatic, Prismatic.Audio.TTS.ElevenLabs,
        api_key: System.get_env("ELEVENLABS_API_KEY"),
        model_id: "eleven_multilingual_v2",
        stability: 0.5,
        similarity_boost: 0.75

  ## Usage

      {:ok, audio} = ElevenLabs.synthesize("Hello world", voice: "21m00Tcm4TlvDq8ikWAM")
      {:ok, voices} = ElevenLabs.list_voices()
  """

  @behaviour Prismatic.Audio.TTS.Behaviour

  require Logger

  @base_url "https://api.elevenlabs.io/v1"
  @default_model "eleven_multilingual_v2"
  # Rachel - default ElevenLabs voice
  @default_voice "21m00Tcm4TlvDq8ikWAM"

  @impl true
  @spec synthesize(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def synthesize(text, opts \\ []) do
    case api_key() do
      nil ->
        Logger.warning("[ElevenLabs] No ELEVENLABS_API_KEY configured")
        {:error, :adapter_unavailable}

      _key ->
        do_synthesize(text, opts)
    end
  end

  defp do_synthesize(text, opts) do
    voice_id = Keyword.get(opts, :voice, @default_voice)
    model_id = Keyword.get(opts, :model_id, @default_model)
    stability = Keyword.get(opts, :stability, 0.5)
    similarity_boost = Keyword.get(opts, :similarity_boost, 0.75)
    output_format = Keyword.get(opts, :format, :mp3)

    Logger.debug("[ElevenLabs] Synthesizing text",
      text_length: String.length(text),
      voice_id: voice_id,
      model_id: model_id
    )

    body = %{
      "text" => text,
      "model_id" => model_id,
      "voice_settings" => %{
        "stability" => stability,
        "similarity_boost" => similarity_boost
      }
    }

    url = "#{@base_url}/text-to-speech/#{voice_id}"
    format_param = output_format_to_param(output_format)

    case Req.post(url,
           json: body,
           headers: [
             {"xi-api-key", api_key()},
             {"Accept", format_param}
           ],
           receive_timeout: 60_000
         ) do
      {:ok, %{status: 200, body: audio_data}} when is_binary(audio_data) ->
        Logger.info("[ElevenLabs] Synthesis successful",
          audio_size: byte_size(audio_data)
        )

        # Estimate duration from audio size (rough estimate)
        duration_ms = estimate_duration(audio_data, output_format)

        {:ok,
         %{
           data: audio_data,
           format: output_format,
           sample_rate: sample_rate_for_format(output_format),
           channels: 1,
           duration_ms: duration_ms
         }}

      {:ok, %{status: 401}} ->
        Logger.error("[ElevenLabs] Invalid API key")
        {:error, :invalid_config}

      {:ok, %{status: 429}} ->
        Logger.error("[ElevenLabs] Rate limit or quota exceeded")
        {:error, :quota_exceeded}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[ElevenLabs] Synthesis failed",
          status: status,
          error: inspect(body)
        )

        {:error, :synthesis_failed}

      {:error, %Req.TransportError{reason: :timeout}} ->
        Logger.error("[ElevenLabs] Request timeout")
        {:error, :timeout}

      {:error, reason} ->
        Logger.error("[ElevenLabs] Request failed", reason: inspect(reason))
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

    case Req.get("#{@base_url}/voices",
           headers: [{"xi-api-key", api_key()}],
           receive_timeout: 30_000
         ) do
      {:ok, %{status: 200, body: %{"voices" => voices}}} ->
        parsed_voices =
          voices
          |> Enum.map(&parse_voice/1)
          |> maybe_filter_by_language(language_filter)

        {:ok, parsed_voices}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[ElevenLabs] Failed to list voices",
          status: status,
          error: inspect(body)
        )

        {:error, :adapter_unavailable}

      {:error, reason} ->
        Logger.error("[ElevenLabs] Request failed", reason: inspect(reason))
        {:error, :adapter_unavailable}
    end
  end

  @impl true
  @spec supported_formats() :: [atom()]
  def supported_formats do
    [:mp3, :opus, :wav, :pcm]
  end

  @impl true
  @spec supported_languages() :: [String.t()]
  def supported_languages do
    # ElevenLabs multilingual v2 supports 29 languages
    [
      "en",
      "cs",
      "de",
      "fr",
      "es",
      "it",
      "pl",
      "pt",
      "hi",
      "ar",
      "zh",
      "ja",
      "ko",
      "nl",
      "tr",
      "sv",
      "id",
      "fil",
      "uk",
      "el",
      "ms",
      "ro",
      "da",
      "bg",
      "sk",
      "hr",
      "fi",
      "ta",
      "vi"
    ]
  end

  # Private helpers

  defp parse_voice(voice) do
    %{
      voice_id: Map.get(voice, "voice_id"),
      language: Map.get(voice, "labels", %{}) |> Map.get("language", "en"),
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

  defp output_format_to_param(:mp3), do: "audio/mpeg"
  defp output_format_to_param(:opus), do: "audio/opus"
  defp output_format_to_param(:wav), do: "audio/wav"
  defp output_format_to_param(:pcm), do: "audio/pcm"
  defp output_format_to_param(_), do: "audio/mpeg"

  defp sample_rate_for_format(:mp3), do: 44_100
  defp sample_rate_for_format(:opus), do: 48_000
  defp sample_rate_for_format(:wav), do: 22_050
  defp sample_rate_for_format(:pcm), do: 22_050
  defp sample_rate_for_format(_), do: 44_100

  defp estimate_duration(audio_data, format) do
    bytes = byte_size(audio_data)

    case format do
      :mp3 ->
        # Assume ~128kbps MP3: bytes * 8 / 128000 * 1000
        round(bytes * 8 / 128_000 * 1000)

      :wav ->
        # 16-bit PCM at 22050Hz mono: bytes / (22050 * 2) * 1000
        round(bytes / (22_050 * 2) * 1000)

      :opus ->
        # Assume ~64kbps Opus
        round(bytes * 8 / 64_000 * 1000)

      :pcm ->
        # 16-bit PCM at 22050Hz mono
        round(bytes / (22_050 * 2) * 1000)

      _ ->
        # Default estimate
        round(bytes / 16_000 * 1000)
    end
  end

  defp api_key do
    Application.get_env(:prismatic, __MODULE__)[:api_key] ||
      System.get_env("ELEVENLABS_API_KEY")
  end
end
