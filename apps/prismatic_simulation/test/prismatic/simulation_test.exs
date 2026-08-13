defmodule Prismatic.SimulationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation
  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.StateHash

  defp new_sim(opts \\ []) do
    {:ok, sim} = Simulation.create_simulation(CounterScenario, Keyword.merge([seed: 1], opts))
    sim
  end

  defp run(sim, commands) do
    commands
    |> Enum.with_index(1)
    |> Enum.reduce(sim, fn {attrs, i}, acc ->
      {:ok, next, _events} = Simulation.execute(acc, Map.put_new(attrs, :id, "c#{i}"))
      next
    end)
  end

  test "create starts a running simulation with genesis events" do
    sim = new_sim()
    assert sim.simulation.status == :running
    assert sim.state.sequence == 2
    assert sim.state.data == %{counter: 0, draws: []}
  end

  test "a valid command emits events and advances state" do
    sim = new_sim()
    {:ok, sim, events} = Simulation.execute(sim, %{id: "c1", type: :increment, payload: %{by: 3}})

    assert [%{type: :counter_incremented, sequence: 3}] = events
    assert sim.state.data.counter == 3
    assert sim.state.sequence == 3
  end

  test "same seed and command sequence produce the same final state hash" do
    commands = [
      %{type: :increment},
      %{type: :draw_random_integer, payload: %{min: 1, max: 100}},
      %{type: :advance_time, payload: %{by: 5}},
      %{type: :decrement}
    ]

    a = run(new_sim(seed: 77), commands)
    b = run(new_sim(seed: 77), commands)
    assert StateHash.equal?(Simulation.state_hash(a), Simulation.state_hash(b))
  end

  test "different seeds diverge on random draws" do
    commands = [%{type: :draw_random_integer, payload: %{min: 1, max: 1_000_000}}]
    a = run(new_sim(seed: 1), commands)
    b = run(new_sim(seed: 2), commands)
    refute a.state.data.draws == b.state.data.draws
  end

  test "an invalid command does not mutate state or the stream" do
    sim = new_sim()
    {mod, handle} = sim.event_store
    {:ok, before_seq} = mod.latest_sequence(handle, sim.simulation.id)

    assert {:error, err} = Simulation.execute(sim, %{id: "c1", type: :nonsense})
    assert err.type == :invalid_command

    assert {:ok, ^before_seq} = mod.latest_sequence(handle, sim.simulation.id)
  end

  test "a duplicate command id is rejected without emitting new events" do
    sim = new_sim()
    {:ok, sim, _} = Simulation.execute(sim, %{id: "dup", type: :increment})

    assert {:error, err} = Simulation.execute(sim, %{id: "dup", type: :increment})
    assert err.type == :duplicate_command
    assert sim.state.data.counter == 1
  end

  test "a stale expected_sequence is rejected" do
    sim = new_sim()

    {:ok, command} =
      Command.new(%{
        id: "c1",
        simulation_id: sim.simulation.id,
        type: :increment,
        expected_sequence: 999
      })

    assert {:error, err} = Simulation.execute(sim, command)
    assert err.type == :stale_sequence
  end

  test "a command for a different simulation is rejected" do
    sim = new_sim()

    {:ok, command} =
      Command.new(%{id: "c1", simulation_id: "some-other-sim", type: :increment})

    assert {:error, err} = Simulation.execute(sim, command)
    assert err.type == :invalid_simulation
  end

  test "full replay reconstructs the current state" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}, %{type: :decrement}])

    {:ok, replayed} = Simulation.replay(sim)
    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
    assert replayed.data.counter == 1
  end

  test "bounded replay reconstructs intermediate state" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}, %{type: :increment}])
    # genesis occupies sequences 1..2; first increment is sequence 3.
    {:ok, at_three} = Simulation.replay_to(sim, 3)
    assert at_three.data.counter == 1
    assert at_three.sequence == 3
  end

  test "snapshot plus event suffix equals full replay" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}])
    {:ok, _snap, sim} = Simulation.create_snapshot(sim)
    {:ok, sim, _} = Simulation.execute(sim, %{id: "suffix", type: :increment})

    {:ok, replayed} = Simulation.replay(sim)
    assert replayed.data.counter == 3
    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
  end

  test "lifecycle transitions are event-driven and gated" do
    sim = new_sim()

    {:ok, paused} = Simulation.pause(sim)
    assert paused.state.status == :paused
    assert {:error, err} = Simulation.execute(paused, %{id: "c1", type: :increment})
    assert err.type == :invalid_transition

    {:ok, resumed} = Simulation.resume(paused)
    assert resumed.state.status == :running
    {:ok, resumed, _} = Simulation.execute(resumed, %{id: "c1", type: :increment})
    assert resumed.state.data.counter == 1

    {:ok, completed} = Simulation.complete(resumed)
    assert completed.state.status == :completed
    assert {:error, terminal} = Simulation.complete(completed)
    assert terminal.type == :invalid_transition
  end

  test "lifecycle transitions survive replay" do
    sim = new_sim()
    {:ok, sim} = Simulation.pause(sim)
    {:ok, sim} = Simulation.resume(sim)

    {:ok, replayed} = Simulation.replay(sim)
    assert replayed.status == :running
  end
end
