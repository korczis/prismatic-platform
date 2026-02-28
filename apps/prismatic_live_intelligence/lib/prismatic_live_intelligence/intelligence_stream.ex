defmodule PrismaticLiveIntelligence.IntelligenceStream do
  @moduledoc """
  Real-time intelligence stream processing using Broadway and GenStage.

  Manages data stream ingestion and processing for:
  - OSINT Stream: Social media, news, dark web monitoring
  - DD Stream: Entity changes, new registrations, compliance updates
  - Security Stream: Threat intelligence, vulnerability feeds
  - Market Stream: Competitive intelligence, industry changes

  Architecture:
  - Broadway pipeline for high-throughput processing
  - GenStage producers for stream ingestion
  - Configurable batchers for correlation and notification
  """

  alias PrismaticLiveIntelligence.IntelligenceStream.{
    OSINTStream,
    DDStream,
    SecurityStream,
    MarketStream
  }

  @doc """
  Start monitoring specific data stream type.
  """
  @spec start_monitoring(atom(), map()) :: {:ok, pid()} | {:error, term()}
  def start_monitoring(stream_type, config) do
    case stream_type do
      :osint -> OSINTStream.start_link(config)
      :dd -> DDStream.start_link(config)
      :security -> SecurityStream.start_link(config)
      :market -> MarketStream.start_link(config)
      _ -> {:error, {:unknown_stream_type, stream_type}}
    end
  end

  @doc """
  Stop monitoring data stream.
  """
  @spec stop_monitoring(pid()) :: :ok
  def stop_monitoring(stream_pid) when is_pid(stream_pid) do
    if Process.alive?(stream_pid) do
      GenServer.stop(stream_pid, :normal)
    end

    :ok
  end
end