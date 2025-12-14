defmodule PrismaticDark.Telemetry.MetricsCollector do
  @moduledoc """
  Metrics collection for PrismaticDark educational activities.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_current_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @impl true
  def init(_opts) do
    {:ok, %{educational_events: 0, constraint_checks: 0}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      educational_events: state.educational_events,
      constraint_checks: state.constraint_checks,
      timestamp: DateTime.utc_now()
    }
    {:reply, metrics, state}
  end
end
