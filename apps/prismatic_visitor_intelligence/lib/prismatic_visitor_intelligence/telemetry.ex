defmodule PrismaticVisitorIntelligence.Telemetry do
  @moduledoc """
  Telemetry module for Visitor Intelligence metrics.

  Provides telemetry event emission and metric tracking for:
  - Engagement scores
  - Intent scores
  - Session metrics
  - Enrichment performance
  """

  require Logger

  @prefix [:prismatic_visitor_intelligence]

  @doc """
  Emit a score metric event.
  """
  @spec emit_score(atom(), float()) :: :ok
  def emit_score(type, score) when is_atom(type) and is_number(score) do
    :telemetry.execute(
      @prefix ++ [:score, type],
      %{value: score},
      %{type: type, timestamp: DateTime.utc_now()}
    )
  end

  @doc """
  Emit a session event.
  """
  @spec emit_session_event(atom(), map()) :: :ok
  def emit_session_event(event_type, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:session, event_type],
      %{count: 1},
      Map.merge(metadata, %{timestamp: DateTime.utc_now()})
    )
  end

  @doc """
  Emit enrichment timing.
  """
  @spec emit_enrichment_timing(atom(), non_neg_integer()) :: :ok
  def emit_enrichment_timing(provider, duration_ms) do
    :telemetry.execute(
      @prefix ++ [:enrichment, :timing],
      %{duration_ms: duration_ms},
      %{provider: provider, timestamp: DateTime.utc_now()}
    )
  end

  @doc """
  Measure function execution time and emit telemetry.
  """
  @spec measure(atom(), (-> result)) :: result when result: term()
  def measure(operation, fun) when is_atom(operation) and is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      @prefix ++ [:operation, operation],
      %{duration_us: duration},
      %{timestamp: DateTime.utc_now()}
    )

    result
  end
end
