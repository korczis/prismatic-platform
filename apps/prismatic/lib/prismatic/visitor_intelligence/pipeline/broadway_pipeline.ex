defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline do
  @moduledoc """
  Broadway pipeline for visitor event processing.

  Handles high-throughput visitor tracking events with
  backpressure, batching, and fault tolerance.

  Stub implementation - full Broadway integration to be implemented in Phase 3.
  """

  @doc """
  Pushes a single event to the pipeline.
  """
  @spec push_event(map()) :: :ok | {:error, String.t()}
  def push_event(_event) do
    :ok
  end

  @doc """
  Pushes multiple events to the pipeline.
  """
  @spec push_events(list(map())) :: :ok | {:error, String.t()}
  def push_events(_events) do
    :ok
  end

  @doc """
  Gets the current pipeline status.
  """
  @spec status() :: map()
  def status do
    %{
      status: :stub,
      message: "Broadway pipeline not yet implemented"
    }
  end
end
