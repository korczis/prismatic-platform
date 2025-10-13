defmodule PrismaticAudio.STT.Behaviour do
  @moduledoc """
  Behaviour for Speech-to-Text providers.

  All STT providers (Deepgram, AssemblyAI, local Whisper) must implement this behaviour.
  """

  @typedoc "Audio configuration"
  @type audio_config :: %{
          sample_rate: pos_integer(),
          encoding: :opus | :pcm16 | :raw,
          language: String.t()
        }

  @typedoc "Transcription result"
  @type transcription :: %{
          text: String.t(),
          confidence: float(),
          language: String.t(),
          words: [word()],
          latency_ms: non_neg_integer()
        }

  @typedoc "Word-level timing"
  @type word :: %{
          word: String.t(),
          start_ms: non_neg_integer(),
          end_ms: non_neg_integer(),
          confidence: float()
        }

  @typedoc "Provider health status"
  @type health_status :: :healthy | :degraded | :unhealthy

  @doc """
  Transcribes audio data to text.

  ## Parameters
  - `audio_data` - Binary audio data
  - `config` - Audio configuration
  - `opts` - Provider-specific options

  ## Returns
  `{:ok, transcription}` or `{:error, reason}`
  """
  @callback transcribe(audio_data :: binary(), config :: audio_config(), opts :: keyword()) ::
              {:ok, transcription()} | {:error, term()}

  @doc """
  Checks provider health status.

  ## Returns
  `{:ok, health_status}` or `{:error, reason}`
  """
  @callback health_check() :: {:ok, health_status()} | {:error, term()}

  @doc """
  Returns provider name.
  """
  @callback provider_name() :: atom()
end
