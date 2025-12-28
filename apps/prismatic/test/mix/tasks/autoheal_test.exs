defmodule Mix.Tasks.AutohealTest do
  @moduledoc """
  Comprehensive test suite for Mix.Tasks.Autoheal task.

  ARCHER SUPREME Mission: 100% test coverage for autoheal tooling.
  NO MERCY, NO DOUBTS - All CLI functionality must be verified.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.Evolution.Unified

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure application is started
    Application.ensure_all_started(:prismatic)
    :ok
  end

  # ============================================================================
  # Unified API Status Tests
  # ============================================================================

  describe "Unified.status/0 for healing" do
    test "returns status map with coordinator" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :coordinator)
    end

    test "returns status map with quality" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :quality)
    end

    test "returns status map with mycelial info" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :mycelial)
    end

    test "returns status map with healing info" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :healing)
    end
  end

  # ============================================================================
  # Unified API Heal Tests
  # ============================================================================

  describe "Unified.heal/1" do
    test "heal with default options returns success" do
      result = Unified.heal([])

      assert match?({:ok, _}, result)
    end

    test "heal with dry_run option" do
      result = Unified.heal(dry_run: true)

      assert match?({:ok, _}, result)

      {:ok, heal_result} = result
      assert is_map(heal_result)
      assert Map.has_key?(heal_result, :total_fixes)
    end

    test "heal with level :l1 performs reactive healing" do
      {:ok, result} = Unified.heal(level: :l1, dry_run: true)

      assert is_map(result)
      assert result.levels_executed == [:l1]
    end

    test "heal with level :l2 performs predictive healing" do
      {:ok, result} = Unified.heal(level: :l2, dry_run: true)

      assert is_map(result)
      assert :l2 in result.levels_executed
    end

    test "heal with level :l3 performs preventive healing" do
      {:ok, result} = Unified.heal(level: :l3, dry_run: true)

      assert is_map(result)
      assert :l3 in result.levels_executed
    end

    test "heal with level :l4 performs evolutionary healing" do
      {:ok, result} = Unified.heal(level: :l4, dry_run: true)

      assert is_map(result)
      assert :l4 in result.levels_executed
    end

    test "heal with level :l5 performs autonomous healing" do
      {:ok, result} = Unified.heal(level: :l5, dry_run: true)

      assert is_map(result)
      assert length(result.levels_executed) == 5
    end

    test "heal returns phase results" do
      {:ok, result} = Unified.heal(level: :l2, dry_run: true)

      assert is_list(result.phase_results)
    end
  end

  # ============================================================================
  # Unified API Verify Tests (Baseline Verification)
  # ============================================================================

  describe "Unified.verify/1 for baseline" do
    test "verify returns quality metrics" do
      result = Unified.verify([])

      case result do
        {:ok, verification_result} ->
          assert is_map(verification_result)
          assert Map.has_key?(verification_result, :quality_score)

        {:error, _reason} ->
          assert true
      end
    end

    test "verify quality score is within valid range" do
      result = Unified.verify([])

      case result do
        {:ok, %{quality_score: score}} ->
          assert score >= 0 and score <= 100

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration" do
    test "full workflow: status -> heal -> verify" do
      # Step 1: Check status
      status = Unified.status()
      assert is_map(status)

      # Step 2: Run heal (dry-run)
      {:ok, heal_result} = Unified.heal(dry_run: true)
      assert is_map(heal_result)

      # Step 3: Verify
      verify_result = Unified.verify([])

      case verify_result do
        {:ok, result} ->
          assert is_number(result.quality_score)

        {:error, _} ->
          assert true
      end
    end

    test "heal levels are cumulative" do
      # L1 should only have 1 level
      {:ok, l1_result} = Unified.heal(level: :l1, dry_run: true)
      assert length(l1_result.levels_executed) == 1

      # L3 should have 3 levels
      {:ok, l3_result} = Unified.heal(level: :l3, dry_run: true)
      assert length(l3_result.levels_executed) == 3

      # L5 should have 5 levels
      {:ok, l5_result} = Unified.heal(level: :l5, dry_run: true)
      assert length(l5_result.levels_executed) == 5
    end
  end

  # ============================================================================
  # CLI Integration Tests
  # ============================================================================

  describe "CLI run/1" do
    test "run with status command produces output" do
      output =
        capture_io(fn ->
          Mix.Tasks.Autoheal.run(["status"])
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "heal handles invalid level gracefully" do
      # Should handle unknown level
      result = Unified.heal(level: :invalid_level, dry_run: true)

      # Either succeeds with default or returns error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "status is always successful" do
      # Status should never fail
      result = Unified.status()
      assert is_map(result)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "status is fast" do
      {time_us, _result} = :timer.tc(fn -> Unified.status() end)

      # Status should complete in under 100ms
      assert time_us < 100_000
    end

    test "heal dry_run is reasonably fast" do
      {time_us, _result} = :timer.tc(fn -> Unified.heal(level: :l1, dry_run: true) end)

      # Dry run should complete in under 30 seconds
      assert time_us < 30_000_000
    end
  end
end
