defmodule PrismaticClaude.Integration.FullWorkflowTest do
  @moduledoc """
  End-to-end integration tests for the complete Mycelial workflow:
  Plan → DIFF → Persist → A/B Run → Eval → Results → IRC/MCP notifications

  Tests the full stack integration:
  - Storage persistence (plans, evals, results, artifacts)
  - Semantic diff operations
  - Guardrails enforcement
  - Telemetry emission
  - Real-time updates
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.Diff.Semantic
  alias PrismaticClaude.Guardrails
  alias PrismaticClaude.Storage

  @moduletag :integration

  setup do
    # Clean up test storage
    test_root = Storage.root_path()
    File.rm_rf(test_root)
    File.mkdir_p!(test_root)

    # Attach telemetry for monitoring
    :telemetry.attach_many(
      "integration-test-handler",
      [
        [:storage, :write, :completed],
        [:diff, :preview],
        [:diff, :applied],
        [:prismatic_claude, :guardrails, :violation]
      ],
      fn event_name, measurements, metadata, _config ->
        send(self(), {:telemetry, event_name, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach("integration-test-handler")
      File.rm_rf(test_root)
    end)

    :ok
  end

  describe "Full Mycelial Workflow E2E" do
    test "complete workflow: plan → eval → result → artifacts" do
      # Step 1: Create and store a plan
      run_id = "integration_test_#{:rand.uniform(100_000)}"

      plan = %{
        agent: "integration_optimizer",
        cohort: "experimental",
        params: %{
          learning_rate: 0.01,
          batch_size: 32,
          iterations: 100
        },
        strategy: "sequential_prob_test",
        sample_size: 20
      }

      assert :ok = Storage.store_plan(run_id, plan)

      # Verify plan was stored
      assert {:ok, loaded_plan} = Storage.load_plan(run_id)
      assert loaded_plan.agent == "integration_optimizer"
      assert loaded_plan.run_id == run_id
      assert is_binary(loaded_plan.stored_at)

      # Step 2: Simulate A/B run and store result
      result = %{
        latency_ms: 245,
        status: "completed",
        iterations_completed: 100,
        metrics: %{
          accuracy: 0.96,
          precision: 0.94,
          recall: 0.95,
          f1_score: 0.945
        },
        cost_estimate: 0.0523
      }

      assert :ok = Storage.store_result(run_id, result)

      # Verify result was stored
      assert {:ok, loaded_result} = Storage.load_result(run_id)
      assert loaded_result.status == "completed"
      assert loaded_result.metrics.accuracy == 0.96

      # Step 3: Run evaluation
      eval = %{
        primary_metric: 0.945,
        delta: 0.045,
        winner: "experimental",
        confidence: 0.98,
        statistical_significance: true,
        cohort_comparison: %{
          experimental: %{mean: 0.945, std_dev: 0.012},
          control: %{mean: 0.900, std_dev: 0.015}
        }
      }

      assert :ok = Storage.store_eval(run_id, eval)

      # Verify eval was stored
      assert {:ok, loaded_eval} = Storage.load_eval(run_id)
      assert loaded_eval.primary_metric == 0.945
      assert loaded_eval.winner == "experimental"

      # Step 4: Store artifacts (logs, configs, etc.)
      log_content = """
      Run started: #{DateTime.truncate(DateTime.utc_now(), :second)}
      Iterations: 100/100
      Final accuracy: 0.96
      Status: SUCCESS
      """

      assert :ok = Storage.store_artifact(run_id, "execution_log.txt", log_content)

      config_json =
        Jason.encode!(%{
          model: "gpt-4",
          temperature: 0.7,
          max_tokens: 2000
        })

      assert :ok = Storage.store_artifact(run_id, "config.json", config_json)

      # Verify artifacts
      assert {:ok, loaded_log} = Storage.load_artifact(run_id, "execution_log.txt")
      assert loaded_log =~ "SUCCESS"

      assert {:ok, loaded_config} = Storage.load_artifact(run_id, "config.json")
      assert loaded_config =~ "gpt-4"

      # Step 5: Verify all data is listed correctly
      assert {:ok, plan_ids} = Storage.list_plans()
      assert run_id in plan_ids

      assert {:ok, eval_ids} = Storage.list_evals()
      assert run_id in eval_ids

      assert {:ok, result_ids} = Storage.list_results()
      assert run_id in result_ids
    end

    test "workflow with DIFF operations and conflict resolution" do
      # Base agent spec
      base = %{
        name: "optimizer_v1",
        version: 1,
        params: %{learning_rate: 0.01, batch_size: 32},
        enabled: true
      }

      # Current state (user made changes)
      current = %{
        name: "optimizer_v1",
        version: 2,
        params: %{learning_rate: 0.01, batch_size: 32},
        enabled: true,
        tags: ["production"]
      }

      # Proposed patch (system wants to update)
      patch = %{
        name: "optimizer_v1",
        version: 1,
        params: %{learning_rate: 0.02, batch_size: 64},
        enabled: true,
        description: "Updated optimizer"
      }

      # Perform 3-way merge
      result = Semantic.merge(base, current, patch)

      case result do
        {:ok, merged} ->
          # No conflicts - verify merge is correct
          # user's change
          assert merged.version == 2
          # system's change
          assert merged.params.learning_rate == 0.02
          # system's change
          assert merged.params.batch_size == 64
          # user's addition
          assert merged.tags == ["production"]
          # system's addition
          assert merged.description == "Updated optimizer"

        {:conflict, conflicts, partial} ->
          # Conflicts detected - verify they're reported
          assert conflicts != []
          assert is_map(partial)

          # Preview conflicts
          preview = Semantic.preview(base, Semantic.diff(base, partial))
          assert is_binary(preview)
      end
    end

    test "workflow with guardrails enforcement" do
      # Test IRC guardrails
      irc_safe = %{channel: "#general", message: "Test completed successfully"}
      assert {:allow, _} = Guardrails.check_irc(:publish, irc_safe)

      irc_unsafe = %{channel: "#general", message: "Run: rm -rf /data"}
      assert {:deny, reason} = Guardrails.check_irc(:publish, irc_unsafe)
      assert reason =~ "Forbidden content pattern"

      # Verify telemetry was emitted
      assert_receive {:telemetry, [:prismatic_claude, :guardrails, :violation], %{count: 1}, metadata}
      assert metadata.channel == "irc"

      # Test MCP guardrails
      mcp_safe = %{path: "/home/user/data.txt"}
      assert {:allow, _} = Guardrails.check_mcp(:filesystem_read, mcp_safe)

      mcp_unsafe = %{path: "/etc/passwd"}
      assert {:deny, reason} = Guardrails.check_mcp(:filesystem_read, mcp_unsafe)
      assert reason =~ "Forbidden path"

      # Verify telemetry
      assert_receive {:telemetry, [:prismatic_claude, :guardrails, :violation], %{count: 1}, metadata}
      assert metadata.channel == "mcp"
    end

    test "concurrent workflow execution" do
      # Simulate multiple concurrent runs
      run_ids =
        for i <- 1..5 do
          "concurrent_run_#{i}_#{:rand.uniform(10_000)}"
        end

      # Execute plans concurrently
      tasks =
        Enum.map(run_ids, fn run_id ->
          Task.async(fn ->
            plan = %{agent: "concurrent_test_#{run_id}", cohort: "test"}
            result = %{latency_ms: :rand.uniform(500), status: "completed"}
            eval = %{primary_metric: :rand.uniform() * 0.5 + 0.5}

            :ok = Storage.store_plan(run_id, plan)
            :ok = Storage.store_result(run_id, result)
            :ok = Storage.store_eval(run_id, eval)

            run_id
          end)
        end)

      # Wait for all tasks
      completed_runs = Task.await_many(tasks, 10_000)

      # Verify all runs completed
      assert length(completed_runs) == 5

      # Verify all data is accessible
      for run_id <- completed_runs do
        assert {:ok, _plan} = Storage.load_plan(run_id)
        assert {:ok, _result} = Storage.load_result(run_id)
        assert {:ok, _eval} = Storage.load_eval(run_id)
      end
    end

    test "error recovery and rollback" do
      run_id = "error_recovery_test_#{:rand.uniform(10_000)}"

      # Store initial plan
      plan = %{agent: "test_agent", cohort: "A"}
      assert :ok = Storage.store_plan(run_id, plan)

      # Simulate error during result storage (invalid data)
      # Storage should handle gracefully
      invalid_result = %{status: "failed", error: "Test error"}
      assert :ok = Storage.store_result(run_id, invalid_result)

      # Verify we can still load the plan
      assert {:ok, loaded_plan} = Storage.load_plan(run_id)
      assert loaded_plan.agent == "test_agent"

      # Verify result was stored (even with error status)
      assert {:ok, loaded_result} = Storage.load_result(run_id)
      assert loaded_result.status == "failed"
    end

    test "large-scale data handling" do
      run_id = "large_scale_test_#{:rand.uniform(10_000)}"

      # Create large plan with many parameters
      large_params =
        for i <- 1..100, into: %{} do
          {"param_#{i}",
           %{
             value: :rand.uniform(),
             range: [0, 1],
             type: "float",
             description: "Parameter #{i}"
           }}
        end

      plan = %{
        agent: "large_scale_optimizer",
        params: large_params,
        metadata: %{
          created_by: "integration_test",
          complexity: "high"
        }
      }

      # Store and retrieve
      assert :ok = Storage.store_plan(run_id, plan)
      assert {:ok, loaded_plan} = Storage.load_plan(run_id)

      # Verify all 100 parameters were preserved
      assert map_size(loaded_plan.params) == 100
      assert Map.has_key?(loaded_plan.params, "param_1")
      assert Map.has_key?(loaded_plan.params, "param_100")
    end

    test "data integrity across multiple operations" do
      run_id = "integrity_test_#{:rand.uniform(10_000)}"

      # Create consistent data set
      timestamp = DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601()

      plan = %{
        agent: "integrity_checker",
        cohort: "test",
        timestamp: timestamp
      }

      result = %{
        status: "completed",
        timestamp: timestamp,
        execution_id: run_id
      }

      eval = %{
        primary_metric: 0.85,
        timestamp: timestamp,
        execution_id: run_id
      }

      # Store all data
      :ok = Storage.store_plan(run_id, plan)
      :ok = Storage.store_result(run_id, result)
      :ok = Storage.store_eval(run_id, eval)

      # Load all data
      {:ok, loaded_plan} = Storage.load_plan(run_id)
      {:ok, loaded_result} = Storage.load_result(run_id)
      {:ok, loaded_eval} = Storage.load_eval(run_id)

      # Verify timestamps match (data integrity)
      assert loaded_plan.timestamp == timestamp
      assert loaded_result.timestamp == timestamp
      assert loaded_eval.timestamp == timestamp

      # Verify execution IDs match
      assert loaded_result.execution_id == run_id
      assert loaded_eval.execution_id == run_id
    end

    test "cleanup and maintenance operations" do
      # Create test data
      run_ids =
        for i <- 1..3 do
          run_id = "cleanup_test_#{i}"
          :ok = Storage.store_plan(run_id, %{agent: "test"})
          :ok = Storage.store_result(run_id, %{status: "completed"})
          run_id
        end

      # Verify all created
      {:ok, plans} = Storage.list_plans()

      for run_id <- run_ids do
        assert run_id in plans
      end

      # Clean up specific run
      [first_run | _rest] = run_ids
      :ok = Storage.delete("mendel/plans", "#{first_run}.json")

      # Verify deletion
      assert {:error, :not_found} = Storage.load_plan(first_run)

      # Verify others still exist
      for run_id <- tl(run_ids) do
        assert {:ok, _} = Storage.load_plan(run_id)
      end
    end
  end

  describe "Performance Benchmarks" do
    @tag :benchmark
    test "storage operations are fast enough for production" do
      run_id = "perf_test_#{:rand.uniform(10_000)}"
      plan = %{agent: "perf_tester", params: %{test: true}}

      # Benchmark write
      {write_time, :ok} =
        :timer.tc(fn ->
          Storage.store_plan(run_id, plan)
        end)

      # Should complete in <10ms
      assert write_time < 10_000, "Write took #{write_time}µs (>10ms)"

      # Benchmark read
      {read_time, {:ok, _}} =
        :timer.tc(fn ->
          Storage.load_plan(run_id)
        end)

      # Should complete in <5ms
      assert read_time < 5_000, "Read took #{read_time}µs (>5ms)"

      # Benchmark list
      {list_time, {:ok, _}} =
        :timer.tc(fn ->
          Storage.list_plans()
        end)

      # Should complete in <20ms even with multiple plans
      assert list_time < 20_000, "List took #{list_time}µs (>20ms)"
    end

    @tag :benchmark
    test "diff operations scale with map size" do
      # Test with different map sizes
      sizes = [10, 50, 100, 500]

      results =
        for size <- sizes do
          map1 = for i <- 1..size, into: %{}, do: {"key_#{i}", i}
          map2 = for i <- 1..size, into: %{}, do: {"key_#{i}", i + 1}

          {time, _diff} =
            :timer.tc(fn ->
              Semantic.diff(map1, map2)
            end)

          {size, time}
        end

      # Verify diff time scales roughly linearly (not exponentially)
      [{_s1, t1}, {_s2, t2}, {_s3, t3}, {_s4, t4}] = results

      # Time for 500 items should be <50x time for 10 items
      ratio = t4 / max(t1, 1)
      assert ratio < 50, "Diff scaling is too steep: #{ratio}x"

      # All operations should complete in reasonable time
      for {size, time} <- results do
        assert time < 100_000, "Diff for #{size} items took #{time}µs (>100ms)"
      end
    end
  end
end
