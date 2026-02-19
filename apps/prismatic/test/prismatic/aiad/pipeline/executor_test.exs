defmodule Prismatic.AIAD.Pipeline.ExecutorTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIAD.Pipeline.Executor

  describe "execute/2" do
    test "executes a known pipeline successfully" do
      assert {:ok, result} = Executor.execute("issue-created.pipe", %{issue_id: "123"})
      assert result.status == :completed
      assert result.pipeline_id == "issue-created.pipe"
      assert result.stages_executed == 3
      assert is_list(result.stage_results)
      assert length(result.stage_results) == 3
      assert is_integer(result.duration_ms)
      assert is_binary(result.executed_at)
    end

    test "returns stage results with correct structure" do
      {:ok, result} = Executor.execute("issue-started.pipe", %{})
      assert result.stages_executed == 2

      [first_stage | _] = result.stage_results
      assert first_stage.stage_id == "metrics"
      assert first_stage.agent_id == "metrics-collector-agent"
      assert first_stage.status == :completed
      assert is_integer(first_stage.duration_ms)
    end

    test "returns error for unknown pipeline" do
      assert {:error, {:pipeline_not_found, "nonexistent.pipe"}} =
               Executor.execute("nonexistent.pipe", %{})
    end

    test "returns error for non-binary pipeline_id" do
      assert {:error, {:invalid_pipeline_id, _}} = Executor.execute(123, %{})
    end

    test "returns error for non-map context" do
      assert {:error, {:invalid_context, _}} = Executor.execute("issue-created.pipe", "not a map")
    end

    test "executes all known pipeline types" do
      known_pipelines = [
        "issue-created.pipe",
        "issue-started.pipe",
        "issue-review.pipe",
        "issue-completed.pipe",
        "issue-blocked.pipe",
        "issue-unblocked.pipe",
        "issue-reopened.pipe"
      ]

      for pipeline_id <- known_pipelines do
        assert {:ok, result} = Executor.execute(pipeline_id, %{})
        assert result.status == :completed
        assert result.pipeline_id == pipeline_id
        assert result.stages_executed > 0
      end
    end
  end

  describe "pipeline_exists?/1" do
    test "returns true for known pipelines" do
      assert Executor.pipeline_exists?("issue-created.pipe")
      assert Executor.pipeline_exists?("issue-review.pipe")
    end

    test "returns false for unknown pipelines" do
      refute Executor.pipeline_exists?("nonexistent.pipe")
    end

    test "returns false for non-string input" do
      refute Executor.pipeline_exists?(123)
      refute Executor.pipeline_exists?(nil)
    end
  end

  describe "list_pipelines/0" do
    test "returns list of known pipeline IDs" do
      pipelines = Executor.list_pipelines()
      assert is_list(pipelines)
      assert "issue-created.pipe" in pipelines
      assert "issue-completed.pipe" in pipelines
      assert length(pipelines) >= 7
    end
  end

  describe "get_stages/1" do
    test "returns stages for known pipeline" do
      assert {:ok, stages} = Executor.get_stages("issue-created.pipe")
      assert length(stages) == 3

      [classify, notify, setup] = stages
      assert classify.id == "classify"
      assert classify.agent == "issue-classifier"
      assert notify.id == "notify"
      assert setup.id == "setup-env"
    end

    test "returns error for unknown pipeline" do
      assert {:error, {:pipeline_not_found, _}} = Executor.get_stages("nonexistent.pipe")
    end
  end
end
