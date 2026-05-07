defmodule PrismaticBrowserOrchestrator.PlannerTest do
  use ExUnit.Case, async: true

  alias PrismaticBrowser.Types.{Action, Snapshot}
  alias PrismaticBrowserOrchestrator.Planner
  alias PrismaticBrowserOrchestrator.Types.TaskState

  describe "build_context/1" do
    test "builds context from task state" do
      {:ok, state} = TaskState.new(goal: "extract data", start_url: "https://example.com")

      context = Planner.build_context(state)

      assert context.goal == "extract data"
      assert context.current_url == "https://example.com"
      assert context.available_actions == Action.valid_types()
      assert context.step_count == 0
      assert context.max_steps == 50
      assert context.policy_constraints.allowed_domains == ["example.com"]
    end

    test "includes recent steps" do
      {:ok, state} = TaskState.new(goal: "test", start_url: "https://example.com")
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      step = PrismaticBrowser.Types.Step.new(0, action) |> PrismaticBrowser.Types.Step.mark_completed(nil)
      state = TaskState.add_step(state, step)

      context = Planner.build_context(state)
      assert length(context.recent_steps) == 1
      assert hd(context.recent_steps).action_type == :click
    end
  end

  describe "validate_output/1" do
    test "validates well-formed planner output" do
      raw = %{
        "action" => "click",
        "target" => %{"strategy" => "css", "value" => "#submit"},
        "reason" => "click submit button",
        "risk" => "low",
        "confidence" => 0.9
      }

      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :click
      assert action.target.strategy == :css
      assert action.target.value == "#submit"
      assert action.confidence == 0.9
    end

    test "validates goto action" do
      raw = %{
        "action" => "goto",
        "value" => "https://example.com",
        "reason" => "navigate to target"
      }

      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :goto
      assert action.value == "https://example.com"
    end

    test "validates done action" do
      raw = %{"action" => "done", "reason" => "task complete"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :done
    end

    test "rejects unknown action type" do
      raw = %{"action" => "hack_the_planet", "reason" => "test"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :blocked
      assert action.reason =~ "validation failed"
    end

    test "rejects missing action field" do
      raw = %{"reason" => "no action specified"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :blocked
    end

    test "rejects non-map input" do
      assert {:ok, action} = Planner.validate_output("raw string")
      assert action.type == :blocked
      assert action.reason =~ "not a valid map"
    end

    test "rejects goto without value" do
      raw = %{"action" => "goto", "reason" => "navigate"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.type == :blocked
    end

    test "handles missing confidence gracefully" do
      raw = %{"action" => "screenshot", "reason" => "capture"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.confidence == 0.5
    end

    test "handles high risk flag" do
      raw = %{"action" => "click", "target" => %{"strategy" => "css", "value" => "#delete"}, "reason" => "delete", "risk" => "high"}
      assert {:ok, action} = Planner.validate_output(raw)
      assert action.risk == :high
    end
  end
end
