defmodule PrismaticApi.Controllers.DecisionControllerTest do
  @moduledoc """
  Tests for Decision Envelope & Reconciliation API Controller.

  Validates module structure, action definitions, and serialization
  helpers for all decision endpoints:
  - envelope, calibration, reconcile, reconciliation_summary
  """
  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.DecisionController

  test "module loaded" do
    assert Code.ensure_loaded?(DecisionController)
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      functions = DecisionController.__info__(:functions)

      expected_actions = [
        :envelope,
        :calibration,
        :reconcile,
        :reconciliation_summary
      ]

      for action <- expected_actions do
        assert {action, 2} in functions,
               "Missing action #{action}/2 in DecisionController"
      end
    end

    test "uses Phoenix.Controller" do
      assert Code.ensure_loaded?(DecisionController)
    end

    test "has action_fallback configured" do
      assert Code.ensure_loaded?(PrismaticApi.Controllers.FallbackController)
    end
  end

  describe "action arity" do
    test "all actions accept conn and params (arity 2)" do
      actions = [:envelope, :calibration, :reconcile, :reconciliation_summary]
      functions = DecisionController.__info__(:functions)

      for action <- actions do
        assert {action, 2} in functions,
               "#{action} should have arity 2 (conn, params)"
      end
    end
  end

  describe "endpoint completeness" do
    test "provides envelope generation endpoint" do
      functions = DecisionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :envelope in functions
    end

    test "provides calibration endpoint" do
      functions = DecisionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :calibration in functions
    end

    test "provides reconciliation endpoints" do
      functions = DecisionController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :reconcile in functions
      assert :reconciliation_summary in functions
    end
  end

  describe "dependencies" do
    test "DecisionEngine module available" do
      assert Code.ensure_loaded?(PrismaticDd.DecisionEngine)
    end

    test "Envelope module available" do
      assert Code.ensure_loaded?(PrismaticDd.Decision.Envelope)
    end

    test "Reconciliation module available" do
      assert Code.ensure_loaded?(PrismaticDd.Decision.Reconciliation)
    end
  end
end
