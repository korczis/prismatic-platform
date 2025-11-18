defmodule Prismatic.Audio do
  @moduledoc """
  Audio processing coordination for Speech-to-Text (STT) and Text-to-Speech (TTS).

  This module provides the main API for voice I/O operations, coordinating between
  STT and TTS adapters with a unified interface.

  ## Architecture

  - **STT Adapters**: Convert audio binary to text transcripts
  - **TTS Adapters**: Convert text to audio binary for playback
  - **Common Types**: Shared types for audio processing
  - **Error Handling**: Consistent error patterns across adapters

  ## Example

      # Transcribe audio
      audio_binary = File.read!("recording.webm")
      {:ok, transcript} = Audio.transcribe(audio_binary, adapter: :whisper)

      # Synthesize speech
      {:ok, audio_chunks} = Audio.synthesize("Hello world", adapter: :piper, voice: "en_US-lessac")
  """

  @typedoc """
  Audio format for processing.

  Supported formats:
  - `:webm` - WebM container with Opus codec (browser default)
  - `:opus` - Raw Opus codec
  - `:wav` - Uncompressed PCM audio
  - `:mp3` - MP3 compressed audio
  - `:flac` - FLAC lossless audio
  """
  @type audio_format :: :webm | :opus | :wav | :mp3 | :flac

  @typedoc """
  Audio binary data with metadata.

  Fields:
  - `data`: Binary audio data
  - `format`: Audio format (`:webm`, `:opus`, `:wav`, etc.)
  - `sample_rate`: Audio sample rate in Hz (e.g., 16000, 48000)
  - `channels`: Number of audio channels (1 = mono, 2 = stereo)
  - `duration_ms`: Duration in milliseconds (if known)
  """
  @type audio_binary :: %{
          data: binary(),
          format: audio_format(),
          sample_rate: pos_integer(),
          channels: pos_integer(),
          duration_ms: pos_integer() | nil
        }

  @typedoc """
  Transcript result from STT.

  Fields:
  - `text`: Transcribed text
  - `confidence`: Confidence score (0.0 to 1.0)
  - `language`: Detected language code (e.g., "en", "cs")
  - `words`: Word-level timestamps (optional)
  - `segments`: Sentence/phrase segments (optional)
  """
  @type transcript :: %{
          text: String.t(),
          confidence: float(),
          language: String.t() | nil,
          words: [word_timing()] | nil,
          segments: [segment()] | nil
        }

  @typedoc """
  Word-level timing information.

  Fields:
  - `word`: The word text
  - `start_ms`: Start time in milliseconds
  - `end_ms`: End time in milliseconds
  - `confidence`: Confidence for this word (0.0 to 1.0)
  """
  @type word_timing :: %{
          word: String.t(),
          start_ms: non_neg_integer(),
          end_ms: non_neg_integer(),
          confidence: float()
        }

  @typedoc """
  Segment (sentence/phrase) information.

  Fields:
  - `text`: Segment text
  - `start_ms`: Start time in milliseconds
  - `end_ms`: End time in milliseconds
  - `confidence`: Confidence for this segment (0.0 to 1.0)
  """
  @type segment :: %{
          text: String.t(),
          start_ms: non_neg_integer(),
          end_ms: non_neg_integer(),
          confidence: float()
        }

  @typedoc """
  Voice configuration for TTS.

  Fields:
  - `voice_id`: Voice identifier (e.g., "en_US-lessac-medium")
  - `language`: Language code (e.g., "en-US", "cs-CZ")
  - `speed`: Speech speed multiplier (0.5 to 2.0, default 1.0)
  - `pitch`: Pitch adjustment (-20 to +20 semitones, default 0)
  - `volume`: Volume multiplier (0.0 to 2.0, default 1.0)
  """
  @type voice_config :: %{
          voice_id: String.t(),
          language: String.t(),
          speed: float(),
          pitch: integer(),
          volume: float()
        }

  @typedoc """
  STT adapter identifier.

  - `:mock` - Mock adapter for testing (returns simulated transcripts)
  - `:whisper_local` - Local Whisper model via NIFs
  - `:whisper_api` - OpenAI Whisper API
  - `:google_stt` - Google Cloud Speech-to-Text
  - `:azure_stt` - Azure Speech Services
  """
  @type stt_adapter :: :mock | :whisper_local | :whisper_api | :google_stt | :azure_stt

  @typedoc """
  TTS adapter identifier.

  - `:mock` - Mock adapter for testing (returns empty audio)
  - `:piper_local` - Local Piper TTS engine
  - `:piper_api` - Piper cloud API
  - `:google_tts` - Google Cloud Text-to-Speech
  - `:azure_tts` - Azure Speech Services
  - `:elevenlabs` - ElevenLabs API
  """
  @type tts_adapter :: :mock | :piper_local | :piper_api | :google_tts | :azure_tts | :elevenlabs

  @typedoc """
  Audio processing error reasons.

  - `:adapter_unavailable` - Adapter not started or unreachable
  - `:invalid_audio_format` - Unsupported audio format
  - `:transcription_failed` - STT processing failed
  - `:synthesis_failed` - TTS generation failed
  - `:timeout` - Processing exceeded timeout
  - `:quota_exceeded` - API quota or rate limit exceeded
  - `:invalid_config` - Invalid adapter configuration
  """
  @type error_reason ::
          :adapter_unavailable
          | :invalid_audio_format
          | :transcription_failed
          | :synthesis_failed
          | :timeout
          | :quota_exceeded
          | :invalid_config

  @doc """
  Transcribe audio binary to text.

  ## Options

  - `:adapter` - STT adapter to use (default: `:whisper_local`)
  - `:language` - Expected language code (e.g., "en", "cs")
  - `:timeout` - Processing timeout in milliseconds (default: 30_000)
  - `:model` - Model to use (adapter-specific, e.g., "base", "large")

  ## Examples

      # Basic transcription
      {:ok, result} = Audio.transcribe(audio_binary)
      IO.puts(result.text)

      # With language hint
      {:ok, result} = Audio.transcribe(audio_binary, language: "cs")

      # With specific adapter
      {:ok, result} = Audio.transcribe(audio_binary, adapter: :whisper_api)
  """
  @spec transcribe(binary() | audio_binary(), keyword()) ::
          {:ok, transcript()} | {:error, error_reason()}
  @spec transcribe(term(), term()) :: term()
  def transcribe(audio, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :whisper_local)
    adapter_module = get_stt_adapter_module(adapter)

    with {:ok, normalized_audio} <- normalize_audio_input(audio),
         {:ok, transcript} <- adapter_module.transcribe(normalized_audio, opts) do
      {:ok, transcript}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Synthesize text to audio.

  ## Options

  - `:adapter` - TTS adapter to use (default: `:piper_local`)
  - `:voice` - Voice configuration or voice_id string
  - `:format` - Output audio format (default: `:wav`)
  - `:streaming` - Enable streaming output (default: false)
  - `:timeout` - Processing timeout in milliseconds (default: 30_000)

  ## Examples

      # Basic synthesis
      {:ok, audio} = Audio.synthesize("Hello world")

      # With specific voice
      {:ok, audio} = Audio.synthesize("Hello", voice: "en_US-lessac-medium")

      # Streaming synthesis
      {:ok, stream} = Audio.synthesize("Long text...", streaming: true)
      for chunk <- stream, do: send_audio_chunk(chunk)
  """
  @spec synthesize(String.t(), keyword()) ::
          {:ok, audio_binary() | Stream.t()} | {:error, error_reason()}
  @spec synthesize(term(), term()) :: term()
  def synthesize(text, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :piper_local)
    adapter_module = get_tts_adapter_module(adapter)

    adapter_module.synthesize(text, opts)
  end

  @doc """
  List available voices for a TTS adapter.

  ## Examples

      {:ok, voices} = Audio.list_voices(adapter: :piper_local)
      Enum.each(voices, fn v ->
        IO.puts("\#{v.voice_id} - \#{v.language}")
      end)
  """
  @spec list_voices(keyword()) :: {:ok, [voice_config()]} | {:error, error_reason()}
  def list_voices(opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :piper_local)
    adapter_module = get_tts_adapter_module(adapter)

    adapter_module.list_voices(opts)
  end

  @doc """
  Check if an audio adapter is healthy and available.

  ## Examples

      if Audio.adapter_healthy?(:whisper_local) do
        {:ok, transcript} = Audio.transcribe(audio)
      else
        # Use fallback adapter
        {:ok, transcript} = Audio.transcribe(audio, adapter: :whisper_api)
      end
  """
  @spec adapter_healthy?(stt_adapter() | tts_adapter()) :: boolean()
  def adapter_healthy?(adapter) do
    case adapter do
      adapter when adapter in [:mock, :whisper_local, :whisper_api, :google_stt, :azure_stt] ->
        adapter_module = get_stt_adapter_module(adapter)
        adapter_module.health_check() == :ok

      adapter
      when adapter in [:mock, :piper_local, :piper_api, :google_tts, :azure_tts, :elevenlabs] ->
        adapter_module = get_tts_adapter_module(adapter)
        adapter_module.health_check() == :ok

      _ ->
        false
    end
  end

  # Private helpers

  defp normalize_audio_input(audio) when is_binary(audio) do
    # Raw binary - assume WebM format (browser default)
    {:ok,
     %{
       data: audio,
       format: :webm,
       sample_rate: 16_000,
       channels: 1,
       duration_ms: nil
     }}
  end

  defp normalize_audio_input(%{data: _data} = audio) do
    # Already in audio_binary format
    {:ok, audio}
  end

  defp normalize_audio_input(_invalid) do
    {:error, :invalid_audio_format}
  end

  defp get_stt_adapter_module(:mock), do: Prismatic.Audio.STT.Mock
  defp get_stt_adapter_module(:whisper_local), do: Prismatic.Audio.STT.WhisperLocal
  defp get_stt_adapter_module(:whisper_api), do: Prismatic.Audio.STT.WhisperAPI
  defp get_stt_adapter_module(:google_stt), do: Prismatic.Audio.STT.GoogleSTT
  defp get_stt_adapter_module(:azure_stt), do: Prismatic.Audio.STT.AzureSTT

  defp get_tts_adapter_module(:mock), do: Prismatic.Audio.TTS.Mock
  defp get_tts_adapter_module(:piper_local), do: Prismatic.Audio.TTS.PiperLocal
  defp get_tts_adapter_module(:piper_api), do: Prismatic.Audio.TTS.PiperAPI
  defp get_tts_adapter_module(:google_tts), do: Prismatic.Audio.TTS.GoogleTTS
  defp get_tts_adapter_module(:azure_tts), do: Prismatic.Audio.TTS.AzureTTS
  defp get_tts_adapter_module(:elevenlabs), do: Prismatic.Audio.TTS.ElevenLabs
end
