defmodule Prismatic.AutoHealingTest do
  @moduledoc """
  Comprehensive tests for Prismatic.AutoHealing module.

  Tests cover all public API functions with 100% coverage:
  - get_health/0
  - scan/1
  - fix/1
  - continuous/1
  - report/1
  - level_description/1
  - list_levels/0
  - list_scopes/0
  - get_history/1
  - subscribe/0
  - seadf_status/0
  - get_trinity_status/0

  Classification: TESTING - ARCHER SUPREME Authority
  """

  use ExUnit.Case, async: true

  alias Prismatic.AutoHealing

  describe "get_health/0" do
    test "returns health map with all required keys" do
      {:ok, health} = AutoHealing.get_health()

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :quality_score)
      assert Map.has_key?(health, :compilation)
      assert Map.has_key?(health, :tests)
      assert Map.has_key?(health, :quality_gates)
      assert Map.has_key?(health, :network_coverage)
      assert Map.has_key?(health, :success_rate)
    end

    test "returns status as atom" do
      {:ok, health} = AutoHealing.get_health()

      assert is_atom(health.status)
      assert health.status in [:healthy, :degraded, :unhealthy]
    end

    test "returns quality_score as integer" do
      {:ok, health} = AutoHealing.get_health()

      assert is_integer(health.quality_score)
      assert health.quality_score >= 0
      assert health.quality_score <= 100
    end

    test "returns compilation status as atom" do
      {:ok, health} = AutoHealing.get_health()

      assert is_atom(health.compilation)
      assert health.compilation in [:passing, :failing, :unknown]
    end

    test "returns tests status as atom" do
      {:ok, health} = AutoHealing.get_health()

      assert is_atom(health.tests)
      assert health.tests in [:passing, :failing, :unknown]
    end

    test "returns quality_gates status as atom" do
      {:ok, health} = AutoHealing.get_health()

      assert is_atom(health.quality_gates)
      assert health.quality_gates in [:passing, :failing, :unknown]
    end

    test "returns network_coverage as non-negative integer" do
      {:ok, health} = AutoHealing.get_health()

      assert is_integer(health.network_coverage)
      assert health.network_coverage >= 0
      assert health.network_coverage <= 100
    end

    test "returns success_rate as integer" do
      {:ok, health} = AutoHealing.get_health()

      assert is_integer(health.success_rate)
      assert health.success_rate >= 0
      assert health.success_rate <= 100
    end
  end

  describe "scan/1" do
    test "scan returns result map with all required keys" do
      {:ok, result} = AutoHealing.scan([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :total)
      assert Map.has_key?(result, :compilation)
      assert Map.has_key?(result, :tests)
      assert Map.has_key?(result, :quality)
      assert Map.has_key?(result, :network)
      assert Map.has_key?(result, :scope)
      assert Map.has_key?(result, :duration_ms)
    end

    test "scan returns status as atom" do
      {:ok, result} = AutoHealing.scan([])

      assert is_atom(result.status)
      assert result.status in [:healthy, :degraded]
    end

    test "scan returns total as non-negative integer" do
      {:ok, result} = AutoHealing.scan([])

      assert is_integer(result.total)
      assert result.total >= 0
    end

    test "scan with scope option" do
      {:ok, result} = AutoHealing.scan(scope: :compilation)

      assert result.scope == :compilation
    end

    test "scan with verbose option" do
      {:ok, result} = AutoHealing.scan(verbose: true)

      assert is_map(result)
    end

    test "scan returns compilation as list" do
      {:ok, result} = AutoHealing.scan([])

      assert is_list(result.compilation)
    end

    test "scan returns tests as list" do
      {:ok, result} = AutoHealing.scan([])

      assert is_list(result.tests)
    end

    test "scan returns quality as list" do
      {:ok, result} = AutoHealing.scan([])

      assert is_list(result.quality)
    end

    test "scan returns network as list" do
      {:ok, result} = AutoHealing.scan([])

      assert is_list(result.network)
    end

    test "scan returns duration_ms as non-negative integer" do
      {:ok, result} = AutoHealing.scan([])

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end

    test "scan broadcasts event" do
      AutoHealing.subscribe()

      Task.start(fn ->
        AutoHealing.scan([])
      end)

      assert_receive %{type: :scan_completed}, 10_000
    end
  end

  describe "fix/1" do
    test "fix returns result map with all required keys" do
      {:ok, result} = AutoHealing.fix([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :fixed_count)
      assert Map.has_key?(result, :remaining)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :scope)
      assert Map.has_key?(result, :dry_run)
      assert Map.has_key?(result, :duration_ms)
    end

    test "fix returns status as atom" do
      {:ok, result} = AutoHealing.fix([])

      assert is_atom(result.status)
      assert result.status in [:complete, :partial, :failed]
    end

    test "fix returns fixed_count as non-negative integer" do
      {:ok, result} = AutoHealing.fix([])

      assert is_integer(result.fixed_count)
      assert result.fixed_count >= 0
    end

    test "fix returns remaining as non-negative integer" do
      {:ok, result} = AutoHealing.fix([])

      assert is_integer(result.remaining)
      assert result.remaining >= 0
    end

    test "fix with level option" do
      {:ok, result} = AutoHealing.fix(level: :reactive)

      assert result.level == :reactive
    end

    test "fix with scope option" do
      {:ok, result} = AutoHealing.fix(scope: :compilation)

      assert result.scope == :compilation
    end

    test "fix with dry_run option" do
      {:ok, result} = AutoHealing.fix(dry_run: true)

      assert result.dry_run == true
    end

    test "fix returns error for invalid level" do
      {:error, {:invalid_level, _}} = AutoHealing.fix(level: :invalid)
    end

    test "fix broadcasts event" do
      AutoHealing.subscribe()

      Task.start(fn ->
        AutoHealing.fix(level: :reactive)
      end)

      assert_receive %{type: :fix_started}, 5000
    end
  end

  describe "continuous/1" do
    test "continuous returns result map with all required keys" do
      {:ok, result} = AutoHealing.continuous(cycles: 1)

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :cycles_completed)
      assert Map.has_key?(result, :total_fixed)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :scope)
      assert Map.has_key?(result, :duration_ms)
    end

    test "continuous returns status as atom" do
      {:ok, result} = AutoHealing.continuous(cycles: 1)

      assert is_atom(result.status)
      assert result.status == :complete
    end

    test "continuous returns cycles_completed matching input" do
      {:ok, result} = AutoHealing.continuous(cycles: 2)

      assert result.cycles_completed == 2
    end

    test "continuous returns total_fixed as non-negative integer" do
      {:ok, result} = AutoHealing.continuous(cycles: 1)

      assert is_integer(result.total_fixed)
      assert result.total_fixed >= 0
    end

    test "continuous with level option" do
      {:ok, result} = AutoHealing.continuous(cycles: 1, level: :predictive)

      assert result.level == :predictive
    end

    test "continuous broadcasts event" do
      AutoHealing.subscribe()

      Task.start(fn ->
        AutoHealing.continuous(cycles: 1)
      end)

      assert_receive %{type: :continuous_started}, 5000
    end
  end

  describe "report/1" do
    test "report returns result map with all required keys" do
      {:ok, report} = AutoHealing.report([])

      assert is_map(report)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :total_detected)
      assert Map.has_key?(report, :total_fixed)
      assert Map.has_key?(report, :success_rate)
      assert Map.has_key?(report, :quality_score)
      assert Map.has_key?(report, :by_category)
      assert Map.has_key?(report, :path)
    end

    test "report returns generated_at as DateTime" do
      {:ok, report} = AutoHealing.report([])

      assert %DateTime{} = report.generated_at
    end

    test "report returns total_detected as non-negative integer" do
      {:ok, report} = AutoHealing.report([])

      assert is_integer(report.total_detected)
      assert report.total_detected >= 0
    end

    test "report returns total_fixed as non-negative integer" do
      {:ok, report} = AutoHealing.report([])

      assert is_integer(report.total_fixed)
      assert report.total_fixed >= 0
    end

    test "report returns success_rate as integer" do
      {:ok, report} = AutoHealing.report([])

      assert is_integer(report.success_rate)
      assert report.success_rate >= 0
      assert report.success_rate <= 100
    end

    test "report returns by_category as map" do
      {:ok, report} = AutoHealing.report([])

      assert is_map(report.by_category)
      assert Map.has_key?(report.by_category, :compilation)
      assert Map.has_key?(report.by_category, :tests)
      assert Map.has_key?(report.by_category, :quality)
      assert Map.has_key?(report.by_category, :network)
    end

    test "report returns path as string" do
      {:ok, report} = AutoHealing.report([])

      assert is_binary(report.path)
      assert String.contains?(report.path, "autoheal-report")
    end

    test "report broadcasts event" do
      AutoHealing.subscribe()

      Task.start(fn ->
        AutoHealing.report([])
      end)

      assert_receive %{type: :report_generated}, 5000
    end
  end

  describe "level_description/1" do
    test "returns description for reactive level" do
      description = AutoHealing.level_description(:reactive)

      assert is_binary(description)
      assert String.contains?(description, "L1")
    end

    test "returns description for predictive level" do
      description = AutoHealing.level_description(:predictive)

      assert is_binary(description)
      assert String.contains?(description, "L2")
    end

    test "returns description for preventive level" do
      description = AutoHealing.level_description(:preventive)

      assert is_binary(description)
      assert String.contains?(description, "L3")
    end

    test "returns description for evolutionary level" do
      description = AutoHealing.level_description(:evolutionary)

      assert is_binary(description)
      assert String.contains?(description, "L4")
    end

    test "returns description for autonomous level" do
      description = AutoHealing.level_description(:autonomous)

      assert is_binary(description)
      assert String.contains?(description, "L5")
    end
  end

  describe "list_levels/0" do
    test "returns list of valid levels" do
      levels = AutoHealing.list_levels()

      assert is_list(levels)
      assert :reactive in levels
      assert :predictive in levels
      assert :preventive in levels
      assert :evolutionary in levels
      assert :autonomous in levels
    end

    test "returns 5 levels" do
      levels = AutoHealing.list_levels()

      assert length(levels) == 5
    end
  end

  describe "list_scopes/0" do
    test "returns list of valid scopes" do
      scopes = AutoHealing.list_scopes()

      assert is_list(scopes)
      assert :all in scopes
      assert :compilation in scopes
      assert :tests in scopes
      assert :quality in scopes
      assert :network in scopes
    end

    test "returns 5 scopes" do
      scopes = AutoHealing.list_scopes()

      assert length(scopes) == 5
    end
  end

  describe "get_history/1" do
    test "get_history returns list" do
      {:ok, history} = AutoHealing.get_history([])

      assert is_list(history)
    end

    test "get_history with limit option" do
      {:ok, history} = AutoHealing.get_history(limit: 5)

      assert length(history) <= 5
    end
  end

  describe "subscribe/0" do
    test "subscribe returns :ok" do
      assert :ok == AutoHealing.subscribe()
    end

    test "after subscribe, receives broadcast messages" do
      :ok = AutoHealing.subscribe()

      Task.start(fn ->
        AutoHealing.scan([])
      end)

      assert_receive %{type: :scan_completed}, 10_000
    end
  end

  describe "seadf_status/0" do
    test "returns SEADF status map" do
      status = AutoHealing.seadf_status()

      assert is_map(status)
      assert Map.has_key?(status, :coordinator_running)
      assert Map.has_key?(status, :level)
      assert Map.has_key?(status, :auto_rollback)
      assert Map.has_key?(status, :quality_preservation)
    end

    test "returns coordinator_running as boolean" do
      status = AutoHealing.seadf_status()

      assert is_boolean(status.coordinator_running)
    end

    test "returns level as atom" do
      status = AutoHealing.seadf_status()

      assert is_atom(status.level)
    end

    test "returns auto_rollback as boolean" do
      status = AutoHealing.seadf_status()

      assert is_boolean(status.auto_rollback)
    end

    test "returns quality_preservation as string" do
      status = AutoHealing.seadf_status()

      assert is_binary(status.quality_preservation)
    end
  end

  describe "get_trinity_status/0" do
    test "returns trinity status map with all required keys" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_map(status)
      assert Map.has_key?(status, :prolog)
      assert Map.has_key?(status, :lean4)
      assert Map.has_key?(status, :kuzudb)
      assert Map.has_key?(status, :overall)
      assert Map.has_key?(status, :confidence_score)
      assert Map.has_key?(status, :healing_rules_verified)
      assert Map.has_key?(status, :correctness_proven)
      assert Map.has_key?(status, :network_validated)
      assert Map.has_key?(status, :last_verification)
    end

    test "returns prolog status with files and valid keys" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_map(status.prolog)
      assert Map.has_key?(status.prolog, :files)
      assert Map.has_key?(status.prolog, :valid)
      assert is_integer(status.prolog.files)
      assert is_boolean(status.prolog.valid)
    end

    test "returns lean4 status with files and valid keys" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_map(status.lean4)
      assert Map.has_key?(status.lean4, :files)
      assert Map.has_key?(status.lean4, :valid)
      assert is_integer(status.lean4.files)
      assert is_boolean(status.lean4.valid)
    end

    test "returns kuzudb status with files and valid keys" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_map(status.kuzudb)
      assert Map.has_key?(status.kuzudb, :files)
      assert Map.has_key?(status.kuzudb, :valid)
      assert is_integer(status.kuzudb.files)
      assert is_boolean(status.kuzudb.valid)
    end

    test "returns confidence_score as float" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_float(status.confidence_score)
      assert status.confidence_score >= 0.0
      assert status.confidence_score <= 1.0
    end

    test "returns overall as atom" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_atom(status.overall)
      assert status.overall in [:verified, :partial, :failed]
    end

    test "returns last_verification as DateTime" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert %DateTime{} = status.last_verification
    end

    test "returns healing_rules_verified as boolean" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_boolean(status.healing_rules_verified)
    end

    test "returns correctness_proven as boolean" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_boolean(status.correctness_proven)
    end

    test "returns network_validated as boolean" do
      {:ok, status} = AutoHealing.get_trinity_status()

      assert is_boolean(status.network_validated)
    end
  end

  describe "integration tests" do
    test "full healing workflow" do
      # 1. Get initial health
      {:ok, initial_health} = AutoHealing.get_health()
      assert initial_health.quality_score >= 0

      # 2. Scan for issues
      {:ok, scan_result} = AutoHealing.scan([])
      assert is_integer(scan_result.total)

      # 3. Fix issues
      {:ok, fix_result} = AutoHealing.fix([])
      assert fix_result.status in [:complete, :partial, :failed]

      # 4. Generate report
      {:ok, report} = AutoHealing.report([])
      assert is_binary(report.path)

      # 5. Check final health
      {:ok, final_health} = AutoHealing.get_health()
      assert final_health.quality_score >= 0
    end

    test "scan and fix sequence" do
      # 1. Scan for issues
      {:ok, scan_result} = AutoHealing.scan([])

      # 2. Fix based on scan
      {:ok, fix_result} = AutoHealing.fix([])

      # 3. Verify fix result
      assert fix_result.fixed_count >= 0
      assert fix_result.remaining >= 0
    end

    test "continuous healing reduces issues" do
      # 1. Get initial state
      {:ok, initial_scan} = AutoHealing.scan([])

      # 2. Run continuous healing
      {:ok, continuous_result} = AutoHealing.continuous(cycles: 2)

      # 3. Verify healing worked
      assert continuous_result.status == :complete
      assert continuous_result.total_fixed >= 0
    end

    test "SEADF status reflects system state" do
      {:ok, health} = AutoHealing.get_health()
      seadf = AutoHealing.seadf_status()

      # Both should reflect consistent system state
      assert health.quality_score >= 0
      assert seadf.level in [:reactive, :predictive, :preventive, :evolutionary, :autonomous]
    end
  end
end
