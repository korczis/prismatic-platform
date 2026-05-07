defmodule PrismaticBrowser.TypesTest do
  use ExUnit.Case, async: true

  alias PrismaticBrowser.Types.{Action, ExecutionResult, Snapshot, Step, Target}

  describe "Target.new/1" do
    test "creates CSS target" do
      assert {:ok, target} = Target.new(%{strategy: :css, value: "#submit"})
      assert target.strategy == :css
      assert target.value == "#submit"
    end

    test "creates text target" do
      assert {:ok, target} = Target.new(%{strategy: :text, value: "Click me"})
      assert target.strategy == :text
    end

    test "creates role target with name" do
      assert {:ok, target} = Target.new(%{strategy: :role, value: "button", role_name: "Submit"})
      assert target.role_name == "Submit"
    end

    test "rejects empty value" do
      assert {:error, _} = Target.new(%{strategy: :css, value: ""})
    end

    test "rejects invalid strategy" do
      assert {:error, _} = Target.new(%{strategy: :xpath, value: "//div"})
    end
  end

  describe "Action.new/1" do
    test "creates valid action" do
      assert {:ok, action} = Action.new(%{type: :goto, reason: "navigate", value: "https://example.com"})
      assert action.type == :goto
      assert action.value == "https://example.com"
      assert action.risk == :low
    end

    test "creates action with target" do
      {:ok, target} = Target.new(%{strategy: :css, value: "#btn"})
      assert {:ok, action} = Action.new(%{type: :click, reason: "click", target: target})
      assert action.target == target
    end

    test "rejects invalid type" do
      assert {:error, _} = Action.new(%{type: :invalid, reason: "test"})
    end

    test "rejects invalid confidence" do
      assert {:error, _} = Action.new(%{type: :click, reason: "test", confidence: 2.0})
    end

    test "terminal? identifies terminal actions" do
      {:ok, done} = Action.new(%{type: :done, reason: "complete"})
      {:ok, blocked} = Action.new(%{type: :blocked, reason: "stuck"})
      {:ok, click} = Action.new(%{type: :click, reason: "click"})

      assert Action.terminal?(done)
      assert Action.terminal?(blocked)
      refute Action.terminal?(click)
    end

    test "requires_target? identifies target-requiring actions" do
      assert Action.requires_target?(:click)
      assert Action.requires_target?(:type)
      refute Action.requires_target?(:goto)
      refute Action.requires_target?(:screenshot)
    end

    test "valid_types returns all 11 action types" do
      types = Action.valid_types()
      assert length(types) == 11
      assert :goto in types
      assert :click in types
      assert :done in types
      assert :blocked in types
    end

    test "creates action with inline target map" do
      assert {:ok, action} = Action.new(%{type: :click, reason: "test", target: %{strategy: :css, value: "#x"}})
      assert action.target.strategy == :css
    end
  end

  describe "Snapshot.new/1" do
    test "creates valid snapshot" do
      assert {:ok, snapshot} = Snapshot.new(%{url: "https://example.com", title: "Example"})
      assert snapshot.url == "https://example.com"
      assert snapshot.timestamp != nil
    end

    test "rejects missing url" do
      assert {:error, _} = Snapshot.new(%{title: "no url"})
    end
  end

  describe "Step" do
    test "lifecycle: pending -> running -> completed" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      step = Step.new(0, action)
      assert step.status == :pending

      step = Step.mark_running(step)
      assert step.status == :running
      assert step.started_at != nil

      {:ok, snapshot} = Snapshot.new(%{url: "https://example.com", title: "After click"})
      step = Step.mark_completed(step, snapshot)
      assert step.status == :completed
      assert step.duration_ms >= 0
    end

    test "lifecycle: pending -> running -> failed" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      step = Step.new(0, action) |> Step.mark_running() |> Step.mark_failed("element not found")
      assert step.status == :failed
      assert step.error == "element not found"
    end

    test "mark_skipped" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      step = Step.new(0, action) |> Step.mark_skipped("policy denied")
      assert step.status == :skipped
    end
  end

  describe "ExecutionResult.build/3" do
    test "success when all steps completed" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      step = Step.new(0, action) |> Step.mark_running() |> Step.mark_completed(nil)
      result = ExecutionResult.build("task_1", [step])
      assert result.status == :success
    end

    test "failed when any step failed" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      ok_step = Step.new(0, action) |> Step.mark_running() |> Step.mark_completed(nil)
      fail_step = Step.new(1, action) |> Step.mark_running() |> Step.mark_failed("error")
      result = ExecutionResult.build("task_1", [ok_step, fail_step])
      assert result.status == :failed
    end

    test "partial when mix of completed and pending" do
      {:ok, action} = Action.new(%{type: :click, reason: "test"})
      ok_step = Step.new(0, action) |> Step.mark_running() |> Step.mark_completed(nil)
      pending_step = Step.new(1, action)
      result = ExecutionResult.build("task_1", [ok_step, pending_step])
      assert result.status == :partial
    end
  end
end
