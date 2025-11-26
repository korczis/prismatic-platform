defmodule Prismatic.Orchestrator.SessionCoordinator do
  @moduledoc """
  Session coordinator GenServer - STUB for testing.

  This is a minimal stub implementation for Phase 1 contract testing.
  Full implementation will be completed in Phase 2 (BRAVO SQUAD).

  Mission: DELTA SQUAD D2 - Contract Testing Infrastructure
  Date: 2025-11-26
  Status: STUB (Phase 2 implementation pending)
  """

  use GenServer

  require Logger

  @doc """
  Start a session coordinator for the given session_id.

  This is a stub implementation that does nothing except respond to basic GenServer calls.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    name = Keyword.get(opts, :name)

    Logger.debug("Starting SessionCoordinator stub for session #{session_id}")

    case name do
      nil -> GenServer.start_link(__MODULE__, session_id, [])
      name -> GenServer.start_link(__MODULE__, session_id, name: name)
    end
  end

  @impl GenServer
  def init(session_id) do
    {:ok, %{session_id: session_id}}
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl GenServer
  def handle_call(_msg, _from, state) do
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_cast(_msg, state) do
    {:noreply, state}
  end
end
