defmodule PrismaticAudio do
  @moduledoc """
  PrismaticAudio - Isolated Speech-to-Text processing system.

  Provides real-time audio transcription via hybrid multi-provider routing:
  - Cloud providers: Deepgram, AssemblyAI (primary, < 150ms P50 latency)
  - Local fallback: Whisper via Rustler NIF (privacy-preserving)

  ## SLOs
  - Latency: P50 ≤ 150ms (cloud), P95 ≤ 600ms
  - Reliability: 24h soak, fatal rate < 0.1%
  - Accuracy: Czech WER ≤ 12% (office), ≤ 8% (quiet)
  """

  @doc """
  Returns the application health status.
  """
  @spec health() :: term()
  def health do
    started_at =
      Application.get_env(:prismatic_audio, :started_at, System.monotonic_time(:millisecond))

    uptime_ms = System.monotonic_time(:millisecond) - started_at

    %{
      status: :ok,
      app: :prismatic_audio,
      version: Application.spec(:prismatic_audio, :vsn) |> to_string(),
      uptime_ms: uptime_ms
    }
  end
end
