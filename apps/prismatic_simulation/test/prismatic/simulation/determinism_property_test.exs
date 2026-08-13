defmodule Prismatic.Simulation.DeterminismPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Simulation
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.StateHash

  defp command_gen do
    StreamData.one_of([
      StreamData.map(StreamData.integer(1..5), fn by ->
        %{type: :increment, payload: %{by: by}}
      end),
      StreamData.map(StreamData.integer(1..5), fn by ->
        %{type: :decrement, payload: %{by: by}}
      end),
      StreamData.constant(%{type: :draw_random_integer, payload: %{min: 1, max: 100}}),
      StreamData.map(StreamData.integer(1..5), fn by ->
        %{type: :advance_time, payload: %{by: by}}
      end)
    ])
  end

  defp run(seed, commands) do
    {:ok, sim} = Simulation.create_simulation(CounterScenario, seed: seed)

    commands
    |> Enum.with_index(1)
    |> Enum.reduce(sim, fn {attrs, i}, acc ->
      {:ok, next, _} = Simulation.execute(acc, Map.put(attrs, :id, "c#{i}"))
      next
    end)
  end

  property "same seed and command sequence yield the same final state hash" do
    check all(commands <- StreamData.list_of(command_gen(), max_length: 25)) do
      a = run(1234, commands)
      b = run(1234, commands)
      assert StateHash.equal?(Simulation.state_hash(a), Simulation.state_hash(b))
    end
  end

  property "replaying the committed history reproduces the final state" do
    check all(commands <- StreamData.list_of(command_gen(), max_length: 25)) do
      sim = run(4321, commands)
      {:ok, replayed} = Simulation.replay(sim)
      assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
    end
  end

  property "the event stream is always contiguous starting at sequence 1" do
    check all(commands <- StreamData.list_of(command_gen(), max_length: 25)) do
      sim = run(555, commands)
      {mod, handle} = sim.event_store
      {:ok, events} = mod.load(handle, sim.simulation.id, 1)
      sequences = Enum.map(events, & &1.sequence)
      assert sequences == Enum.to_list(1..length(events))
    end
  end

  property "snapshot at any prefix plus suffix equals full replay" do
    check all(
            commands <- StreamData.list_of(command_gen(), min_length: 2, max_length: 20),
            split <- StreamData.integer(1..(length(commands) - 1))
          ) do
      {:ok, sim} = Simulation.create_simulation(CounterScenario, seed: 909)
      {prefix, suffix} = Enum.split(commands, split)

      sim = apply_commands(sim, prefix, 1)
      {:ok, _snap, sim} = Simulation.create_snapshot(sim)
      sim = apply_commands(sim, suffix, split + 1)

      {:ok, replayed} = Simulation.replay(sim)
      assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
    end
  end

  defp apply_commands(sim, commands, start_index) do
    commands
    |> Enum.with_index(start_index)
    |> Enum.reduce(sim, fn {attrs, i}, acc ->
      {:ok, next, _} = Simulation.execute(acc, Map.put(attrs, :id, "c#{i}"))
      next
    end)
  end
end
