defmodule Prismatic.Simulation.SnapshotStoreTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.SnapshotStore
  alias Prismatic.Simulation.SnapshotStore.InMemory

  describe "callback contract" do
    test "declares save, both loads, and delete_all" do
      callbacks = SnapshotStore.behaviour_info(:callbacks)

      for expected <- [
            {:save, 2},
            {:load_latest, 2},
            {:load_at_or_before, 3},
            {:delete_all, 2}
          ] do
        assert expected in callbacks, "missing callback #{inspect(expected)}"
      end
    end

    # load_at_or_before/3 is what makes bounded replay possible: without it a
    # replay to sequence N would have to start from genesis every time.
    test "load_at_or_before/3 is part of the contract, not an adapter extra" do
      assert {:load_at_or_before, 3} in SnapshotStore.behaviour_info(:callbacks)
    end

    test "no callback is optional" do
      assert SnapshotStore.behaviour_info(:optional_callbacks) == []
    end
  end

  describe "the in-memory adapter" do
    test "declares the behaviour and exports every callback" do
      Code.ensure_loaded!(InMemory)

      behaviours =
        InMemory.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert SnapshotStore in behaviours

      for {fun, arity} <- SnapshotStore.behaviour_info(:callbacks) do
        assert function_exported?(InMemory, fun, arity),
               "InMemory is missing #{fun}/#{arity}"
      end
    end
  end
end
