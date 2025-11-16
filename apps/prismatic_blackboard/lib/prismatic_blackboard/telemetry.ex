defmodule PrismaticBlackboard.Telemetry do
  @moduledoc """
  Telemetry for Blackboard System.
  """

  def execute(_event, _measurements \\ %{}, _metadata \\ %{}), do: :ok
  def measure(event, fun, metadata \\ %{}) do
    start_time = System.monotonic_time(:nanosecond)
    try do
      result = fun.()
      end_time = System.monotonic_time(:nanosecond)
      duration = end_time - start_time
      execute(event, %{duration: duration}, metadata)
      result
    rescue
      e ->
      execute(event, %{duration: 0}, Map.put(metadata, :error, inspect(e)))
      reraise e, __STACKTRACE__
    end
  end
  def get_stats(), do: %{}
end