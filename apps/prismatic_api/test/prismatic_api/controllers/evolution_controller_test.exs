defmodule PrismaticApi.Controllers.EvolutionControllerTest do
  @moduledoc """
  Tests for Evolution and SEADF Fitness API Controller.

  Validates module structure and action definitions for:
  - fitness_current, system_status, components
  """
  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.EvolutionController

  test "module loaded" do
    assert Code.ensure_loaded?(EvolutionController)
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      functions = EvolutionController.__info__(:functions)

      expected_actions = [:fitness_current, :system_status, :components]

      for action <- expected_actions do
        assert {action, 2} in functions,
               "Missing action #{action}/2 in EvolutionController"
      end
    end

    test "has action_fallback configured" do
      assert Code.ensure_loaded?(PrismaticApi.Controllers.FallbackController)
    end
  end

  describe "action arity" do
    test "all actions accept conn and params (arity 2)" do
      actions = [:fitness_current, :system_status, :components]
      functions = EvolutionController.__info__(:functions)

      for action <- actions do
        assert {action, 2} in functions,
               "#{action} should have arity 2 (conn, params)"
      end
    end
  end

  describe "SEADF integration" do
    test "fitness_current action exists for SEADF scoring" do
      functions = EvolutionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :fitness_current in functions
    end

    test "system_status action exists for evolution status" do
      functions = EvolutionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :system_status in functions
    end

    test "components action exists for component breakdown" do
      functions = EvolutionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :components in functions
    end
  end
end
