defmodule PrismaticAudio.STT.Providers.WhisperLocal do
  @moduledoc """
  Local Whisper STT provider (Phase 8 - Rust NIF implementation pending).

  ## Current Status
  This provider is a graceful degradation stub that will be fully implemented
  in Phase 8 when Rust NIF audio processing infrastructure is ready.

  ## Planned Features (Phase 8)
  - Local Whisper model via Rustler NIF
  - On-device processing (no network required)
  - Privacy-preserving transcription
  - Higher latency but zero API costs
  - Offline-capable operation
  - Multi-language support

  ## Alternative Providers
  Until Phase 8 implementation is complete, consider using:
  - `PrismaticAudio.STT.Providers.Deepgram` - Real-time WebSocket streaming
  - `PrismaticAudio.STT.Providers.AssemblyAI` - High-accuracy transcription

  ## Environment Setup (Future)
  Will require:
  - Rust toolchain for NIF compilation
  - Whisper model weights download
  - GPU support (optional, for faster inference)
  """
  @behaviour PrismaticAudio.STT.Behaviour

  require Logger

  @impl true
  @spec transcribe(term(), term(), term()) :: term()
  @doc """
  Executes transcribe.

iex> PrismaticAudio.STT.Providers.WhisperLocal.transcribe(arg_1, %{}, [])
    result

iex> PrismaticAudio.STT.Providers.WhisperLocal.transcribe(arg_2, %{}, [])
    result

iex> PrismaticAudio.STT.Providers.WhisperLocal.transcribe(arg_3, %{}, [])
    result
  """
  def transcribe(audio_data, config, _opts) do
    # Graceful degradation with informative error
    audio_size_kb = div(byte_size(audio_data), 1024)
    language = Map.get(config, :language, "unknown")

    Logger.info(
      "[WhisperLocal] Transcription requested but provider not yet implemented. " <>
        "Audio size: #{audio_size_kb}KB, Language: #{language}. " <>
        "This feature will be available in Phase 8 (Rust NIF implementation). " <>
        "Consider using Deepgram or AssemblyAI providers as alternatives."
    )

    {:error,
     {:not_implemented,
      %{
        phase: 8,
        feature: "local_whisper_transcription",
        alternatives: [:deepgram, :assembly_ai],
        audio_size_kb: audio_size_kb,
        requested_language: language,
        message:
          "Local Whisper transcription requires Rust NIF implementation (Phase 8). Use alternative providers."
      }}}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    # Provider is unhealthy until Phase 8 implementation
    # Return detailed status for monitoring dashboards
    Logger.debug("[WhisperLocal] Health check: Provider not yet implemented (Phase 8 pending)")

    {:ok, :unhealthy}
  end

  @impl true
  def provider_name, do: :whisper_local

  @doc """
  Returns implementation status and requirements.

  This function provides detailed information about what's needed
  to complete the Phase 8 implementation.
  """
  @spec implementation_status() :: map()
  def implementation_status do
    %{
      status: :pending,
      phase: 8,
      requirements: [
        "Rust toolchain and Rustler",
        "Whisper model weights",
        "Audio preprocessing pipeline",
        "GPU support (optional)"
      ],
      estimated_completion: "Q1 2026",
      alternatives: [
        %{provider: :deepgram, latency_ms: 150, cost: "paid"},
        %{provider: :assembly_ai, latency_ms: 300, cost: "paid"}
      ],
      benefits_when_complete: [
        "Zero API costs",
        "Complete privacy (on-device)",
        "Offline capability",
        "No network latency",
        "Full control over model"
      ]
    }
  end
end
