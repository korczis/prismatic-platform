defmodule Prismatic.Simulation.SnapshotStore.InMemoryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.Snapshot
  alias Prismatic.Simulation.SnapshotStore.InMemory
  alias Prismatic.Simulation.State

  defp store do
    {:ok, store} = InMemory.new()
    store
  end

  defp snapshot(sim_id, sequence) do
    state = %State{
      State.new(sim_id, RNG.seed(1), %{counter: sequence})
      | sequence: sequence
    }

    Snapshot.build(state)
  end

  describe "new/0" do
    test "allocates a fresh, isolated table each time" do
      a = store()
      b = store()

      refute a.tid == b.tid

      {:ok, _} = InMemory.save(a, snapshot("sim", 1))

      assert {:ok, nil} = InMemory.load_latest(b, "sim")
    end
  end

  describe "save/2 and load_latest/2" do
    test "an empty store returns nil rather than an error" do
      assert {:ok, nil} = InMemory.load_latest(store(), "sim")
    end

    test "round-trips a snapshot" do
      s = store()
      snap = snapshot("sim", 3)

      assert {:ok, ^snap} = InMemory.save(s, snap)
      assert {:ok, ^snap} = InMemory.load_latest(s, "sim")
    end

    test "returns the highest sequence regardless of insertion order" do
      s = store()

      for seq <- [3, 1, 5, 2] do
        {:ok, _} = InMemory.save(s, snapshot("sim", seq))
      end

      assert {:ok, %Snapshot{sequence: 5}} = InMemory.load_latest(s, "sim")
    end

    test "saving the same sequence twice overwrites rather than duplicating" do
      s = store()
      {:ok, _} = InMemory.save(s, snapshot("sim", 1))
      replacement = snapshot("sim", 1)
      {:ok, _} = InMemory.save(s, replacement)

      assert {:ok, ^replacement} = InMemory.load_latest(s, "sim")
    end

    test "simulations do not see each other's snapshots" do
      s = store()
      {:ok, _} = InMemory.save(s, snapshot("sim-a", 9))

      assert {:ok, nil} = InMemory.load_latest(s, "sim-b")
      assert {:ok, %Snapshot{sequence: 9}} = InMemory.load_latest(s, "sim-a")
    end
  end

  # This is what makes replay bounded: to rebuild state at sequence N you start
  # from the newest snapshot at or before N, not from genesis.
  describe "load_at_or_before/3" do
    setup do
      s = store()
      for seq <- [1, 4, 7], do: {:ok, _} = InMemory.save(s, snapshot("sim", seq))
      %{store: s}
    end

    test "returns the newest snapshot not newer than the bound", %{store: s} do
      assert {:ok, %Snapshot{sequence: 4}} = InMemory.load_at_or_before(s, "sim", 6)
    end

    test "an exact match is inclusive", %{store: s} do
      assert {:ok, %Snapshot{sequence: 4}} = InMemory.load_at_or_before(s, "sim", 4)
    end

    test "returns nil when every snapshot is newer than the bound", %{store: s} do
      assert {:ok, nil} = InMemory.load_at_or_before(s, "sim", 0)
    end

    test "a bound beyond the newest returns the newest", %{store: s} do
      assert {:ok, %Snapshot{sequence: 7}} = InMemory.load_at_or_before(s, "sim", 100)
    end
  end

  describe "delete_all/2" do
    test "removes only the named simulation's snapshots" do
      s = store()
      {:ok, _} = InMemory.save(s, snapshot("sim-a", 1))
      {:ok, _} = InMemory.save(s, snapshot("sim-b", 1))

      assert :ok = InMemory.delete_all(s, "sim-a")

      assert {:ok, nil} = InMemory.load_latest(s, "sim-a")
      assert {:ok, %Snapshot{}} = InMemory.load_latest(s, "sim-b")
    end

    test "deleting from an empty store is not an error" do
      assert :ok = InMemory.delete_all(store(), "never-existed")
    end
  end
end
