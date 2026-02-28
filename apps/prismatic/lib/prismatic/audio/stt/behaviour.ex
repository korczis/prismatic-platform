defmodule Prismatic.Audio.STT.Behaviour do
  @moduledoc """
  Behaviour for Speech-to-Text (STT) adapters.

  All STT adapters must implement this behaviour to provide consistent
  transcription capabilities across different engines (Whisper, Google, Azure, etc.).

  ## Required Callbacks

  - `transcribe/2` - Convert audio to text transcript
  - `health_check/0` - Verify adapter availability
  - `supported_formats/0` - List supported audio formats
  - `supported_languages/0` - List supported language codes

  ## Example Implementation

      defmodule MySTTAdapter do
        @behaviour Prismatic.Audio.STT.Behaviour

        @impl true
        @spec transcribe(term(), term()) :: term()
        def transcribe(audio, opts) do
          # Process audio and return transcript
          {:ok, %{
            text: "Transcribed text",
            confidence: 0.95,
            language: "en",
            words: nil,
            segments: nil
          }}
        end

        @impl true
        def health_check, do: :ok

        @impl true
        def supported_formats, do: [:webm, :wav, :opus]

        @impl true
        def supported_languages, do: ["en", "cs", "de", "fr"]
      end
  """

  alias Prismatic.Audio

  @doc """
  Transcribe audio binary to text.

  ## Parameters

  - `audio` - Audio binary with metadata (`Audio.audio_binary()`)
  - `opts` - Processing options (keyword list)

  ## Options

  - `:language` - Expected language code (e.g., "en", "cs")
  - `:model` - Model to use (adapter-specific)
  - `:timeout` - Processing timeout in milliseconds
  - `:timestamps` - Include word-level timestamps (default: false)
  - `:segments` - Include sentence segments (default: false)

  ## Return Values

  - `{:ok, transcript}` - Successful transcription with `Audio.transcript()`
  - `{:error, reason}` - Transcription failed with `Audio.error_reason()`

  ## Example

      audio = %{
        data: <<binary_data>>,
        format: :webm,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 3000
      }

      {:ok, transcript} = transcribe(audio, language: "en", timestamps: true)
      # => %{
      #   text: "Hello world",
      #   confidence: 0.98,
      #   language: "en",
      #   words: [
      #     %{word: "Hello", start_ms: 0, end_ms: 500, confidence: 0.99},
      #     %{word: "world", start_ms: 500, end_ms: 1000, confidence: 0.97}
      #   ],
      #   segments: nil
      # }
  """
  @callback transcribe(audio :: Audio.audio_binary(), opts :: keyword()) ::
              {:ok, Audio.transcript()} | {:error, Audio.error_reason()}

  @doc """
  Check if the STT adapter is healthy and available.

  This should verify:
  - Network connectivity (for cloud adapters)
  - Model availability (for local adapters)
  - API credentials validity (for API adapters)
  - Resource availability (memory, GPU for local models)

  ## Return Values

  - `:ok` - Adapter is healthy and ready
  - `:error` - Adapter is unavailable or unhealthy

  ## Example

      case health_check() do
        :ok -> IO.puts("STT adapter ready")
        :error -> IO.puts("STT adapter unavailable")
      end
  """
  @callback health_check() :: :ok | :error

  @doc """
  List audio formats supported by this adapter.

  ## Return Value

  List of `Audio.audio_format()` atoms

  ## Example

      supported_formats()
      # => [:webm, :opus, :wav, :mp3, :flac]
  """
  @callback supported_formats() :: [Audio.audio_format()]

  @doc """
  List language codes supported by this adapter.

  Language codes should follow ISO 639-1 (two-letter) or BCP 47 format.

  ## Return Value

  List of language code strings

  ## Example

      supported_languages()
      # => ["en", "cs", "de", "fr", "es", "pl", "ru"]
  """
  @callback supported_languages() :: [String.t()]

  @optional_callbacks []
end
