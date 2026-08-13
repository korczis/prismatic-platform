defmodule Prismatic.Simulation.ReplayTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Replay
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  defmodule FailingScenario do
    @moduledoc false
    def initial_state(_config, _rng), do: {:error, :cannot_start}
  end

  defmodule MisbehavingScenario do
    @moduledoc false
    # Returns a bare state instead of {:ok, state} — the shape the kernel must
    # refuse rather than propagate.
    def initial_state(_config, rng), do: State.new("whatever", rng)
  end

  defp event(sequence, type, payload) do
    {:ok, ev} =
      Event.new(%{
        id: "e#{sequence}",
        simulation_id: "sim",
        sequence: sequence,
        type: type,
        payload: payload
      })

    ev
  end

  describe "genesis_state/4" do
    test "builds the sequence-0 state from scenario, config and seed" do
      assert {:ok, state} = Replay.genesis_state(CounterScenario, %{start: 5}, 42, "sim")

      assert state.sequence == 0
      assert state.data.counter == 5
    end

    # The scenario returns a placeholder id ("counter-pending"); the kernel owns
    # identity and must stamp the authoritative one, or a replayed timeline
    # would carry the scenario's invented id.
    test "stamps the kernel's simulation id over whatever the scenario returned" do
      assert {:ok, state} = Replay.genesis_state(CounterScenario, %{}, 1, "authoritative-id")
      assert state.simulation_id == "authoritative-id"
    end

    test "seeds the RNG from the given seed" do
      assert {:ok, state} = Replay.genesis_state(CounterScenario, %{}, 42, "sim")
      assert state.rng_state == RNG.seed(42)
    end

    test "is deterministic — the same inputs give an identical state" do
      {:ok, a} = Replay.genesis_state(CounterScenario, %{start: 3}, 7, "sim")
      {:ok, b} = Replay.genesis_state(CounterScenario, %{start: 3}, 7, "sim")

      assert a == b
    end

    test "surfaces a scenario refusal as a structured :scenario_error" do
      assert {:error, %Error{type: :scenario_error} = err} =
               Replay.genesis_state(FailingScenario, %{}, 1, "sim")

      assert err.context.reason =~ "cannot_start"
    end

    test "refuses a scenario that returns the wrong shape" do
      assert {:error, %Error{type: :scenario_error} = err} =
               Replay.genesis_state(MisbehavingScenario, %{}, 1, "sim")

      assert err.message =~ "invalid value"
    end

    test "rejects malformed arguments rather than guessing" do
      assert_raise FunctionClauseError, fn ->
        Replay.genesis_state(CounterScenario, %{}, 1, :not_a_binary)
      end

      assert_raise FunctionClauseError, fn ->
        Replay.genesis_state(CounterScenario, [not: :a_map], 1, "sim")
      end
    end
  end

  describe "from_events/3" do
    setup do
      {:ok, genesis} = Replay.genesis_state(CounterScenario, %{start: 0}, 1, "sim")
      %{genesis: %{genesis | status: :running}}
    end

    test "applies an ordered event list to reach the final state", %{genesis: genesis} do
      events = [
        event(1, :counter_incremented, %{by: 3}),
        event(2, :counter_decremented, %{by: 1})
      ]

      assert {:ok, state} = Replay.from_events(genesis, events, CounterScenario)

      assert state.data.counter == 2
      assert state.sequence == 2
    end

    test "an empty event list leaves the state untouched", %{genesis: genesis} do
      assert {:ok, ^genesis} = Replay.from_events(genesis, [], CounterScenario)
    end

    test "is deterministic — replaying twice gives identical states", %{genesis: genesis} do
      events = [event(1, :counter_incremented, %{by: 3})]

      {:ok, a} = Replay.from_events(genesis, events, CounterScenario)
      {:ok, b} = Replay.from_events(genesis, events, CounterScenario)

      assert a == b
    end

    test "returns the first application error", %{genesis: genesis} do
      events = [
        event(1, :counter_incremented, %{by: 1}),
        event(2, :no_such_event_type, %{})
      ]

      assert {:error, %Error{}} = Replay.from_events(genesis, events, CounterScenario)
    end

    test "rejects a non-list of events", %{genesis: genesis} do
      assert_raise FunctionClauseError, fn ->
        Replay.from_events(genesis, :not_a_list, CounterScenario)
      end
    end
  end

  # Replay only applies existing facts. If it ever called decide/3 it would
  # invent new history during reconstruction — the defect the whole module
  # exists to make impossible.
  describe "replay emits no new facts" do
    test "the module never calls the scenario's decide/3" do
      defmodule ExplodingDecide do
        @moduledoc false
        def initial_state(_config, rng), do: {:ok, State.new("sim", rng, %{counter: 0})}
        def decide(_state, _command, _rng), do: raise("replay must never call decide/3")

        def apply_event(state, %{payload: %{by: by}}),
          do: {:ok, %{state | data: %{counter: state.data.counter + by}}}
      end

      {:ok, genesis} = Replay.genesis_state(ExplodingDecide, %{}, 1, "sim")

      assert {:ok, state} =
               Replay.from_events(
                 %{genesis | status: :running},
                 [event(1, :anything, %{by: 2})],
                 ExplodingDecide
               )

      assert state.data.counter == 2
    end
  end
end
