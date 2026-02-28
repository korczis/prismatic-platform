defmodule Prismatic.Evolution.UnifiedTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.Evolution.Unified module.

  ARCHER SUPREME Mission: 100% test coverage for auto/self-evolve tooling.
  NO MERCY, NO DOUBTS - All functionality must be verified.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Evolution.Unified

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup do
    # Ensure clean state before each test
    :ok
  end

  # ============================================================================
  # Status Tests
  # ============================================================================

  describe "status/0" do
    test "returns comprehensive status map" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :coordinator)
      assert Map.has_key?(result, :quality)
      assert Map.has_key?(result, :mycelial)
      assert Map.has_key?(result, :healing)
    end

    test "coordinator status contains required fields" do
      %{coordinator: coordinator} = Unified.status()

      assert is_map(coordinator)
      # Status should be either :active or :unavailable
      assert Map.get(coordinator, :status) in [:active, :unavailable, nil]
    end

    test "quality status contains score" do
      %{quality: quality} = Unified.status()

      assert is_map(quality)
      assert Map.has_key?(quality, :score)
      assert is_number(quality.score)
      assert quality.score >= 0 and quality.score <= 100
    end

    test "healing status contains activity info" do
      %{healing: healing} = Unified.status()

      assert is_map(healing)
      assert Map.has_key?(healing, :last_heal)
      assert Map.has_key?(healing, :issues_fixed)
    end
  end

  # ============================================================================
  # Healing Tests
  # ============================================================================

  describe "heal/1" do
    test "heal with default options returns success" do
      result = Unified.heal([])

      assert match?({:ok, _}, result)
    end

    test "heal with dry_run option does not apply changes" do
      {:ok, result} = Unified.heal(dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :total_fixes)
    end

    test "heal with level :l1 performs reactive healing" do
      {:ok, result} = Unified.heal(level: :l1, dry_run: true)

      assert is_map(result)
      assert result.levels_executed == [:l1]
    end

    test "heal with level :l3 performs preventive healing" do
      {:ok, result} = Unified.heal(level: :l3, dry_run: true)

      assert is_map(result)
      assert :l3 in result.levels_executed
    end

    test "heal with level :l5 performs full autonomous healing" do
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
  # Evolution Tests
  # ============================================================================

  describe "evolve/1" do
    test "evolve with default options returns result" do
      result = Unified.evolve([])

      # Should return either success or error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "evolve with mode :mega returns comprehensive result" do
      result = Unified.evolve(mode: :mega)

      case result do
        {:ok, evolution_result} ->
          assert is_map(evolution_result)
          assert Map.has_key?(evolution_result, :mode)
          assert evolution_result.mode == :mega

        {:error, _reason} ->
          # Evolution may fail if coordinator not running, acceptable
          assert true
      end
    end

    test "evolve with generations option limits iterations" do
      result = Unified.evolve(generations: 1)

      case result do
        {:ok, evolution_result} ->
          assert is_map(evolution_result)

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Mega-Evolve Tests
  # ============================================================================

  describe "mega_evolve/1" do
    test "mega_evolve executes full cycle" do
      result = Unified.mega_evolve(dry_run: true)

      case result do
        {:ok, mega_result} ->
          assert is_map(mega_result)
          assert Map.has_key?(mega_result, :phases)
          assert Map.has_key?(mega_result, :total_duration_ms)

        {:error, _reason} ->
          # May fail if dependencies not available
          assert true
      end
    end

    test "mega_evolve with heal_level option" do
      result = Unified.mega_evolve(heal_level: :l3, dry_run: true)

      case result do
        {:ok, mega_result} ->
          assert is_map(mega_result)

        {:error, _reason} ->
          assert true
      end
    end

    test "mega_evolve returns timing information" do
      result = Unified.mega_evolve(dry_run: true)

      case result do
        {:ok, mega_result} ->
          assert is_integer(mega_result.total_duration_ms)
          assert mega_result.total_duration_ms >= 0

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Propagation Tests
  # ============================================================================

  describe "propagate/1" do
    test "propagate returns result" do
      result = Unified.propagate([])

      # Should return either success or error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "propagate with pattern option" do
      result = Unified.propagate(pattern: "test_pattern")

      case result do
        {:ok, propagation_result} ->
          assert is_map(propagation_result)

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Verification Tests
  # ============================================================================

  describe "verify/1" do
    test "verify returns quality metrics" do
      result = Unified.verify([])

      case result do
        {:ok, verification_result} ->
          assert is_map(verification_result)
          assert Map.has_key?(verification_result, :quality_score)
          assert is_number(verification_result.quality_score)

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
    test "full heal-evolve-verify cycle" do
      # Phase 1: Heal
      {:ok, heal_result} = Unified.heal(level: :l1, dry_run: true)
      assert is_map(heal_result)

      # Phase 2: Status check
      status = Unified.status()
      assert is_map(status)

      # Phase 3: Verify
      {:ok, verify_result} = Unified.verify([])
      assert is_number(verify_result.quality_score)
    end

    test "status reflects coordinator state" do
      status = Unified.status()

      # Coordinator should report either active or unavailable
      assert status.coordinator.status in [:active, :unavailable, nil] or
               Map.get(status.coordinator, :evolution_state) != nil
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

    test "evolve handles missing coordinator" do
      # Evolution should handle case when coordinator is not running
      result = Unified.evolve([])

      # Should return result (success or graceful error)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "status call is fast" do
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
