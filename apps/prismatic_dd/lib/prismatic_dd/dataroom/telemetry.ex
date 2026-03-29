defmodule PrismaticDd.Dataroom.Telemetry do
  @moduledoc """
  Telemetry instrumentation for DD dataroom operations.

  Emits telemetry events consistent with Prismatic platform patterns.

  ## Events

  - `[:prismatic_dd, :dataroom, :deal_create, :start | :stop | :exception]`
  - `[:prismatic_dd, :dataroom, :document_register, :start | :stop | :exception]`
  - `[:prismatic_dd, :dataroom, :question_receive, :start | :stop | :exception]`
  - `[:prismatic_dd, :dataroom, :draft_create, :start | :stop | :exception]`
  - `[:prismatic_dd, :dataroom, :checklist_compute, :start | :stop | :exception]`
  """

  require Logger

  @doc """
  Wraps a function with telemetry start/stop/exception events.

  ## Examples

      PrismaticDd.Dataroom.Telemetry.span(:deal_create, %{actor: "korczis"}, fn ->
        # ... operation ...
        {:ok, deal}
      end)

  """
  @spec span(atom(), map(), (-> result)) :: result when result: var
  def span(operation, metadata, fun) when is_atom(operation) and is_function(fun, 0) do
    :telemetry.span(
      [:prismatic_dd, :dataroom, operation],
      metadata,
      fn ->
        result = fun.()
        {result, metadata}
      end
    )
  end

  @doc """
  Emits a single telemetry event.
  """
  @spec emit(atom(), map(), map()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic_dd, :dataroom, event_name],
      measurements,
      metadata
    )
  end
end
