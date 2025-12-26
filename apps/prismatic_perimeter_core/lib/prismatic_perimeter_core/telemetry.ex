defmodule PrismaticPerimeterCore.Telemetry do
  @moduledoc """
  Telemetry module for the Perimeter Core.
  """

  @spec execute(list(), map()) :: :ok
  def execute(_event, _measurements) do
    :ok
  end

  @spec execute(list(), map(), map()) :: :ok
  def execute(_event, _measurements, _metadata) do
    :ok
  end

  @doc """
  Emit a telemetry event (alias for execute/3).
  """
  @spec emit(atom() | list(), map(), map()) :: :ok
  def emit(event, measurements, metadata) when is_atom(event) do
    execute([event], measurements, metadata)
  end

  def emit(event, measurements, metadata) when is_list(event) do
    execute(event, measurements, metadata)
  end
end
