defmodule Prismatic.Audio.STT.WhisperAPI do
  @moduledoc """
  OpenAI Whisper API adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual Whisper API integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] OpenAI Whisper API integration
  - [ ] Multiple model sizes (tiny, base, small, medium, large)
  - [ ] Automatic language detection
  - [ ] Translation to English
  - [ ] Word-level timestamps

  ## Future Configuration

      config :prismatic, Prismatic.Audio.STT.WhisperAPI,
        api_key: System.get_env("OPENAI_API_KEY"),
        model: "whisper-1",
        endpoint: "https://api.openai.com/v1/audio/transcriptions"
  """

  @behaviour Prismatic.Audio.STT.Behaviour

  @impl true
  @spec transcribe(term(), term()) :: term()
  def transcribe(_audio, _opts \\ []) do
    {:error, :not_implemented}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    :error
  end

  @impl true
  @spec supported_formats() :: term()
  def supported_formats do
    [:webm, :wav, :opus, :mp3, :flac, :m4a, :mp4, :mpeg, :mpga, :oga, :ogg]
  end

  @impl true
  @spec supported_languages() :: term()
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
end
