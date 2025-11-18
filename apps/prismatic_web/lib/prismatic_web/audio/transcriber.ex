defmodule PrismaticWeb.Audio.Transcriber do
  @moduledoc """
  High-level transcription interface.

  Handles audio format validation, preprocessing, and transcription
  using the configured Whisper adapter.
  """

  alias PrismaticWeb.Whisper.OpenAIAdapter

  require Logger

  @supported_formats [:wav, :mp3, :m4a, :ogg, :flac]

  @doc """
  Transcribe audio data using the configured adapter.

  ## Options

    * `:language` - Language code (e.g., "en", "es", "fr")
    * `:adapter` - Transcription adapter (default: OpenAIAdapter)
    * `:format` - Audio format detection (default: :wav)

  ## Examples

      {:ok, result} = Transcriber.transcribe(audio_binary, language: "en")
      %{
        text: "Hello, world!",
        confidence: 0.98,
        language: "en",
        duration: 2.5
      }
  """
  @spec transcribe(term(), term()) :: term()
  def transcribe(audio_data, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, OpenAIAdapter)
    language = Keyword.get(opts, :language)
    format = Keyword.get(opts, :format, :wav)

    with :ok <- validate_format(format),
         :ok <- validate_audio_data(audio_data),
         {:ok, result} <- adapter.transcribe(audio_data, language: language, response_format: "verbose_json") do
      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("[Transcriber] Transcription failed",
          reason: inspect(reason),
          size: byte_size(audio_data)
        )

        error
    end
  end

  @doc """
  Transcribe audio asynchronously using a Task.

  Returns `{:ok, task}` where task is a `Task.t()`.
  Use `Task.await(task)` to get the result.
  """
  @spec transcribe_async(term(), term()) :: term()
  def transcribe_async(audio_data, opts \\ []) do
    task =
      Task.async(fn ->
        transcribe(audio_data, opts)
      end)

    {:ok, task}
  end

  @doc """
  Check if transcription service is available and configured.
  """
  def ready? do
    OpenAIAdapter.ready?()
  end

  @doc """
  Get supported audio formats.
  """
  def supported_formats, do: @supported_formats

  # Private Functions

  defp validate_format(format) when format in @supported_formats, do: :ok

  defp validate_format(format) do
    {:error, {:unsupported_format, format, @supported_formats}}
  end

  defp validate_audio_data(audio_data) when is_binary(audio_data) and byte_size(audio_data) > 0 do
    :ok
  end

  defp validate_audio_data(_) do
    {:error, :invalid_audio_data}
  end
end
