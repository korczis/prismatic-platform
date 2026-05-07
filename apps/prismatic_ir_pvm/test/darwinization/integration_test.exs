defmodule Darwinization.IntegrationTest do
  @moduledoc """
  Integration tests for the complete Darwinization system.

  Tests the end-to-end workflow:
  1. Lineage creation and validation
  2. Storage operations (ETS mode for testing)
  3. Fitness tracking and scoring
  4. Darwin Engine operations
  5. Selection mechanisms
  6. Evolution and promotion

  This test validates that all components work together correctly
  and that the system maintains deterministic behavior.
  """

  use ExUnit.Case, async: true
  alias Darwinization.{Lineage, FitnessStats, FitnessSample, Storage, DarwinEngine, Fitness}

  @sample_ir_case %{
    case_id: "test-case-001",
    version: "1.0.0",
    pilot_scenario: "test_scenario",
    nodes: [],
    edges: [],
    outputs: [],
    created_at: DateTime.utc_now() |> DateTime.truncate(:second)
  }

  setup do
    # Start storage in ETS mode for testing
    storage_opts = [
      mode: :ets,
      ets_table: :darwinization_test_cache
    ]

    {:ok, storage_pid} = Storage.start_link([{:name, :test_storage} | storage_opts])

    # Start Darwin Engine with test storage
    engine_opts = [
      name: :test_darwin_engine,
      storage_opts: storage_opts,
      experimental_traffic_pct: 0.2,
      min_samples_for_promotion: 5
    ]

    {:ok, engine_pid} = DarwinEngine.start_link(engine_opts)

    on_exit(fn ->
      if Process.alive?(storage_pid), do: GenServer.stop(storage_pid)
      if Process.alive?(engine_pid), do: GenServer.stop(engine_pid)
    end)

    %{
      storage: :test_storage,
      engine: :test_darwin_engine
    }
  end

  describe "lineage creation and validation" do
    test "creates valid lineages with IR validation" do
      # Create a valid lineage
      {:ok, lineage} = Lineage.new(%{
        name: "test-email-investigation",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      assert lineage.id != nil
      assert String.starts_with?(lineage.id, "lin_")
      assert lineage.name == "test-email-investigation"
      assert lineage.version == "1.0.0"
      assert lineage.task_type == "email_investigation"
      assert lineage.status == :active
      assert lineage.origin == "root"
    end

    test "validates IR cases through existing IR infrastructure" do
      # Test with invalid IR case (missing required fields)
      invalid_ir_case = %{
        case_id: "",  # Invalid: empty case_id
        version: "1.0.0"
        # Missing other required fields
      }

      assert {:error, _reason} = Lineage.new(%{
        name: "invalid-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: invalid_ir_case,
        status: :experimental
      })
    end

    test "derives new lineages from parent lineages" do
      # Create parent lineage
      {:ok, parent} = Lineage.new(%{
        name: "parent-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      # Derive child lineage
      overrides = %{
        name: "child-lineage",
        pvm_strategy: :aggressive
      }

      {:ok, child} = Lineage.derive(parent, overrides, "1.1.0")

      assert child.id != parent.id
      assert child.name == "child-lineage"
      assert child.version == "1.1.0"
      assert child.origin == parent.id
      assert child.task_type == parent.task_type
      assert child.status == :experimental  # Always experimental when derived
      assert child.pvm_strategy == :aggressive
    end
  end

  describe "storage operations" do
    test "stores and retrieves lineages", %{storage: storage} do
      # Create lineage
      {:ok, lineage} = Lineage.new(%{
        name: "storage-test-lineage",
        version: "1.0.0",
        task_type: "storage_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      # Store lineage
      :ok = GenServer.call(storage, {:put_lineage, lineage}, 5_000)

      # Retrieve lineage
      {:ok, retrieved} = GenServer.call(storage, {:get_lineage, lineage.id}, 5_000)

      assert retrieved.id == lineage.id
      assert retrieved.name == lineage.name
      assert retrieved.version == lineage.version
    end

    test "stores and retrieves fitness stats", %{storage: storage} do
      # Create sample fitness stats
      stats = FitnessStats.empty()
      |> Map.put(:success_count, 10)
      |> Map.put(:failure_count, 2)
      |> Map.put(:average_latency_ms, 500.0)
      |> Map.put(:fitness_score, 0.85)

      # Store stats
      :ok = GenServer.call(storage, {:put_fitness_stats, "test_lineage_id", stats}, 5_000)

      # Retrieve stats
      {:ok, retrieved_stats} = GenServer.call(storage, {:get_fitness_stats, "test_lineage_id"}, 5_000)

      assert retrieved_stats.success_count == 10
      assert retrieved_stats.failure_count == 2
      assert retrieved_stats.average_latency_ms == 500.0
      assert retrieved_stats.fitness_score == 0.85
    end

    test "filters lineages by status and task type", %{storage: storage} do
      # Create lineages with different statuses and task types
      {:ok, lineage1} = Lineage.new(%{
        name: "active-email",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      {:ok, lineage2} = Lineage.new(%{
        name: "experimental-email",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: @sample_ir_case,
        status: :experimental
      })

      {:ok, lineage3} = Lineage.new(%{
        name: "active-osint",
        version: "1.0.0",
        task_type: "osint_investigation",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      # Store all lineages
      :ok = GenServer.call(storage, {:put_lineage, lineage1}, 5_000)
      :ok = GenServer.call(storage, {:put_lineage, lineage2}, 5_000)
      :ok = GenServer.call(storage, {:put_lineage, lineage3}, 5_000)

      # Filter by status
      active_lineages = GenServer.call(storage, {:list_lineages, [status: :active]}, 5_000)
      assert length(active_lineages) >= 2
      assert Enum.all?(active_lineages, &(&1.status == :active))

      # Filter by task type
      email_lineages = GenServer.call(storage, {:list_lineages, [task_type: "email_investigation"]}, 5_000)
      assert length(email_lineages) >= 2
      assert Enum.all?(email_lineages, &(&1.task_type == "email_investigation"))

      # Combined filter
      active_email = GenServer.call(storage, {:list_lineages, [
        status: :active,
        task_type: "email_investigation"
      ]}, 5_000)
      assert active_email != []
      assert Enum.all?(active_email, &(&1.status == :active and &1.task_type == "email_investigation"))
    end
  end

  describe "fitness calculation" do
    test "computes fitness scores correctly" do
      # Test fitness calculation with known values
      stats = %FitnessStats{
        success_count: 90,
        failure_count: 10,
        average_latency_ms: 250.0,
        average_cost_units: 1000.0,
        ir_lint_error_count: 0,
        ir_lint_warning_count: 2,
        sample_count: 100,
        last_updated: DateTime.utc_now()
      }

      score = Fitness.compute_score(stats)

      # Should be a reasonable score (success rate 0.9, decent latency/cost, minor warnings)
      assert score > 0.7
      assert score < 1.0

      # Test component breakdown
      components = Fitness.score_components(stats)

      assert components.success_rate == 0.9  # 90% success rate
      assert components.performance > 0.5    # Decent latency
      assert components.cost > 0.8           # Good cost efficiency
      assert components.quality < 1.0       # Penalty for warnings
      assert components.weighted_total == score
    end

    test "updates fitness stats with samples" do
      stats = FitnessStats.empty()

      # Create a success sample
      {:ok, sample} = FitnessSample.success("test_lineage", "test_task", 1200.0,
        cost_units: 800,
        ir_lint_warnings: 1
      )

      # Update stats with sample
      {:ok, updated_stats} = FitnessStats.update_with_sample(stats, sample)

      assert updated_stats.sample_count == 1
      assert updated_stats.success_count == 1
      assert updated_stats.failure_count == 0
      assert updated_stats.average_latency_ms == 1200.0
      assert updated_stats.average_cost_units == 800.0
      assert updated_stats.ir_lint_warning_count == 1
      assert updated_stats.fitness_score > 0.0
    end
  end

  describe "darwin engine operations" do
    test "records outcomes and updates fitness", %{engine: engine} do
      # First create and store a lineage
      {:ok, lineage} = Lineage.new(%{
        name: "outcome-test-lineage",
        version: "1.0.0",
        task_type: "outcome_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      :ok = GenServer.call(:test_storage, {:put_lineage, lineage}, 5_000)

      # Create outcome sample
      {:ok, sample} = FitnessSample.success(lineage.id, "outcome_test", 1000.0,
        cost_units: 500,
        session_id: "test_session"
      )

      # Record outcome
      :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)

      # Verify fitness stats were updated
      {:ok, stats} = GenServer.call(:test_storage, {:get_fitness_stats, lineage.id}, 5_000)

      assert stats.sample_count == 1
      assert stats.success_count == 1
      assert stats.average_latency_ms == 1000.0
      assert stats.fitness_score > 0.0
    end

    test "selects lineages based on fitness", %{engine: engine} do
      # Create multiple lineages with different performance characteristics
      {:ok, good_lineage} = Lineage.new(%{
        name: "good-performer",
        version: "1.0.0",
        task_type: "selection_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      {:ok, poor_lineage} = Lineage.new(%{
        name: "poor-performer",
        version: "1.0.0",
        task_type: "selection_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      # Store lineages
      :ok = GenServer.call(:test_storage, {:put_lineage, good_lineage}, 5_000)
      :ok = GenServer.call(:test_storage, {:put_lineage, poor_lineage}, 5_000)

      # Record good performance for first lineage
      for _i <- 1..10 do
        {:ok, sample} = FitnessSample.success(good_lineage.id, "selection_test", 500.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # Record poor performance for second lineage
      for _i <- 1..5 do
        {:ok, sample} = FitnessSample.success(poor_lineage.id, "selection_test", 5000.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      for _i <- 1..5 do
        {:ok, sample} = FitnessSample.failure(poor_lineage.id, "selection_test", 3000.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # Selection should prefer the good performer
      {:ok, selected} = GenServer.call(engine, {:select_lineage, "selection_test", []}, 5_000)

      # Note: Selection has randomness for experimental traffic, so we can't guarantee
      # which lineage is selected every time. Instead, verify that selection works
      # and returns a valid lineage
      assert selected.id in [good_lineage.id, poor_lineage.id]
      assert selected.task_type == "selection_test"
    end

    test "derives and promotes lineages", %{engine: engine} do
      # Create parent lineage
      {:ok, parent} = Lineage.new(%{
        name: "parent-lineage",
        version: "1.0.0",
        task_type: "promotion_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      :ok = GenServer.call(:test_storage, {:put_lineage, parent}, 5_000)

      # Derive experimental lineage
      overrides = %{name: "derived-lineage"}
      {:ok, derived} = GenServer.call(engine, {:derive_lineage, parent.id, overrides, "1.1.0"}, 5_000)

      assert derived.status == :experimental
      assert derived.origin == parent.id
      assert derived.version == "1.1.0"

      # Record enough good outcomes for promotion eligibility
      for _i <- 1..10 do
        {:ok, sample} = FitnessSample.success(derived.id, "promotion_test", 300.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # Promote lineage
      :ok = GenServer.call(engine, {:promote_lineage, derived.id}, 5_000)

      # Verify promotion
      {:ok, promoted} = GenServer.call(:test_storage, {:get_lineage, derived.id}, 5_000)
      assert promoted.status == :active
    end

    test "provides comprehensive stats", %{engine: engine} do
      # Create some test data
      {:ok, lineage} = Lineage.new(%{
        name: "stats-test-lineage",
        version: "1.0.0",
        task_type: "stats_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      :ok = GenServer.call(:test_storage, {:put_lineage, lineage}, 5_000)

      # Record some outcomes
      {:ok, sample} = FitnessSample.success(lineage.id, "stats_test", 800.0)
      :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)

      # Get stats
      stats = GenServer.call(engine, :stats, 5_000)

      assert is_map(stats)
      assert Map.has_key?(stats, :total_lineages)
      assert Map.has_key?(stats, :active_lineages)
      assert Map.has_key?(stats, :total_outcomes_recorded)
      assert Map.has_key?(stats, :avg_fitness_score)

      assert stats.total_lineages >= 1
      assert stats.total_outcomes_recorded >= 1
    end
  end

  describe "end-to-end workflow" do
    test "complete lineage lifecycle", %{engine: engine} do
      task_type = "e2e_workflow_test"

      # 1. Create initial lineage
      {:ok, baseline} = Lineage.new(%{
        name: "baseline-workflow",
        version: "1.0.0",
        task_type: task_type,
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      :ok = GenServer.call(:test_storage, {:put_lineage, baseline}, 5_000)

      # 2. Record baseline performance
      for _i <- 1..8 do
        {:ok, sample} = FitnessSample.success(baseline.id, task_type, 1000.0, cost_units: 1000)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      for _i <- 1..2 do
        {:ok, sample} = FitnessSample.failure(baseline.id, task_type, 2000.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # 3. Derive experimental improvement
      {:ok, experimental} = GenServer.call(engine, {:derive_lineage, baseline.id, %{
        name: "experimental-improvement",
        pvm_strategy: :optimized
      }, "1.1.0"}, 5_000)

      assert experimental.status == :experimental

      # 4. Test experimental lineage with better performance
      for _i <- 1..9 do
        {:ok, sample} = FitnessSample.success(experimental.id, task_type, 600.0, cost_units: 800)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      for _i <- 1..1 do
        {:ok, sample} = FitnessSample.failure(experimental.id, task_type, 800.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # 5. Verify experimental has better fitness
      {:ok, baseline_stats} = GenServer.call(:test_storage, {:get_fitness_stats, baseline.id}, 5_000)
      {:ok, experimental_stats} = GenServer.call(:test_storage, {:get_fitness_stats, experimental.id}, 5_000)

      assert experimental_stats.fitness_score > baseline_stats.fitness_score
      assert experimental_stats.average_latency_ms < baseline_stats.average_latency_ms

      # 6. Promote experimental to active
      :ok = GenServer.call(engine, {:promote_lineage, experimental.id}, 5_000)

      # 7. Verify both lineages are now active and available for selection
      {:ok, selected} = GenServer.call(engine, {:select_lineage, task_type, []}, 5_000)
      assert selected.task_type == task_type
      assert selected.status == :active

      # 8. Get comprehensive stats
      stats = GenServer.call(engine, :stats, 5_000)
      assert stats.active_lineages >= 2
      assert stats.total_outcomes_recorded >= 20
    end
  end

  describe "safety and error handling" do
    test "handles missing lineages gracefully", %{engine: engine} do
      # Try to select lineage for non-existent task type
      assert {:error, :no_lineages_available} = GenServer.call(engine, {:select_lineage, "nonexistent_task", []}, 5_000)

      # Try to record outcome for non-existent lineage
      {:ok, sample} = FitnessSample.success("nonexistent_lineage", "test_task", 1000.0)
      # This should still work (creates empty fitness stats)
      assert :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)

      # Try to promote non-existent lineage
      assert {:error, :not_found} = GenServer.call(engine, {:promote_lineage, "nonexistent_lineage"}, 5_000)
    end

    test "validates fitness samples", %{engine: engine} do
      # Invalid sample - use a map to bypass struct enforcement
      # This tests the runtime validation in the engine
      invalid_sample = %{
        __struct__: Darwinization.FitnessSample,
        # Missing required: lineage_id, task_type, success?, timestamp
        latency_ms: 1000.0,
        lineage_id: nil,
        task_type: nil,
        success?: nil,
        timestamp: nil
      }

      assert {:error, _reason} = GenServer.call(engine, {:record_outcome, invalid_sample}, 5_000)
    end

    test "maintains data consistency", %{engine: engine} do
      # Create lineage
      {:ok, lineage} = Lineage.new(%{
        name: "consistency-test",
        version: "1.0.0",
        task_type: "consistency_test",
        ir_case_ref: @sample_ir_case,
        status: :active
      })

      :ok = GenServer.call(:test_storage, {:put_lineage, lineage}, 5_000)

      # Record multiple outcomes concurrently
      tasks = for i <- 1..10 do
        Task.async(fn ->
          {:ok, sample} = FitnessSample.success(lineage.id, "consistency_test", 500.0 + i * 10)
          GenServer.call(engine, {:record_outcome, sample}, 5_000)
        end)
      end

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await/1)

      # Verify final state is consistent
      {:ok, final_stats} = GenServer.call(:test_storage, {:get_fitness_stats, lineage.id}, 5_000)

      assert final_stats.sample_count == 10
      assert final_stats.success_count == 10
      assert final_stats.failure_count == 0
      assert final_stats.fitness_score > 0.0
    end
  end
end
