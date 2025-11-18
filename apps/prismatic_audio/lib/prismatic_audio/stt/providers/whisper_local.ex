defmodule PrismaticAudio.STT.Providers.WhisperLocal do
  @moduledoc """
  Local Whisper STT provider (stub for Phase 8).

  This is a placeholder implementation that will be completed in Phase 8
  when Rust NIF audio processing is implemented.

  ## Future Implementation
  - Local Whisper model via Rustler NIF
  - On-device processing (no network required)
  - Privacy-preserving
  - Higher latency but no API costs
  """
  @behaviour PrismaticAudio.STT.Behaviour

  require Logger

  @impl true
  @spec transcribe(term(), term(), term()) :: term()
  def transcribe(_audio_data, _config, _opts) do
    # Stub implementation - will be completed in Phase 8
    Logger.debug("WhisperLocal transcribe called (stub)")
    {:error, :not_implemented}
  end

  @impl true
  @spec health_check() :: term()
  def health_check do
    # Stub is always unhealthy since it's not implemented yet
    {:ok, :unhealthy}
  end

  @impl true
  def provider_name, do: :whisper_local
end
