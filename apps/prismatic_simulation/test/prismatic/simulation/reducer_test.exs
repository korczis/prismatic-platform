defmodule Prismatic.Simulation.ReducerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Reducer
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  defp base_state do
    %State{
      State.new("sim", RNG.seed(1), %{counter: 0, draws: []})
      | status: :running
    }
  end

  defp event(attrs) do
    {:ok, ev} =
      Event.new(
        Map.merge(
          %{
            id: "e",
            simulation_id: "sim",
            sequence: 1,
            type: :counter_incremented,
            payload: %{by: 1}
          },
          attrs
        )
      )

    ev
  end

  test "applies a domain event and stamps sequence" do
    {:ok, next} = Reducer.apply(base_state(), event(%{sequence: 1}), CounterScenario)
    assert next.sequence == 1
    assert next.data.counter == 1
  end

  test "rejects a sequence gap" do
    assert {:error, err} = Reducer.apply(base_state(), event(%{sequence: 3}), CounterScenario)
    assert err.type == :event_sequence_gap
  end

  test "rejects an event from a different simulation" do
    ev = event(%{sequence: 1, simulation_id: "other"})
    assert {:error, err} = Reducer.apply(base_state(), ev, CounterScenario)
    assert err.type == :invalid_simulation
  end

  test "rejects an unsupported event schema version" do
    ev = event(%{sequence: 1, schema_version: 99})
    assert {:error, err} = Reducer.apply(base_state(), ev, CounterScenario)
    assert err.type == :unsupported_event_version
  end

  test "rejects logical time moving backwards" do
    state = %State{base_state() | logical_time: 10}
    ev = event(%{sequence: 1, logical_time: 5})
    assert {:error, err} = Reducer.apply(state, ev, CounterScenario)
    assert err.type == :event_application_failed
  end

  test "apply_many stops at the first failure" do
    events = [event(%{sequence: 1}), event(%{sequence: 3})]
    assert {:error, err} = Reducer.apply_many(base_state(), events, CounterScenario)
    assert err.type == :event_sequence_gap
  end

  test "carries rng continuation from events" do
    rng2 = RNG.seed(999)
    ev = event(%{sequence: 1, rng_state: rng2})
    {:ok, next} = Reducer.apply(base_state(), ev, CounterScenario)
    assert next.rng_state == rng2
  end

  # A scenario with no clause for an event type RAISES rather than returning,
  # so the `other ->` branch never sees it. Event streams outlive the code that
  # wrote them: replaying history containing a type the scenario has since
  # renamed or dropped used to crash the caller, contradicting both the
  # moduledoc ("corrupt history fails explicitly") and apply_many/3's spec.
  describe "an unhandled event type at the scenario boundary" do
    defmodule NarrowScenario do
      @moduledoc false
      def apply_event(state, %{type: :known}), do: {:ok, state}
    end

    defmodule BuggyScenario do
      @moduledoc false
      # Has a clause for the event, but its own internals blow up with the same
      # exception type. That must NOT be mistaken for an unhandled event type.
      def apply_event(_state, %{type: :known} = event), do: inner(event.payload)
      defp inner(%{expected_shape: _}), do: :never
    end

    test "becomes a structured error instead of crashing the caller" do
      ev = event(%{sequence: 1, type: :totally_unknown})

      assert {:error, err} = Reducer.apply(base_state(), ev, NarrowScenario)
      assert err.type == :event_application_failed
      assert err.context.event_type == :totally_unknown
    end

    test "a FunctionClauseError from INSIDE the scenario still propagates" do
      # Swallowing this would hide a real scenario bug behind a kernel error.
      ev = event(%{sequence: 1, type: :known})

      assert_raise FunctionClauseError, fn ->
        Reducer.apply(base_state(), ev, BuggyScenario)
      end
    end
  end
end
