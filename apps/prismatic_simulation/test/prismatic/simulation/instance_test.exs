defmodule Prismatic.Simulation.InstanceTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.EventStream.InMemory, as: EventStore
  alias Prismatic.Simulation.Instance
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.Simulation
  alias Prismatic.Simulation.SnapshotStore.InMemory, as: SnapshotStore
  alias Prismatic.Simulation.State

  defp build do
    {:ok, events} = EventStore.new()
    {:ok, snapshots} = SnapshotStore.new()

    %Instance{
      simulation: %Simulation{id: "s1", scenario: SomeScenario, seed: 1},
      state: State.new("s1", RNG.seed(1)),
      event_store: {EventStore, events},
      snapshot_store: {SnapshotStore, snapshots}
    }
  end

  describe "structure" do
    test "bundles metadata, state and both store bindings" do
      instance = build()

      assert %Simulation{id: "s1"} = instance.simulation
      assert %State{simulation_id: "s1"} = instance.state
      assert {EventStore, _handle} = instance.event_store
      assert {SnapshotStore, _handle} = instance.snapshot_store
    end

    test "snapshot_every defaults to nil, meaning no automatic snapshots" do
      assert build().snapshot_every == nil
    end

    test "simulation, state and both stores are enforced" do
      assert_raise ArgumentError, fn ->
        struct!(Instance, %{simulation: nil, state: nil, event_store: nil})
      end
    end
  end

  # There is no registry and no process: an instance is a plain value the caller
  # threads. That is what makes concurrent simulations isolated for free, so it
  # is worth pinning rather than assuming.
  describe "process-free isolation" do
    test "two instances hold independent store handles" do
      a = build()
      b = build()

      {_mod, a_handle} = a.event_store
      {_mod, b_handle} = b.event_store

      refute a_handle == b_handle
    end

    test "an instance carries no PIDs" do
      instance = build()

      refute is_pid(instance.simulation)
      refute is_pid(instance.state)

      for {_mod, handle} <- [instance.event_store, instance.snapshot_store] do
        refute is_pid(handle)
      end
    end

    test "updating one instance's state leaves the other untouched" do
      original = build()
      advanced = %{original | state: %{original.state | sequence: 5}}

      assert original.state.sequence == 0
      assert advanced.state.sequence == 5
    end
  end
end
