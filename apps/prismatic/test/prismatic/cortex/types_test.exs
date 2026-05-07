defmodule Prismatic.Cortex.TypesTest do
  @moduledoc """
  Tests for the Cortex Types module and its structs.
  """
  use ExUnit.Case, async: true
  doctest Prismatic.Cortex.Types.AgentMeta
  doctest Prismatic.Cortex.Types.Decision
  doctest Prismatic.Cortex.Types.Metrics
  doctest Prismatic.Cortex.Types.ExecutionResult
  doctest Prismatic.Cortex.Types.UIState

  alias Prismatic.Cortex.Types.{AgentMeta, Decision, ExecutionResult, Metrics, UIState}

  describe "AgentMeta" do
    test "creates a new agent with defaults" do
      agent = AgentMeta.new(:test_agent, "Test Agent")

      assert agent.id == :test_agent
      assert agent.name == "Test Agent"
      assert agent.status == :idle
      assert agent.uptime == 0
      assert agent.last_action == nil
      assert agent.metadata == %{}
    end

    test "creates a new agent with custom options" do
      agent =
        AgentMeta.new(:test_agent, "Test Agent",
          status: :running,
          uptime: 3600,
          metadata: %{version: "1.0.0"}
        )

      assert agent.status == :running
      assert agent.uptime == 3600
      assert agent.metadata == %{version: "1.0.0"}
    end

    test "enforces required fields" do
      assert_raise ArgumentError, fn ->
        struct!(AgentMeta, name: "Missing ID")
      end
    end
  end

  describe "Decision" do
    test "creates a new decision with auto-generated ID and timestamp" do
      decision =
        Decision.new(
          trigger: "low_quality",
          action: :hygiene_batch,
          priority: :high,
          metrics: %{score: 85}
        )

      assert String.starts_with?(decision.id, "decision_")
      assert decision.timestamp != nil
      assert decision.trigger == "low_quality"
      assert decision.action == :hygiene_batch
      assert decision.priority == :high
      assert decision.status == :pending
      assert decision.metrics == %{score: 85}
      assert decision.outcome == nil
    end

    test "enforces required fields" do
      assert_raise ArgumentError, fn ->
        struct!(Decision, id: "test", timestamp: DateTime.utc_now())
      end
    end

    test "generates unique IDs" do
      decisions =
        Enum.map(1..100, fn _ ->
          Decision.new(
            trigger: "test",
            action: :stable_state,
            priority: :low
          )
        end)

      ids = Enum.map(decisions, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end
  end

  describe "Metrics" do
    test "creates a new metrics snapshot with defaults" do
      metrics = Metrics.new(quality_score: 95, todo_backlog: 200)

      assert metrics.quality_score == 95
      assert metrics.todo_backlog == 200
      assert metrics.violations_rate == 0.0
      assert metrics.last_batch_age_hours == 0.0
      assert metrics.health_status == :stable
      assert metrics.timestamp != nil
    end

    test "determines health status correctly" do
      # Stable state
      assert Metrics.determine_health_status(quality_score: 95, todo_backlog: 100) == :stable
      assert Metrics.determine_health_status(quality_score: 100, todo_backlog: 0) == :stable

      # Degrading state
      assert Metrics.determine_health_status(quality_score: 85, todo_backlog: 300) == :degrading
      assert Metrics.determine_health_status(quality_score: 92, todo_backlog: 450) == :degrading

      # Critical state
      assert Metrics.determine_health_status(quality_score: 75, todo_backlog: 300) == :critical
      assert Metrics.determine_health_status(quality_score: 95, todo_backlog: 600) == :critical
    end

    test "auto-determines health status on creation" do
      stable = Metrics.new(quality_score: 96, todo_backlog: 100)
      assert stable.health_status == :stable

      degrading = Metrics.new(quality_score: 85, todo_backlog: 450)
      assert degrading.health_status == :degrading

      critical = Metrics.new(quality_score: 70, todo_backlog: 600)
      assert critical.health_status == :critical
    end
  end

  describe "ExecutionResult" do
    test "creates a new execution result" do
      result = ExecutionResult.new("decision_123")

      assert result.decision_id == "decision_123"
      assert result.start_time != nil
      assert result.end_time == nil
      assert result.exit_code == nil
      assert result.success == false
    end

    test "completes a result successfully" do
      result = ExecutionResult.new("decision_123")
      completed = ExecutionResult.complete(result, exit_code: 0, output: "Success")

      assert completed.exit_code == 0
      assert completed.output == "Success"
      assert completed.success == true
      assert completed.end_time != nil
    end

    test "completes a result with failure" do
      result = ExecutionResult.new("decision_123")
      completed = ExecutionResult.complete(result, exit_code: 1, error: "Command failed")

      assert completed.exit_code == 1
      assert completed.error == "Command failed"
      assert completed.success == false
      assert completed.end_time != nil
    end
  end

  describe "UIState" do
    test "creates a new UI state with defaults" do
      ui_state = UIState.new()

      assert ui_state.health_status == :stable
      assert ui_state.quality_score == 100
      assert ui_state.last_update == nil
      assert ui_state.agents == []
      assert ui_state.recent_decisions == []
      assert ui_state.metrics_history == []
      assert ui_state.next_check_seconds == 30
    end

    test "creates a new UI state with custom values" do
      agents = [AgentMeta.new(:test, "Test")]

      decisions = [
        Decision.new(trigger: "test", action: :stable_state, priority: :low)
      ]

      ui_state =
        UIState.new(
          health_status: :degrading,
          quality_score: 85,
          agents: agents,
          recent_decisions: decisions,
          next_check_seconds: 15
        )

      assert ui_state.health_status == :degrading
      assert ui_state.quality_score == 85
      assert length(ui_state.agents) == 1
      assert length(ui_state.recent_decisions) == 1
      assert ui_state.next_check_seconds == 15
    end
  end
end
