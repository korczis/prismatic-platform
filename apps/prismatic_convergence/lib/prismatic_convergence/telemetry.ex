defmodule PrismaticConvergence.Telemetry do
  @moduledoc """
  Telemetry event handler for convergence pipelines.

  Emits events under the `[:prismatic_convergence, ...]` prefix:

  ## Pipeline lifecycle events

  - `[:prismatic_convergence, :pipeline, :start]` - Pipeline execution begins
  - `[:prismatic_convergence, :pipeline, :stop]` - Pipeline execution completes
  - `[:prismatic_convergence, :pipeline, :exception]` - Pipeline-level exception

  ## Stage-level events

  - `[:prismatic_convergence, :pipeline, :stage, :start]` - Stage execution begins
  - `[:prismatic_convergence, :pipeline, :stage, :stop]` - Stage execution completes
  - `[:prismatic_convergence, :pipeline, :stage, :exception]` - Stage raises exception
  """

  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    events = [
      [:prismatic_convergence, :pipeline, :start],
      [:prismatic_convergence, :pipeline, :stop],
      [:prismatic_convergence, :pipeline, :exception],
      [:prismatic_convergence, :pipeline, :stage, :start],
      [:prismatic_convergence, :pipeline, :stage, :stop],
      [:prismatic_convergence, :pipeline, :stage, :exception]
    ]

    :telemetry.attach_many(
      "prismatic-convergence-telemetry",
      events,
      &__MODULE__.handle_event/4,
      %{}
    )

    {:ok, %{attached_events: events}}
  end

  @doc false
  @spec handle_event([atom()], map(), map(), map()) :: :ok
  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end
