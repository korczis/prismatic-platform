defmodule Prismatic.Audio.STT.GoogleSTT do
  @moduledoc """
  Google Cloud Speech-to-Text adapter stub.

  This is a placeholder implementation that returns `{:error, :not_implemented}`.
  The actual Google STT integration will be implemented in a future sprint.

  ## Implementation Status

  - [ ] Google Cloud Speech-to-Text API integration
  - [ ] Streaming recognition support
  - [ ] Enhanced model selection
  - [ ] Automatic punctuation
  - [ ] Word-level confidence scores

  ## Future Configuration

      config :prismatic, Prismatic.Audio.STT.GoogleSTT,
        credentials: System.get_env("GOOGLE_APPLICATION_CREDENTIALS"),
        project_id: System.get_env("GOOGLE_CLOUD_PROJECT"),
        model: "latest_long"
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
    [:wav, :opus, :webm, :mp3, :flac, :amr]
  end

  @impl true
  @spec supported_languages() :: term()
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
      "sv",
      "tr",
      "vi",
      "th",
      "id",
      "uk",
      "ro",
      "el",
      "he"
    ]
  end
end
