defmodule Prismatic.Simulation.EventStreamContract do
  @moduledoc """
  Shared contract tests every `Prismatic.Simulation.EventStream` adapter must
  pass. A test module `use`s this and defines `new_store/0`, returning
  `{adapter_module, handle}` for a fresh, isolated store.
  """

  defmacro __using__(_opts) do
    quote do
      alias Prismatic.Simulation.Event

      defp build_event(sim_id, sequence, command_id \\ nil) do
        {:ok, event} =
          Event.new(%{
            id: "evt-#{sequence}",
            simulation_id: sim_id,
            sequence: sequence,
            type: :contract_event,
            command_id: command_id
          })

        event
      end

      test "latest_sequence starts at 0 for an unknown simulation" do
        {mod, store} = new_store()
        assert {:ok, 0} = mod.latest_sequence(store, "sim-unknown")
      end

      test "append then load round-trips events in order" do
        {mod, store} = new_store()
        events = [build_event("s1", 1, "c1"), build_event("s1", 2, "c1")]

        assert {:ok, ^events} = mod.append(store, "s1", 0, events)
        assert {:ok, loaded} = mod.load(store, "s1", 1)
        assert Enum.map(loaded, & &1.sequence) == [1, 2]
        assert {:ok, 2} = mod.latest_sequence(store, "s1")
      end

      test "load honors the from_sequence boundary" do
        {mod, store} = new_store()
        {:ok, _} = mod.append(store, "s1", 0, [build_event("s1", 1), build_event("s1", 2)])
        {:ok, _} = mod.append(store, "s1", 2, [build_event("s1", 3)])

        assert {:ok, loaded} = mod.load(store, "s1", 2)
        assert Enum.map(loaded, & &1.sequence) == [2, 3]
      end

      test "append rejects a mismatched expected_sequence" do
        {mod, store} = new_store()
        {:ok, _} = mod.append(store, "s1", 0, [build_event("s1", 1)])

        assert {:error, err} = mod.append(store, "s1", 0, [build_event("s1", 2)])
        assert err.type == :stale_sequence
      end

      test "append rejects non-contiguous sequences" do
        {mod, store} = new_store()
        assert {:error, err} = mod.append(store, "s1", 0, [build_event("s1", 2)])
        assert err.type == :event_sequence_gap
      end

      test "append rejects events from a different simulation" do
        {mod, store} = new_store()
        assert {:error, err} = mod.append(store, "s1", 0, [build_event("other", 1)])
        assert err.type == :invalid_simulation
      end

      test "append rejects a duplicate command id" do
        {mod, store} = new_store()
        {:ok, _} = mod.append(store, "s1", 0, [build_event("s1", 1, "cmd-1")])

        assert {:error, err} = mod.append(store, "s1", 1, [build_event("s1", 2, "cmd-1")])
        assert err.type == :duplicate_command
      end

      test "command_seen? reflects committed command ids" do
        {mod, store} = new_store()
        refute mod.command_seen?(store, "s1", "cmd-1")
        {:ok, _} = mod.append(store, "s1", 0, [build_event("s1", 1, "cmd-1")])
        assert mod.command_seen?(store, "s1", "cmd-1")
      end

      test "stores are isolated across instances" do
        {mod, store_a} = new_store()
        {_mod, store_b} = new_store()
        {:ok, _} = mod.append(store_a, "s1", 0, [build_event("s1", 1)])

        assert {:ok, 1} = mod.latest_sequence(store_a, "s1")
        assert {:ok, 0} = mod.latest_sequence(store_b, "s1")
      end
    end
  end
end
