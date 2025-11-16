defmodule Prismatic.Audio.TTS.Behaviour do
  @moduledoc """
  Behaviour for Text-to-Speech (TTS) adapters.

  All TTS adapters must implement this behaviour to provide consistent
  speech synthesis capabilities across different engines (Piper, Google, Azure, ElevenLabs, etc.).

  ## Required Callbacks

  - `synthesize/2` - Convert text to audio
  - `health_check/0` - Verify adapter availability
  - `list_voices/1` - List available voices
  - `supported_formats/0` - List supported audio output formats
  - `supported_languages/0` - List supported language codes

  ## Example Implementation

      defmodule MyTTSAdapter do
        @behaviour Prismatic.Audio.TTS.Behaviour

        @impl true
        @spec synthesize(term(), term()) :: term()
        def synthesize(text, opts) do
          # Generate audio from text
          {:ok, %{
            data: <<audio_binary>>,
            format: :wav,
            sample_rate: 22_050,
            channels: 1,
            duration_ms: 2000
          }}
        end

        @impl true
        def health_check, do: :ok

        @impl true
        @spec list_voices(term()) :: list()
        def list_voices(_opts) do
          {:ok, [
            %{
              voice_id: "en_US-lessac-medium",
              language: "en-US",
              speed: 1.0,
              pitch: 0,
              volume: 1.0
            }
          ]}
        end

        @impl true
        def supported_formats, do: [:wav, :opus, :mp3]

        @impl true
        def supported_languages, do: ["en", "cs", "de", "fr"]
      end
  """

  alias Prismatic.Audio

  @doc """
  Synthesize text to audio.

  ## Parameters

  - `text` - Text to synthesize
  - `opts` - Synthesis options (keyword list)

  ## Options

  - `:voice` - Voice configuration (`Audio.voice_config()`) or voice_id string
  - `:format` - Output audio format (default: `:wav`)
  - `:streaming` - Enable streaming output (default: false)
  - `:speed` - Speech speed multiplier (0.5 to 2.0, default 1.0)
  - `:pitch` - Pitch adjustment (-20 to +20 semitones, default 0)
  - `:volume` - Volume multiplier (0.0 to 2.0, default 1.0)
  - `:timeout` - Processing timeout in milliseconds

  ## Return Values

  ### Non-streaming mode:
  - `{:ok, audio}` - Complete audio binary with `Audio.audio_binary()`
  - `{:error, reason}` - Synthesis failed with `Audio.error_reason()`

  ### Streaming mode (`streaming: true`):
  - `{:ok, stream}` - Stream of audio chunks (each is `Audio.audio_binary()`)
  - `{:error, reason}` - Synthesis failed

  ## Example

      # Non-streaming synthesis
      {:ok, audio} = synthesize("Hello world", voice: "en_US-lessac-medium")
      # => %{
      #   data: <<binary_audio_data>>,
      #   format: :wav,
      #   sample_rate: 22_050,
      #   channels: 1,
      #   duration_ms: 1500
      # }

      # Streaming synthesis
      {:ok, stream} = synthesize("Long text...", streaming: true)
      for chunk <- stream do
        # Send chunk to AudioChannel
        send_audio_chunk(chunk)
      end
  """
  @callback synthesize(text :: String.t(), opts :: keyword()) ::
              {:ok, Audio.audio_binary() | Stream.t()} | {:error, Audio.error_reason()}

  @doc """
  Check if the TTS adapter is healthy and available.

  This should verify:
  - Network connectivity (for cloud adapters)
  - Engine availability (for local adapters)
  - API credentials validity (for API adapters)
  - Voice model availability

  ## Return Values

  - `:ok` - Adapter is healthy and ready
  - `:error` - Adapter is unavailable or unhealthy

  ## Example

      case health_check() do
        :ok -> IO.puts("TTS adapter ready")
        :error -> IO.puts("TTS adapter unavailable")
      end
  """
  @callback health_check() :: :ok | :error

  @doc """
  List available voices for synthesis.

  ## Parameters

  - `opts` - Filter options (keyword list)

  ## Options

  - `:language` - Filter by language code (e.g., "en", "cs")
  - `:quality` - Filter by quality ("low", "medium", "high")
  - `:gender` - Filter by gender ("male", "female", "neutral")

  ## Return Value

  - `{:ok, voices}` - List of `Audio.voice_config()` maps
  - `{:error, reason}` - Failed to list voices

  ## Example

      {:ok, voices} = list_voices(language: "en")
      # => [
      #   %{voice_id: "en_US-lessac-medium", language: "en-US", speed: 1.0, pitch: 0, volume: 1.0},
      #   %{voice_id: "en_GB-alan-medium", language: "en-GB", speed: 1.0, pitch: 0, volume: 1.0}
      # ]
  """
  @callback list_voices(opts :: keyword()) ::
              {:ok, [Audio.voice_config()]} | {:error, Audio.error_reason()}

  @doc """
  List audio formats supported by this adapter for output.

  ## Return Value

  List of `Audio.audio_format()` atoms

  ## Example

      supported_formats()
      # => [:wav, :opus, :mp3, :flac]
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
