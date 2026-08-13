defmodule Prismatic.Simulation.EventStreamTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.EventStream
  alias Prismatic.Simulation.EventStream.InMemory

  # The behaviour is the promise every adapter makes: atomic append, optimistic
  # concurrency, idempotency, contiguity. The per-adapter behaviour of those
  # guarantees is exercised by EventStreamContract against a real store; what is
  # pinned here is the shape of the contract itself, so an adapter cannot be
  # declared conforming while missing a callback the kernel calls.
  describe "callback contract" do
    test "declares the four callbacks the kernel depends on" do
      callbacks = EventStream.behaviour_info(:callbacks)

      for expected <- [
            {:append, 4},
            {:load, 3},
            {:latest_sequence, 2},
            {:command_seen?, 3}
          ] do
        assert expected in callbacks, "missing callback #{inspect(expected)}"
      end
    end

    test "no callback is optional — every adapter must implement all four" do
      assert EventStream.behaviour_info(:optional_callbacks) == []
    end
  end

  describe "the in-memory adapter" do
    test "declares the behaviour and exports every callback" do
      Code.ensure_loaded!(InMemory)

      behaviours =
        InMemory.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert EventStream in behaviours

      for {fun, arity} <- EventStream.behaviour_info(:callbacks) do
        assert function_exported?(InMemory, fun, arity),
               "InMemory is missing #{fun}/#{arity}"
      end
    end
  end
end
