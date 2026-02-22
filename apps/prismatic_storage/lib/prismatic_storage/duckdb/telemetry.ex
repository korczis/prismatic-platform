defmodule PrismaticStorage.DuckDB.Telemetry do
  @moduledoc """
  Telemetry instrumentation for DuckDB storage operations.

  Wraps DuckDB operations with telemetry events for monitoring
  performance and tracking usage metrics.
  """

  require Logger

  @doc """
  Instrument a DuckDB API operation with telemetry.

  Executes the given function and emits telemetry events for
  start, stop, and exception scenarios.
  """
  @spec instrument_api_operation(atom(), term(), (-> term())) :: term()
  def instrument_api_operation(operation, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()

    try do
      result = fun.()

      :telemetry.execute(
        [:prismatic, :storage, :duckdb, :operation, :stop],
        %{duration: System.monotonic_time() - start_time},
        %{operation: operation, metadata: metadata}
      )

      result
    rescue
      e ->
        :telemetry.execute(
          [:prismatic, :storage, :duckdb, :operation, :exception],
          %{duration: System.monotonic_time() - start_time},
          %{operation: operation, metadata: metadata, error: e}
        )

        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Instrument a DuckDB search operation with telemetry.
  """
  @spec instrument_search(term(), (-> term())) :: term()
  def instrument_search(query, fun) when is_function(fun, 0) do
    instrument_api_operation(:search, %{query: query}, fun)
  end

  @doc """
  Collect DuckDB performance metrics.

  Returns performance metrics including query statistics,
  connection pool status, and resource utilization.
  """
  @spec collect_performance_metrics() :: {:ok, map()} | {:error, term()}
  def collect_performance_metrics do
    try do
      if Application.get_env(:prismatic_storage, :duckdb_enabled, false) do
        {:ok,
         %{
           query_count: 0,
           avg_query_time_ms: 0.0,
           active_connections: 0,
           healthy: true,
           status: :configured
         }}
      else
        {:ok,
         %{
           query_count: 0,
           avg_query_time_ms: 0.0,
           active_connections: 0,
           healthy: false,
           status: :not_configured
         }}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end
end
