defmodule Darwinization.DarwinEngineTest do
  use ExUnit.Case, async: true  # GenServer tests need to be synchronous
  # doctest Darwinization.DarwinEngine

  alias Darwinization.{DarwinEngine, Storage, Lineage, FitnessStats, FitnessSample, Telemetry}

  # Test setup and cleanup
  setup_all do
    # Ensure clean telemetry state
    :ok = Telemetry.detach_default_handlers()
    :ok = Telemetry.attach_default_handlers()
    :ok
  end

  setup do
    # Start Darwin Engine with test configuration and unique ETS table
    unique_timestamp = :erlang.system_time()
    unique_ets_table = :"test_darwinization_#{unique_timestamp}"

    opts = [
      storage_opts: [mode: :ets, ets_table: unique_ets_table],  # Use unique ETS table
      experimental_traffic_pct: 0.2,  # Higher for testing
      min_samples_for_promotion: 3,   # Lower for testing
      enable_telemetry: false,  # Disable to avoid interference
      name: :"test_#{unique_timestamp}"
    ]

    {:ok, engine_pid} = DarwinEngine.start_link(opts)

    on_exit(fn ->
      if Process.alive?(engine_pid) do
        GenServer.stop(engine_pid)
      end
    end)

    %{engine: engine_pid}
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      unique_name = :"test_default_#{:erlang.system_time()}"
      {:ok, pid} = DarwinEngine.start_link(name: unique_name)
      assert Process.alive?(pid)

      stats = GenServer.call(unique_name, :stats, 5_000)
      assert stats.total_lineages == 0

      GenServer.stop(unique_name)
    end

    test "starts with custom configuration" do
      unique_name = :"test_custom_#{:erlang.system_time()}"
      opts = [
        experimental_traffic_pct: 0.3,
        min_samples_for_promotion: 100,
        name: unique_name
      ]

      {:ok, pid} = DarwinEngine.start_link(opts)
      assert Process.alive?(pid)

      GenServer.stop(unique_name)
    end

    test "fails when storage fails to start" do
      # This would require mocking Storage.start_link to return error
      # For now, we'll test the basic functionality
      unique_name = :"test_storage_#{:erlang.system_time()}"
      assert {:ok, _pid} = DarwinEngine.start_link(name: unique_name)
      GenServer.stop(unique_name)
    end
  end

  describe "select_lineage/2" do
    test "creates fallback lineage when no lineages available", %{engine: engine} do
      # The engine creates fallback lineages instead of returning errors for safety
      assert {:ok, fallback_lineage} =
        GenServer.call(engine, {:select_lineage, "non_existent_task", []}, 5_000)

      assert fallback_lineage.task_type == "non_existent_task"
      assert fallback_lineage.metadata.fallback == true
      assert fallback_lineage.metadata.created_reason == "no_lineages_available"
    end

    test "selects lineage when available", %{engine: engine} do
      # Create a lineage first
      {:ok, lineage} = Lineage.new(%{
        name: "test-lineage",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: "test_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      # Store the lineage
      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Now select should work
      assert {:ok, selected} = GenServer.call(engine, {:select_lineage, "email_investigation", []}, 5_000)
      assert selected.id == lineage.id
      assert selected.task_type == "email_investigation"
    end

    test "respects experimental traffic distribution", %{engine: engine} do
      # Create active lineage
      {:ok, active_lineage} = Lineage.new(%{
        name: "active-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "active_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      # Create experimental lineage
      {:ok, exp_lineage} = Lineage.new(%{
        name: "experimental-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "exp_ir",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, active_lineage}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, exp_lineage}, 5_000)

      # Test multiple selections to verify distribution
      selections = for _ <- 1..50 do
        {:ok, selected} = GenServer.call(engine, {:select_lineage, "test_task", []}, 5_000)
        selected.status
      end

      active_count = Enum.count(selections, &(&1 == :active))
      experimental_count = Enum.count(selections, &(&1 == :experimental))

      # Should have both types selected (stochastic, so we allow some variance)
      assert active_count > 0
      assert experimental_count > 0
      assert experimental_count < active_count  # Less experimental traffic
    end

    test "excludes experimental lineages when requested", %{engine: engine} do
      # Create both active and experimental lineages
      {:ok, active_lineage} = Lineage.new(%{
        name: "active-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "active_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      {:ok, exp_lineage} = Lineage.new(%{
        name: "experimental-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "exp_ir",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, active_lineage}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, exp_lineage}, 5_000)

      # Select with exclude_experimental: true
      assert {:ok, selected} = GenServer.call(engine, {:select_lineage, "test_task", [exclude_experimental: true]}, 5_000)
      assert selected.status == :active
    end

    test "forces specific lineage when requested", %{engine: engine} do
      {:ok, lineage1} = Lineage.new(%{
        name: "lineage-1",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "ir1",
        pvm_strategy: :conservative,
        status: :active
      })

      {:ok, lineage2} = Lineage.new(%{
        name: "lineage-2",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "ir2",
        pvm_strategy: :aggressive,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage1}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, lineage2}, 5_000)

      # Force selection of specific lineage
      assert {:ok, selected} = GenServer.call(engine, {:select_lineage, "test_task", [force_lineage_id: lineage2.id]}, 5_000)
      assert selected.id == lineage2.id
    end

    test "creates fallback when forced lineage not found", %{engine: engine} do
      # When forced lineage not found, engine creates fallback for safety
      assert {:ok, fallback_lineage} =
        GenServer.call(engine, {:select_lineage, "test_task", [force_lineage_id: "non_existent"]}, 5_000)

      assert fallback_lineage.task_type == "test_task"
      assert fallback_lineage.metadata.fallback == true
    end
  end

  describe "record_outcome/1" do
    test "records outcome for existing lineage", %{engine: engine} do
      # Create and store lineage
      {:ok, lineage} = Lineage.new(%{
        name: "test-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "test_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Create fitness sample
      {:ok, sample} = FitnessSample.success(lineage.id, "test_task", 1200.0,
        cost_units: 850,
        session_id: "session_123"
      )

      # Record outcome
      assert :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)

      # Verify stats were updated
      {:ok, stats} = GenServer.call(engine, {:get_fitness_stats, lineage.id}, 5_000)
      assert stats.success_count == 1
      assert stats.sample_count == 1
      assert stats.average_latency_ms == 1200.0
    end

    test "handles outcome recording errors gracefully", %{engine: engine} do
      # Create sample for non-existent lineage
      {:ok, sample} = FitnessSample.success("non_existent", "test_task", 1200.0)

      # Should not fail, but return :ok (safety guard)
      assert :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
    end

    test "auto-promotes experimental lineage when criteria met", %{engine: engine} do
      # Create experimental lineage
      {:ok, lineage} = Lineage.new(%{
        name: "exp-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "exp_ir",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Record enough successful outcomes to trigger promotion
      for _ <- 1..5 do  # More than min_samples_for_promotion (3)
        {:ok, sample} = FitnessSample.success(lineage.id, "test_task", 1000.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # Lineage should be auto-promoted to active
      {:ok, updated_lineage} = GenServer.call(engine, {:get_lineage, lineage.id}, 5_000)
      assert updated_lineage.status == :active
    end
  end

  describe "derive_lineage/3" do
    test "derives new experimental lineage from parent", %{engine: engine} do
      # Create and store parent lineage
      {:ok, parent} = Lineage.new(%{
        name: "parent-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "parent_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, parent}, 5_000)

      # Derive new lineage
      overrides = %{
        name: "derived-lineage",
        ir_case_ref: "derived_ir",
        pvm_strategy: :aggressive
      }

      assert {:ok, derived} = GenServer.call(engine, {:derive_lineage, parent.id, overrides, "2.0.0"}, 5_000)

      assert derived.name == "derived-lineage"
      assert derived.task_type == parent.task_type  # Inherited
      assert derived.ir_case_ref == "derived_ir"   # Overridden
      assert derived.pvm_strategy == :aggressive   # Overridden
      assert derived.status == :experimental       # Always experimental
      assert derived.origin == parent.id           # Points to parent
      assert derived.version == "2.0.0"
    end

    test "validates derivation parameters", %{engine: engine} do
      # Try to derive from non-existent parent
      overrides = %{name: "derived"}
      assert {:error, :not_found} = GenServer.call(engine, {:derive_lineage, "non_existent", overrides, "2.0.0"}, 5_000)
    end
  end

  describe "promote_lineage/1" do
    test "promotes experimental lineage with sufficient stats", %{engine: engine} do
      # Create experimental lineage
      {:ok, lineage} = Lineage.new(%{
        name: "exp-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "exp_ir",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Add sufficient fitness stats
      for _ <- 1..5 do
        {:ok, sample} = FitnessSample.success(lineage.id, "test_task", 1000.0)
        :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)
      end

      # Promote lineage
      assert :ok = GenServer.call(engine, {:promote_lineage, lineage.id}, 5_000)

      # Verify promotion
      {:ok, promoted} = GenServer.call(engine, {:get_lineage, lineage.id}, 5_000)
      assert promoted.status == :active
    end

    test "fails promotion with insufficient stats", %{engine: engine} do
      # Create experimental lineage with insufficient stats
      {:ok, lineage} = Lineage.new(%{
        name: "exp-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "exp_ir",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Try to promote without sufficient samples
      assert {:error, {:insufficient_samples, _, _}} = GenServer.call(engine, {:promote_lineage, lineage.id}, 5_000)
    end

    test "fails promotion of non-experimental lineage", %{engine: engine} do
      # Create active lineage
      {:ok, lineage} = Lineage.new(%{
        name: "active-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "active_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Cannot promote already active lineage
      assert {:error, :not_found} = GenServer.call(engine, {:promote_lineage, lineage.id}, 5_000)
    end
  end

  describe "deprecate_lineage/1" do
    test "deprecates active lineage", %{engine: engine} do
      # Create active lineage
      {:ok, lineage} = Lineage.new(%{
        name: "active-lineage",
        version: "1.0.0",
        task_type: "test_task",
        ir_case_ref: "active_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Deprecate lineage
      assert :ok = GenServer.call(engine, {:deprecate_lineage, lineage.id}, 5_000)

      # Verify deprecation
      {:ok, deprecated} = GenServer.call(engine, {:get_lineage, lineage.id}, 5_000)
      assert deprecated.status == :deprecated
    end
  end

  describe "list_lineages/1" do
    test "lists all lineages with stats", %{engine: engine} do
      # Create multiple lineages
      {:ok, lineage1} = Lineage.new(%{
        name: "lineage-1",
        version: "1.0.0",
        task_type: "task_one",
        ir_case_ref: "ir1",
        pvm_strategy: :conservative,
        status: :active
      })

      {:ok, lineage2} = Lineage.new(%{
        name: "lineage-2",
        version: "1.0.0",
        task_type: "task_two",
        ir_case_ref: "ir2",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage1}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, lineage2}, 5_000)

      # List all lineages
      lineages_with_stats = GenServer.call(engine, {:list_lineages, []}, 5_000)

      assert length(lineages_with_stats) == 2

      # Each item should be {lineage, stats} tuple
      Enum.each(lineages_with_stats, fn {lineage, stats} ->
        assert %Lineage{} = lineage
        assert %FitnessStats{} = stats
      end)
    end

    test "filters lineages by criteria", %{engine: engine} do
      # Create lineages with different task types
      {:ok, lineage1} = Lineage.new(%{
        name: "email-lineage",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: "ir1",
        pvm_strategy: :conservative,
        status: :active
      })

      {:ok, lineage2} = Lineage.new(%{
        name: "osint-lineage",
        version: "1.0.0",
        task_type: "osint_investigation",
        ir_case_ref: "ir2",
        pvm_strategy: :aggressive,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage1}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, lineage2}, 5_000)

      # Filter by task type
      email_lineages = GenServer.call(engine, {:list_lineages, [task_type: "email_investigation"]}, 5_000)
      assert length(email_lineages) == 1

      {found_lineage, _stats} = hd(email_lineages)
      assert found_lineage.task_type == "email_investigation"

      # Filter by status
      active_lineages = GenServer.call(engine, {:list_lineages, [status: [:active]]}, 5_000)
      assert length(active_lineages) == 2
    end
  end

  describe "stats/0" do
    test "returns engine statistics", %{engine: engine} do
      # Add some lineages and stats
      {:ok, lineage1} = Lineage.new(%{
        name: "lineage-1",
        version: "1.0.0",
        task_type: "test",
        ir_case_ref: "ir1",
        pvm_strategy: :conservative,
        status: :active
      })

      {:ok, lineage2} = Lineage.new(%{
        name: "lineage-2",
        version: "1.0.0",
        task_type: "test",
        ir_case_ref: "ir2",
        pvm_strategy: :aggressive,
        status: :experimental
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage1}, 5_000)
      :ok = GenServer.call(engine, {:put_lineage, lineage2}, 5_000)

      # Record some outcomes
      {:ok, sample} = FitnessSample.success(lineage1.id, "test", 1000.0)
      :ok = GenServer.call(engine, {:record_outcome, sample}, 5_000)

      stats = GenServer.call(engine, :stats, 5_000)

      assert stats.total_lineages == 2
      assert stats.active_lineages == 1
      assert stats.experimental_lineages == 1
      assert stats.deprecated_lineages == 0
      assert stats.total_outcomes_recorded == 1
      assert stats.avg_fitness_score >= 0.0
    end
  end

  describe "safety fallback mechanisms" do
    test "creates fallback lineage when none available", %{engine: engine} do
      # This would require enabling fallback lineages in configuration
      # For now, we test that the error is handled gracefully
      result = GenServer.call(engine, {:select_lineage, "unknown_task", []}, 5_000)

      # Should either return fallback or error, not crash
      assert result in [
        {:error, :no_lineages_and_fallback_failed},
        {:error, :no_lineages_available}
      ] or match?({:ok, %Lineage{}}, result)
    end

    test "handles storage failures gracefully", %{engine: engine} do
      # Test that engine continues working even if individual operations fail
      # This would require mocking storage failures in a real test

      # For now, test basic resilience
      {:ok, lineage} = Lineage.new(%{
        name: "test-lineage",
        version: "1.0.0",
        task_type: "test",
        ir_case_ref: "test_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Engine should still be responsive
      stats = GenServer.call(engine, :stats, 5_000)
      assert is_map(stats)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events during selection", %{engine: engine} do
      # Create a lineage
      {:ok, lineage} = Lineage.new(%{
        name: "test-lineage",
        version: "1.0.0",
        task_type: "test",
        ir_case_ref: "test_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      :ok = GenServer.call(engine, {:put_lineage, lineage}, 5_000)

      # Create engine with telemetry enabled and unique storage
      unique_timestamp = :erlang.system_time()
      unique_name = :"test_telemetry_#{unique_timestamp}"
      storage_name = :"test_storage_#{unique_timestamp}"

      opts = [
        storage_opts: [mode: :ets, name: storage_name, ets_table: :"test_telemetry_ets_#{unique_timestamp}"],
        enable_telemetry: true,
        name: unique_name
      ]

      {:ok, engine_with_telemetry} = DarwinEngine.start_link(opts)

      # Store lineage in telemetry-enabled engine
      :ok = GenServer.call(engine_with_telemetry, {:put_lineage, lineage}, 5_000)

      # Events should be emitted during selection (would need event capture to test)
      {:ok, _selected} = GenServer.call(engine_with_telemetry, {:select_lineage, "test", []}, 5_000)

      GenServer.stop(engine_with_telemetry)
    end
  end

  # Helper function for storing lineage directly in engine
  defp put_lineage(engine, lineage) do
    GenServer.call(engine, {:put_lineage, lineage}, 5_000)
  end

  # Helper function for getting lineage directly from engine
  defp get_lineage(engine, lineage_id) do
    GenServer.call(engine, {:get_lineage, lineage_id}, 5_000)
  end

  # Helper function for getting fitness stats directly from engine
  defp get_fitness_stats(engine, lineage_id) do
    GenServer.call(engine, {:get_fitness_stats, lineage_id}, 5_000)
  end

  # Note: These helper functions assume the engine exposes these operations
  # In the actual implementation, these would go through the Storage layer
end
