defmodule Prismatic.Simulation.EngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.Engine
  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  defp running_state(opts \\ []) do
    %State{
      State.new("sim", RNG.seed(Keyword.get(opts, :seed, 1)), %{counter: 0, draws: []})
      | status: :running,
        sequence: Keyword.get(opts, :sequence, 0)
    }
  end

  defp command(attrs \\ %{}) do
    {:ok, cmd} =
      Command.new(Map.merge(%{id: "c1", simulation_id: "sim", type: :increment}, attrs))

    cmd
  end

  describe "execute/3 success" do
    test "returns the new state, the emitted events and metadata" do
      assert {:ok, state, events, meta} =
               Engine.execute(running_state(), command(), CounterScenario)

      assert state.data.counter == 1
      assert [%{type: :counter_incremented}] = events
      assert meta.event_count == 1
      assert meta.state_hash == StateHash.compute(state)
    end

    test "sequences events from the current state sequence" do
      assert {:ok, _state, [event], _meta} =
               Engine.execute(running_state(sequence: 7), command(), CounterScenario)

      assert event.sequence == 8
    end

    test "stamps deterministic ids, causation and the command id on every event" do
      assert {:ok, _state, [event], _meta} =
               Engine.execute(running_state(), command(), CounterScenario)

      assert event.command_id == "c1"
      assert event.causation_id == "c1"
      assert event.simulation_id == "sim"
      assert is_binary(event.id)
    end

    test "carries correlation_id from the command metadata" do
      cmd = command(%{metadata: %{correlation_id: "corr-1"}})

      assert {:ok, _state, [event], _meta} = Engine.execute(running_state(), cmd, CounterScenario)
      assert event.correlation_id == "corr-1"
    end

    test "is pure — the input state is not mutated" do
      state = running_state()

      assert {:ok, new_state, _events, _meta} = Engine.execute(state, command(), CounterScenario)

      assert state.data.counter == 0
      assert new_state.data.counter == 1
    end

    test "is deterministic — the same inputs give byte-identical results" do
      a = Engine.execute(running_state(), command(), CounterScenario)
      b = Engine.execute(running_state(), command(), CounterScenario)

      assert a == b
    end
  end

  # Replay never calls decide/3, so every event must carry the RNG continuation
  # as of that event or replayed randomness would diverge from live execution.
  describe "RNG threading" do
    test "an event carries the advanced RNG state, not the pre-decision one" do
      state = running_state(seed: 42)
      cmd = command(%{type: :draw_random_integer, payload: %{min: 1, max: 6}})

      assert {:ok, new_state, [event], _meta} = Engine.execute(state, cmd, CounterScenario)

      refute event.rng_state == state.rng_state
      assert new_state.rng_state == event.rng_state
    end

    test "a command that draws no randomness leaves the RNG untouched" do
      state = running_state()

      assert {:ok, new_state, _events, _meta} = Engine.execute(state, command(), CounterScenario)
      assert new_state.rng_state == state.rng_state
    end

    test "the same seed produces the same draw" do
      cmd = command(%{type: :draw_random_integer, payload: %{min: 1, max: 1_000_000}})

      {:ok, _, [a], _} = Engine.execute(running_state(seed: 7), cmd, CounterScenario)
      {:ok, _, [b], _} = Engine.execute(running_state(seed: 7), cmd, CounterScenario)

      assert a.payload.value == b.payload.value
    end
  end

  describe "execute/3 pipeline gates" do
    test "refuses a command targeting a different simulation" do
      cmd = command(%{simulation_id: "other-sim"})

      assert {:error, %Error{type: :invalid_simulation}} =
               Engine.execute(running_state(), cmd, CounterScenario)
    end

    test "refuses commands unless the simulation is running" do
      for status <- [:initialized, :paused, :completed, :failed] do
        state = %State{running_state() | status: status}

        assert {:error, %Error{type: :invalid_transition}} =
                 Engine.execute(state, command(), CounterScenario),
               "expected status #{status} to refuse commands"
      end
    end

    # Lifecycle transitions must travel as kernel-reserved events. A scenario
    # command named after one would let domain code forge a status change.
    test "refuses a command type colliding with a reserved lifecycle event" do
      cmd = command(%{type: :simulation_completed})

      assert {:error, %Error{type: :invalid_command}} =
               Engine.execute(running_state(), cmd, CounterScenario)
    end

    test "a string command type can never collide with a reserved atom" do
      cmd = command(%{type: "simulation_completed"})

      # Refused by the scenario as an unknown type, NOT by the reserved check.
      assert {:error, %Error{type: :invalid_command} = err} =
               Engine.execute(running_state(), cmd, CounterScenario)

      refute err.message =~ "reserved"
    end

    test "enforces expected_sequence when the command sets one" do
      cmd = command(%{expected_sequence: 5})

      assert {:error, %Error{type: :stale_sequence} = err} =
               Engine.execute(running_state(sequence: 3), cmd, CounterScenario)

      assert err.context.expected == 5
      assert err.context.actual == 3
    end

    test "a matching expected_sequence passes the guard" do
      cmd = command(%{expected_sequence: 3})

      assert {:ok, _, _, _} = Engine.execute(running_state(sequence: 3), cmd, CounterScenario)
    end

    test "no expected_sequence means no concurrency guard" do
      assert {:ok, _, _, _} =
               Engine.execute(running_state(sequence: 99), command(), CounterScenario)
    end

    test "surfaces a scenario command rejection as :invalid_command" do
      cmd = command(%{type: :no_such_command})

      assert {:error, %Error{type: :invalid_command}} =
               Engine.execute(running_state(), cmd, CounterScenario)
    end
  end

  describe "multi-event commands" do
    defmodule MultiEventScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok

      def decide(_state, _command, rng) do
        {:ok,
         [
           %{type: :first, payload: %{}},
           %{type: :second, payload: %{}}
         ], rng}
      end

      def apply_event(state, _event), do: {:ok, state}
    end

    test "sequences a batch contiguously from the current sequence" do
      assert {:ok, state, events, meta} =
               Engine.execute(running_state(sequence: 4), command(), MultiEventScenario)

      assert Enum.map(events, & &1.sequence) == [5, 6]
      assert meta.event_count == 2
      assert state.sequence == 6
    end

    test "events are returned in emission order, not reversed" do
      assert {:ok, _state, events, _meta} =
               Engine.execute(running_state(), command(), MultiEventScenario)

      assert Enum.map(events, & &1.type) == [:first, :second]
    end
  end

  describe "misbehaving scenarios" do
    defmodule BadShapeScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def decide(_state, _command, _rng), do: :not_a_tuple
      def apply_event(state, _event), do: {:ok, state}
    end

    defmodule RefusingScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def decide(_state, _command, _rng), do: {:error, :nope}
      def apply_event(state, _event), do: {:ok, state}
    end

    defmodule NoTypeScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def decide(_state, _command, rng), do: {:ok, [%{payload: %{}}], rng}
      def apply_event(state, _event), do: {:ok, state}
    end

    defmodule InvalidStateScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def decide(_state, _command, rng), do: {:ok, [%{type: :x, payload: %{}}], rng}
      def apply_event(state, _event), do: {:ok, state}
      def validate_state(_state), do: {:error, :broken_invariant}
    end

    test "a decide/3 refusal becomes :decision_failed" do
      assert {:error, %Error{type: :decision_failed} = err} =
               Engine.execute(running_state(), command(), RefusingScenario)

      assert err.context.reason =~ "nope"
    end

    test "a decide/3 returning the wrong shape becomes :decision_failed" do
      assert {:error, %Error{type: :decision_failed} = err} =
               Engine.execute(running_state(), command(), BadShapeScenario)

      assert err.message =~ "invalid value"
    end

    # Map.fetch!/2 on a missing :type raises inside build_events; the engine
    # rescues it so a scenario typo is a structured error, not a crash.
    test "an event description missing :type becomes :decision_failed" do
      assert {:error, %Error{type: :decision_failed} = err} =
               Engine.execute(running_state(), command(), NoTypeScenario)

      assert err.message =~ ":type"
    end

    test "a failed state invariant is reported after application" do
      assert {:error, %Error{type: :event_application_failed} = err} =
               Engine.execute(running_state(), command(), InvalidStateScenario)

      assert err.context.reason =~ "broken_invariant"
    end
  end

  describe "optional callbacks" do
    defmodule NoOptionalsScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def decide(_state, _command, rng), do: {:ok, [%{type: :x, payload: %{}}], rng}
      def apply_event(state, _event), do: {:ok, state}
    end

    defmodule DenyingScenario do
      @moduledoc false
      def validate_command(_state, _command), do: :ok
      def authorize_command(_state, _command), do: {:error, :forbidden}
      def decide(_state, _command, rng), do: {:ok, [%{type: :x, payload: %{}}], rng}
      def apply_event(state, _event), do: {:ok, state}
    end

    test "a scenario without authorize_command/2 or validate_state/1 still executes" do
      assert {:ok, _state, _events, _meta} =
               Engine.execute(running_state(), command(), NoOptionalsScenario)
    end

    test "authorize_command/2 is honoured when the scenario defines it" do
      assert {:error, %Error{type: :unauthorized_command}} =
               Engine.execute(running_state(), command(), DenyingScenario)
    end

    # Authorization runs before validation, so an unauthorized actor learns
    # nothing about whether their command was otherwise well-formed.
    test "authorization is checked before the command is validated" do
      defmodule DenyAndRejectScenario do
        @moduledoc false
        def authorize_command(_state, _command), do: {:error, :forbidden}
        def validate_command(_state, _command), do: {:error, :also_invalid}
        def decide(_state, _command, rng), do: {:ok, [], rng}
        def apply_event(state, _event), do: {:ok, state}
      end

      assert {:error, %Error{type: :unauthorized_command}} =
               Engine.execute(running_state(), command(), DenyAndRejectScenario)
    end
  end
end
