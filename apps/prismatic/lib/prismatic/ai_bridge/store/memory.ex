defmodule Prismatic.AIBridge.Store.Memory do
  @moduledoc """
  In-process `Prismatic.AIBridge.Store` implementation backed by an `Agent`.

  Deterministic and dependency-free — the store used by the vertical slice and
  unit/integration tests. Events are appended in order with a monotonic
  sequence; per-mission collections accumulate. State survives for the lifetime
  of the agent process (a real restart-durable store is the Ecto expansion).
  """

  @behaviour Prismatic.AIBridge.Store

  alias Prismatic.AIBridge.{Event, Mission}

  @empty %{missions: %{}, events: [], collections: %{}}

  @doc "Start a new in-memory store agent. Returns `{:ok, pid}`."
  @spec start_link(keyword()) :: {:ok, pid()}
  def start_link(_opts \\ []) do
    Agent.start_link(fn -> @empty end)
  end

  @impl true
  @spec put_mission(pid(), Mission.t()) :: :ok
  def put_mission(ref, %Mission{} = mission) do
    Agent.update(ref, fn state ->
      put_in(state, [:missions, mission.id], mission)
    end)
  end

  @impl true
  @spec fetch_mission(pid(), String.t()) :: {:ok, Mission.t()} | :error
  def fetch_mission(ref, mission_id) do
    Agent.get(ref, fn state -> Map.fetch(state.missions, mission_id) end)
  end

  @impl true
  @spec list_missions(pid()) :: [Mission.t()]
  def list_missions(ref) do
    Agent.get(ref, fn state -> Map.values(state.missions) end)
  end

  @impl true
  @spec append_event(pid(), Event.t()) :: :ok
  def append_event(ref, %Event{} = event) do
    Agent.update(ref, fn state ->
      seq = length(state.events)
      %{state | events: state.events ++ [%{event | sequence: seq}]}
    end)
  end

  @impl true
  @spec list_events(pid(), String.t()) :: [Event.t()]
  def list_events(ref, mission_id) do
    Agent.get(ref, fn state ->
      Enum.filter(state.events, fn e -> e.mission_id == mission_id end)
    end)
  end

  @impl true
  @spec put(pid(), String.t(), Prismatic.AIBridge.Store.collection(), term()) :: :ok
  def put(ref, mission_id, collection, item) do
    Agent.update(ref, fn state ->
      key = {mission_id, collection}
      existing = Map.get(state.collections, key, [])
      %{state | collections: Map.put(state.collections, key, existing ++ [item])}
    end)
  end

  @impl true
  @spec list(pid(), String.t(), Prismatic.AIBridge.Store.collection()) :: [term()]
  def list(ref, mission_id, collection) do
    Agent.get(ref, fn state -> Map.get(state.collections, {mission_id, collection}, []) end)
  end

  @doc """
  Replace an entire per-mission collection (impl-specific extension used by the
  orchestrator to overwrite claims with their verified versions). Not part of the
  minimal `Store` behaviour.
  """
  @spec replace(pid(), String.t(), Prismatic.AIBridge.Store.collection(), [term()]) :: :ok
  def replace(ref, mission_id, collection, items) when is_list(items) do
    Agent.update(ref, fn state ->
      %{state | collections: Map.put(state.collections, {mission_id, collection}, items)}
    end)
  end
end
