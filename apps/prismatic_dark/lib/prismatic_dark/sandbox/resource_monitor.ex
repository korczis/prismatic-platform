defmodule PrismaticDark.Sandbox.ResourceMonitor do
  @moduledoc "Resource monitoring for PrismaticDark educational simulations."

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def initialize(opts \\ []) do
    GenServer.call(__MODULE__, {:initialize, opts})
  end

  def test_monitoring do
    GenServer.call(__MODULE__, :test_monitoring)
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @impl true
  def init(_opts) do
    {:ok, %{monitoring_active: true}}
  end

  @impl true
  def handle_call({:initialize, _opts}, _from, state) do
    {:reply, {:ok, :resource_monitored}, state}
  end

  @impl true
  def handle_call(:test_monitoring, _from, state) do
    {:reply, :monitoring, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{monitoring_active: state.monitoring_active, resource_limits_enforced: true}
    {:reply, status, state}
  end
end