defmodule Prismatic.Simulation.SnapshotTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.Snapshot
  alias Prismatic.Simulation.SnapshotStore.InMemory
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  defp state(seq) do
    %State{State.new("sim", RNG.seed(1), %{counter: seq}) | sequence: seq}
  end

  test "build captures the sequence and a verifiable hash" do
    snap = Snapshot.build(state(4))
    assert snap.sequence == 4
    assert :ok = Snapshot.verify(snap)
  end

  test "verify rejects a tampered state" do
    snap = Snapshot.build(state(4))
    corrupt = %Snapshot{snap | state: %State{snap.state | data: %{counter: 999}}}
    assert {:error, err} = Snapshot.verify(corrupt)
    assert err.type == :snapshot_corrupt
  end

  test "verify rejects a sequence/state mismatch" do
    snap = Snapshot.build(state(4))
    corrupt = %Snapshot{snap | sequence: 5}
    assert {:error, err} = Snapshot.verify(corrupt)
    assert err.type == :snapshot_corrupt
  end

  test "in-memory store returns the latest snapshot at or before a sequence" do
    {:ok, store} = InMemory.new()
    {:ok, _} = InMemory.save(store, Snapshot.build(state(2)))
    {:ok, _} = InMemory.save(store, Snapshot.build(state(5)))

    assert {:ok, %Snapshot{sequence: 5}} = InMemory.load_latest(store, "sim")
    assert {:ok, %Snapshot{sequence: 2}} = InMemory.load_at_or_before(store, "sim", 3)
    assert {:ok, nil} = InMemory.load_at_or_before(store, "sim", 1)
  end

  test "deleting snapshots does not destroy replayability" do
    {:ok, sim} = Simulation.create_simulation(CounterScenario, seed: 1)
    {:ok, sim, _} = Simulation.execute(sim, %{id: "c1", type: :increment})
    {:ok, _snap, sim} = Simulation.create_snapshot(sim)

    {mod, handle} = sim.snapshot_store
    :ok = mod.delete_all(handle, sim.simulation.id)

    # With no snapshot, replay falls back to genesis + full event history.
    {:ok, replayed} = Simulation.replay(sim)
    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
  end
end
