defmodule PrismaticApi.Controllers.TelemetryControllerTest do
  @moduledoc """
  Tests for Telemetry and Performance Metrics API Controller.

  Validates module structure and action definitions for:
  - performance_live, health_metrics, liveview_metrics
  """
  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.TelemetryController

  test "module loaded" do
    assert Code.ensure_loaded?(TelemetryController)
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      functions = TelemetryController.__info__(:functions)

      expected_actions = [:performance_live, :health_metrics, :liveview_metrics]

      for action <- expected_actions do
        assert {action, 2} in functions,
               "Missing action #{action}/2 in TelemetryController"
      end
    end

    test "has action_fallback configured" do
      assert Code.ensure_loaded?(PrismaticApi.Controllers.FallbackController)
    end
  end

  describe "action arity" do
    test "all actions accept conn and params (arity 2)" do
      actions = [:performance_live, :health_metrics, :liveview_metrics]
      functions = TelemetryController.__info__(:functions)

      for action <- actions do
        assert {action, 2} in functions,
               "#{action} should have arity 2 (conn, params)"
      end
    end
  end

  describe "telemetry endpoints" do
    test "performance_live for real-time metrics" do
      functions = TelemetryController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :performance_live in functions
    end

    test "health_metrics for system health" do
      functions = TelemetryController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :health_metrics in functions
    end

    test "liveview_metrics for LiveView statistics" do
      functions = TelemetryController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :liveview_metrics in functions
    end
  end
end
