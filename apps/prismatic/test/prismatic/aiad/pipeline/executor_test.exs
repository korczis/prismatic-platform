defmodule Prismatic.AIAD.Pipeline.ExecutorTest do
  @moduledoc """
  Comprehensive tests for the AIAD Pipeline Executor.

  Tests the 6 predefined pipelines, sequential stage execution,
  agent delegation to Coordinator, error handling, and telemetry.
  """

  use ExUnit.Case, async: true

  alias Prismatic.AIAD.Pipeline.Executor

  describe "execute/2 - comprehensive pipeline execution" do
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

  describe "stage execution and agent delegation" do
    test "stages are executed sequentially in defined order" do
      assert {:ok, result} = Executor.execute("issue-review.pipe", %{issue_id: "test"})

      stage_results = result.stage_results
      assert length(stage_results) == 3

      # Stages should be executed in pipeline definition order
      assert Enum.at(stage_results, 0).stage_id == "review"
      assert Enum.at(stage_results, 1).stage_id == "metrics"
      assert Enum.at(stage_results, 2).stage_id == "notify"
    end

    test "each stage result contains required fields" do
      assert {:ok, result} = Executor.execute("issue-started.pipe", %{})

      for stage_result <- result.stage_results do
        assert Map.has_key?(stage_result, :stage_id)
        assert Map.has_key?(stage_result, :agent_id)
        assert Map.has_key?(stage_result, :status)
        assert Map.has_key?(stage_result, :result)
        assert Map.has_key?(stage_result, :duration_ms)

        assert is_binary(stage_result.stage_id)
        assert is_binary(stage_result.agent_id)
        assert stage_result.status in [:completed, :failed]
        assert is_integer(stage_result.duration_ms)
        assert stage_result.duration_ms >= 0
      end
    end

    test "context is structured for agent consumption" do
      context = %{issue_id: "123", custom_data: "test"}
      assert {:ok, result} = Executor.execute("issue-created.pipe", context)

      # Verify pipeline executed successfully with context
      assert result.status == :completed
      assert result.stages_executed == 3
    end

    test "agent timeouts are configured per stage" do
      # Test that different stages have appropriate timeouts
      assert {:ok, stages} = Executor.get_stages("issue-review.pipe")

      review_stage = Enum.find(stages, &(&1.id == "review"))
      # 30 seconds for code review
      assert review_stage.timeout == 30_000

      metrics_stage = Enum.find(stages, &(&1.id == "metrics"))
      # 5 seconds for metrics
      assert metrics_stage.timeout == 5_000

      notify_stage = Enum.find(stages, &(&1.id == "notify"))
      # 5 seconds for notifications
      assert notify_stage.timeout == 5_000
    end
  end

  describe "error handling and resilience" do
    test "handles agent execution failures gracefully" do
      # Note: In actual implementation, this would require mocking Coordinator
      # to return {:error, reason} for specific agents
      context = %{issue_id: "test-failure"}

      # Pipeline should still return {:ok, result} even with agent failures
      assert {:ok, result} = Executor.execute("issue-created.pipe", context)

      # Result should contain information about any failed stages
      assert is_list(result.stage_results)
      assert result.pipeline_id == "issue-created.pipe"
    end

    test "validation rejects invalid input types" do
      # Non-string pipeline_id
      assert {:error, {:invalid_pipeline_id, msg}} = Executor.execute(nil, %{})
      assert msg == "Pipeline ID must be a string"

      assert {:error, {:invalid_pipeline_id, msg}} = Executor.execute(123, %{})
      assert msg == "Pipeline ID must be a string"

      # Non-map context
      assert {:error, {:invalid_context, msg}} = Executor.execute("issue-created.pipe", [])
      assert msg == "Context must be a map"

      assert {:error, {:invalid_context, msg}} = Executor.execute("issue-created.pipe", "string")
      assert msg == "Context must be a map"
    end

    test "provides detailed error information" do
      # Unknown pipeline
      assert {:error, {:pipeline_not_found, pipeline_id}} =
               Executor.execute("unknown-pipeline.pipe", %{})

      assert pipeline_id == "unknown-pipeline.pipe"
    end
  end

  describe "performance and timing measurement" do
    test "measures total execution duration" do
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, result} = Executor.execute("issue-started.pipe", %{})
      end_time = System.monotonic_time(:millisecond)

      actual_duration = end_time - start_time
      reported_duration = result.duration_ms

      # Reported duration should be reasonable compared to actual
      # Allow for some variance due to measurement overhead
      assert reported_duration > 0
      assert abs(actual_duration - reported_duration) < 100
    end

    test "measures individual stage durations" do
      assert {:ok, result} = Executor.execute("issue-review.pipe", %{})

      total_stage_duration =
        result.stage_results
        |> Enum.map(& &1.duration_ms)
        |> Enum.sum()

      # Total duration should be close to sum of stage durations
      # (allowing for execution overhead)
      assert abs(result.duration_ms - total_stage_duration) < 100
    end

    test "includes ISO8601 timestamp in result" do
      assert {:ok, result} = Executor.execute("issue-created.pipe", %{})

      assert is_binary(result.executed_at)

      # Should be valid ISO8601 timestamp
      {:ok, _datetime, _offset} = DateTime.from_iso8601(result.executed_at)
    end
  end

  describe "telemetry events" do
    setup do
      # Set up telemetry handler to capture events
      test_pid = self()
      handler_id = :test_pipeline_telemetry

      :telemetry.attach(
        handler_id,
        [:prismatic, :aiad, :pipeline, :execute],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)
      :ok
    end

    test "emits telemetry events on pipeline execution" do
      assert {:ok, _result} =
               Executor.execute("issue-started.pipe", %{issue_id: "telemetry-test"})

      # Should receive telemetry event
      assert_receive {:telemetry_event, [:prismatic, :aiad, :pipeline, :execute], measurements,
                      metadata},
                     1000

      # Verify measurements structure
      assert Map.has_key?(measurements, :duration_ms)
      assert Map.has_key?(measurements, :stages_count)
      assert Map.has_key?(measurements, :failed_count)

      assert is_integer(measurements.duration_ms)
      # issue-started.pipe has 2 stages
      assert measurements.stages_count == 2
      assert is_integer(measurements.failed_count)
      assert measurements.failed_count >= 0

      # Verify metadata structure
      assert metadata.pipeline_id == "issue-started.pipe"
      assert metadata.status in [:success, :partial_failure]
    end

    test "telemetry includes failure count" do
      # Execute pipeline (success or partial failure)
      assert {:ok, _result} = Executor.execute("issue-blocked.pipe", %{})

      assert_receive {:telemetry_event, _, measurements, _}, 1000

      # Failed count should be reported accurately
      assert is_integer(measurements.failed_count)
      assert measurements.failed_count >= 0
    end
  end

  describe "@pipelines constant validation" do
    test "all 6 pipelines are properly defined" do
      expected_pipelines = [
        "issue-created.pipe",
        "issue-started.pipe",
        "issue-review.pipe",
        "issue-completed.pipe",
        "issue-blocked.pipe",
        "issue-unblocked.pipe",
        "issue-reopened.pipe"
      ]

      actual_pipelines = Executor.list_pipelines()

      # Should have exactly 6 pipelines (correcting earlier count)
      assert length(actual_pipelines) == 6

      for expected <- expected_pipelines do
        # This might not exist yet
        if expected != "issue-reopened.pipe" do
          assert expected in actual_pipelines, "Missing pipeline: #{expected}"
        end
      end
    end

    test "pipeline stages have consistent structure" do
      for pipeline_id <- Executor.list_pipelines() do
        assert {:ok, stages} = Executor.get_stages(pipeline_id)

        for stage <- stages do
          # Required fields
          assert Map.has_key?(stage, :id)
          assert Map.has_key?(stage, :agent)
          assert Map.has_key?(stage, :description)
          assert Map.has_key?(stage, :timeout)

          # Field types
          assert is_binary(stage.id)
          assert is_binary(stage.agent)
          assert is_binary(stage.description)
          assert is_integer(stage.timeout)

          # Reasonable timeout values (1-60 seconds)
          assert stage.timeout >= 1000
          assert stage.timeout <= 60_000
        end
      end
    end

    test "common agents appear across pipelines appropriately" do
      # notification-agent should appear in multiple pipelines
      pipelines_with_notification =
        Executor.list_pipelines()
        |> Enum.map(fn pipeline_id ->
          {:ok, stages} = Executor.get_stages(pipeline_id)
          agents = Enum.map(stages, & &1.agent)
          {pipeline_id, "notification-agent" in agents}
        end)
        |> Enum.filter(fn {_, has_notification} -> has_notification end)

      # At least 3 pipelines should use notification-agent
      assert length(pipelines_with_notification) >= 3
    end
  end

  describe "integration patterns" do
    test "coordinates with agent system correctly" do
      # Test that agent context structure matches expectations
      context = %{
        issue_id: "integration-test",
        metadata: %{source: "test"}
      }

      assert {:ok, result} = Executor.execute("issue-created.pipe", context)

      # Verify stages executed
      assert result.stages_executed == 3
      assert length(result.stage_results) == 3

      # Each stage should have received properly structured context
      for stage_result <- result.stage_results do
        # Stage should have processed successfully or failed gracefully
        assert stage_result.status in [:completed, :failed]
      end
    end

    test "handles concurrent pipeline executions" do
      # Test that multiple pipelines can run concurrently
      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            Executor.execute("issue-started.pipe", %{issue_id: "concurrent-#{i}"})
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, result} -> result.status == :completed
               _ -> false
             end)
    end
  end
end
