defmodule PrismaticTelemetry do
  @moduledoc """
  PrismaticTelemetry provides telemetry infrastructure for the Prismatic Platform.

  This module handles metrics collection, event tracking, and performance monitoring
  across all platform components.
  """

  @doc """
  Emit a telemetry event with metadata.
  """
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic | List.wrap(event_name)],
      measurements,
      metadata
    )
  end

  @doc """
  Emit a counter event.
  """
  def counter(event_name, value \\ 1, metadata \\ %{}) do
    emit(event_name, %{count: value}, metadata)
  end

  @doc """
  Emit a timing event.
  """
  def timing(event_name, duration_ms, metadata \\ %{}) do
    emit(event_name, %{duration: duration_ms}, metadata)
  end

  @doc """
  Emit a gauge event.
  """
  def gauge(event_name, value, metadata \\ %{}) do
    emit(event_name, %{value: value}, metadata)
  end

  @doc """
  Measure function execution time and emit timing event.
  """
  def measure(event_name, metadata \\ %{}, fun) when is_function(fun) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = fun.()
      duration = System.monotonic_time(:millisecond) - start_time
      timing(event_name, duration, metadata)
      result
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time
        timing(event_name, duration, Map.put(metadata, :error, true))
        reraise error, __STACKTRACE__
    end
  end
end
