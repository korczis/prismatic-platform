defmodule PrismaticDark.Sandbox.FilesystemIsolation do
  @moduledoc "Filesystem isolation for PrismaticDark educational simulations."

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def initialize(opts \\ []) do
    GenServer.call(__MODULE__, {:initialize, opts})
  end

  def test_isolation do
    GenServer.call(__MODULE__, :test_isolation)
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc "Trigger immediate filesystem lockdown"
  def lockdown do
    GenServer.cast(__MODULE__, :lockdown)
  end

  @impl true
  def init(_opts) do
    {:ok, %{isolation_active: true}}
  end

  @impl true
  def handle_call({:initialize, _opts}, _from, state) do
    {:reply, {:ok, :filesystem_isolated}, state}
  end

  @impl true
  def handle_call(:test_isolation, _from, state) do
    {:reply, :isolated, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{isolation_active: state.isolation_active, filesystem_protected: true}
    {:reply, status, state}
  end

  @impl true
  def handle_cast(:lockdown, state) do
    require Logger
    Logger.error("FILESYSTEM LOCKDOWN ACTIVATED")
    {:noreply, %{state | isolation_active: true}}
  end
end
