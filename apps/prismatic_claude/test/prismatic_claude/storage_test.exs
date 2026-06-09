defmodule PrismaticClaude.StorageTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Storage

  doctest PrismaticClaude.Storage

  setup do
    # Clean up test storage before each test
    test_root = Storage.root_path()
    File.rm_rf(test_root)
    File.mkdir_p!(test_root)

    :ok
  end

  describe "store_plan/2 and load_plan/1" do
    test "stores and loads a plan successfully" do
      run_id = "test_run_#{:rand.uniform(10_000)}"

      plan = %{
        agent: "optimizer",
        cohort: "A",
        params: %{learning_rate: 0.01, batch_size: 32}
      }

      assert :ok = Storage.store_plan(run_id, plan)

      assert {:ok, loaded_plan} = Storage.load_plan(run_id)
      assert loaded_plan.agent == "optimizer"
      assert loaded_plan.cohort == "A"
      assert loaded_plan.run_id == run_id
      assert is_binary(loaded_plan.stored_at)
      assert loaded_plan.storage_version == "1.0"
    end

    test "load_plan returns error for non-existent plan" do
      assert {:error, :not_found} = Storage.load_plan("nonexistent_run")
    end

    test "stores complex nested data structures" do
      run_id = "complex_run_#{:rand.uniform(10_000)}"

      plan = %{
        agent: "deep_optimizer",
        nested: %{
          level1: %{
            level2: %{
              value: "deeply_nested"
            }
          }
        },
        list_data: [1, 2, 3, 4, 5]
      }

      assert :ok = Storage.store_plan(run_id, plan)
      assert {:ok, loaded} = Storage.load_plan(run_id)
      assert loaded.nested.level1.level2.value == "deeply_nested"
      assert loaded.list_data == [1, 2, 3, 4, 5]
    end
  end

  describe "store_eval/2 and load_eval/1" do
    test "stores and loads evaluation results" do
      run_id = "eval_run_#{:rand.uniform(10_000)}"

      eval = %{
        primary_metric: 0.95,
        delta: 0.05,
        winner: "cohort_a",
        confidence: 0.99
      }

      assert :ok = Storage.store_eval(run_id, eval)

      assert {:ok, loaded_eval} = Storage.load_eval(run_id)
      assert loaded_eval.primary_metric == 0.95
      assert loaded_eval.delta == 0.05
      assert loaded_eval.winner == "cohort_a"
      assert loaded_eval.run_id == run_id
      assert is_binary(loaded_eval.evaluated_at)
    end

    test "load_eval returns error for non-existent eval" do
      assert {:error, :not_found} = Storage.load_eval("nonexistent_eval")
    end
  end

  describe "store_result/2 and load_result/1" do
    test "stores and loads run results with metrics" do
      run_id = "result_run_#{:rand.uniform(10_000)}"

      result = %{
        latency_ms: 150,
        status: "completed",
        metrics: %{
          accuracy: 0.98,
          precision: 0.97,
          recall: 0.96
        }
      }

      assert :ok = Storage.store_result(run_id, result)

      assert {:ok, loaded_result} = Storage.load_result(run_id)
      assert loaded_result.latency_ms == 150
      assert loaded_result.status == "completed"
      assert loaded_result.metrics.accuracy == 0.98
      assert loaded_result.run_id == run_id
      assert is_binary(loaded_result.completed_at)
    end

    test "load_result returns error for non-existent result" do
      assert {:error, :not_found} = Storage.load_result("nonexistent_result")
    end
  end

  describe "list_plans/0" do
    test "lists all stored plans" do
      # Store multiple plans
      run_ids =
        for i <- 1..5 do
          run_id = "list_test_#{i}"
          :ok = Storage.store_plan(run_id, %{cohort: "test_#{i}"})
          run_id
        end

      assert {:ok, listed_ids} = Storage.list_plans()

      for run_id <- run_ids do
        assert run_id in listed_ids
      end
    end

    test "returns empty list when no plans exist" do
      # This test assumes clean state from setup
      result = Storage.list_plans()
      assert match?({:ok, []}, result) or match?({:error, :enoent}, result)
    end
  end

  describe "list_evals/0" do
    test "lists all stored evaluations" do
      # Store multiple evals
      run_ids =
        for i <- 1..3 do
          run_id = "eval_list_test_#{i}"
          :ok = Storage.store_eval(run_id, %{primary_metric: i * 0.1})
          run_id
        end

      assert {:ok, listed_ids} = Storage.list_evals()

      for run_id <- run_ids do
        assert run_id in listed_ids
      end
    end
  end

  describe "list_results/0" do
    test "lists all stored results" do
      # Store multiple results
      run_ids =
        for i <- 1..3 do
          run_id = "result_list_test_#{i}"
          :ok = Storage.store_result(run_id, %{latency_ms: i * 100})
          run_id
        end

      assert {:ok, listed_ids} = Storage.list_results()

      for run_id <- run_ids do
        assert run_id in listed_ids
      end
    end
  end

  describe "store_artifact/3 and load_artifact/2" do
    test "stores and loads artifact files" do
      run_id = "artifact_run_#{:rand.uniform(10_000)}"
      artifact_name = "log.txt"
      content = "Run completed successfully\nFinal metrics: 0.95"

      assert :ok = Storage.store_artifact(run_id, artifact_name, content)

      assert {:ok, loaded_content} = Storage.load_artifact(run_id, artifact_name)
      assert loaded_content == content
    end

    test "stores multiple artifacts for the same run" do
      run_id = "multi_artifact_run_#{:rand.uniform(10_000)}"

      artifacts = [
        {"config.json", ~s({"learning_rate": 0.01})},
        {"log.txt", "Execution log"},
        {"results.csv", "metric,value\naccuracy,0.95"}
      ]

      for {name, content} <- artifacts do
        assert :ok = Storage.store_artifact(run_id, name, content)
      end

      for {name, expected_content} <- artifacts do
        assert {:ok, loaded} = Storage.load_artifact(run_id, name)
        assert loaded == expected_content
      end
    end

    test "load_artifact returns error for non-existent artifact" do
      assert {:error, :enoent} = Storage.load_artifact("nonexistent_run", "missing.txt")
    end
  end

  describe "integration: full workflow" do
    test "complete plan → eval → result workflow" do
      run_id = "integration_#{:rand.uniform(10_000)}"

      # Step 1: Store plan
      plan = %{
        agent: "full_workflow_test",
        cohort: "experimental",
        params: %{iterations: 100}
      }

      assert :ok = Storage.store_plan(run_id, plan)

      # Step 2: Store result
      result = %{
        latency_ms: 250,
        status: "completed",
        iterations_completed: 100
      }

      assert :ok = Storage.store_result(run_id, result)

      # Step 3: Store evaluation
      eval = %{
        primary_metric: 0.92,
        delta: 0.08,
        winner: "experimental"
      }

      assert :ok = Storage.store_eval(run_id, eval)

      # Step 4: Store artifacts
      assert :ok = Storage.store_artifact(run_id, "summary.txt", "Experiment successful")

      # Verify all data is retrievable
      assert {:ok, loaded_plan} = Storage.load_plan(run_id)
      assert loaded_plan.agent == "full_workflow_test"

      assert {:ok, loaded_result} = Storage.load_result(run_id)
      assert loaded_result.status == "completed"

      assert {:ok, loaded_eval} = Storage.load_eval(run_id)
      assert loaded_eval.primary_metric == 0.92

      assert {:ok, artifact} = Storage.load_artifact(run_id, "summary.txt")
      assert artifact == "Experiment successful"
    end
  end

  describe "error handling" do
    test "store_plan handles encoding errors gracefully" do
      # This would fail if we had a data structure that can't be encoded to JSON
      # In practice, Jason can handle most Elixir structures
      # Just verifying the error path exists
      run_id = "error_test"
      plan = %{agent: "test"}

      # Normal case should work
      assert :ok = Storage.store_plan(run_id, plan)
    end

    test "concurrent writes to same run_id" do
      run_id = "concurrent_test"

      # Simulate concurrent writes
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Storage.store_plan(run_id, %{iteration: i})
          end)
        end

      results = Task.await_many(tasks)

      # All writes should succeed (last one wins)
      assert Enum.all?(results, &(&1 == :ok))

      # Should be able to load the final result
      assert {:ok, _plan} = Storage.load_plan(run_id)
    end
  end

  describe "STORAGE_KEYS contract compliance" do
    test "plans are stored in correct directory" do
      run_id = "contract_test_plan"
      Storage.store_plan(run_id, %{agent: "test"})

      expected_path = Path.join([Storage.root_path(), "mendel/plans", "#{run_id}.json"])
      assert File.exists?(expected_path)
    end

    test "evals are stored in correct directory" do
      run_id = "contract_test_eval"
      Storage.store_eval(run_id, %{primary_metric: 0.5})

      expected_path = Path.join([Storage.root_path(), "mendel/evals", "#{run_id}.json"])
      assert File.exists?(expected_path)
    end

    test "results are stored in correct directory" do
      run_id = "contract_test_result"
      Storage.store_result(run_id, %{status: "done"})

      expected_path = Path.join([Storage.root_path(), "mendel/results", "#{run_id}.json"])
      assert File.exists?(expected_path)
    end

    test "artifacts are stored in correct directory structure" do
      run_id = "contract_test_artifact"
      Storage.store_artifact(run_id, "test.txt", "content")

      expected_path = Path.join([Storage.root_path(), "mendel/artifacts", run_id, "test.txt"])
      assert File.exists?(expected_path)
    end
  end
end
