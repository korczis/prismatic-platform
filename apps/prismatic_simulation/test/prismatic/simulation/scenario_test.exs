defmodule Prismatic.Simulation.ScenarioTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.Scenario

  # A behaviour's content IS its callback list: the kernel calls exactly these
  # names with exactly these arities, and `@optional_callbacks` is what lets the
  # engine's `function_exported?/3` guards skip a stage rather than crash.
  # Changing either silently breaks every scenario in the tree, so both are
  # pinned here.
  describe "callback contract" do
    test "declares the pipeline callbacks the engine drives" do
      callbacks = Scenario.behaviour_info(:callbacks)

      for expected <- [
            {:initial_state, 2},
            {:validate_command, 2},
            {:authorize_command, 2},
            {:decide, 3},
            {:apply_event, 2},
            {:validate_state, 1}
          ] do
        assert expected in callbacks, "missing callback #{inspect(expected)}"
      end
    end

    test "only authorize_command/2 and validate_state/1 are optional" do
      assert Enum.sort(Scenario.behaviour_info(:optional_callbacks)) ==
               Enum.sort(authorize_command: 2, validate_state: 1)
    end
  end

  describe "a conforming scenario" do
    test "CounterScenario implements the behaviour" do
      behaviours =
        CounterScenario.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Scenario in behaviours
    end

    test "every required callback is actually exported" do
      Code.ensure_loaded!(CounterScenario)

      for {fun, arity} <- Scenario.behaviour_info(:callbacks),
          {fun, arity} not in Scenario.behaviour_info(:optional_callbacks) do
        assert function_exported?(CounterScenario, fun, arity),
               "CounterScenario is missing required #{fun}/#{arity}"
      end
    end
  end
end
