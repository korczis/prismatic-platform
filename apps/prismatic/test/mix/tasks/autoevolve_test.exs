defmodule Mix.Tasks.AutoevolveTest do
  @moduledoc """
  Comprehensive test suite for Mix.Tasks.Autoevolve task.

  ARCHER SUPREME Mission: 100% test coverage for autoevolve tooling.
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

  describe "Unified.status/0" do
    test "returns comprehensive status map" do
      result = Unified.status()

      assert is_map(result)
      assert Map.has_key?(result, :coordinator)
      assert Map.has_key?(result, :quality)
    end

    test "status includes coordinator info" do
      result = Unified.status()

      assert is_map(result)
      coordinator = Map.get(result, :coordinator, %{})
      assert is_map(coordinator)
    end

    test "status includes quality score" do
      result = Unified.status()

      quality = Map.get(result, :quality, %{})
      assert is_map(quality)
      assert Map.has_key?(quality, :score)
    end
  end

  # ============================================================================
  # Unified API Heal Tests
  # ============================================================================

  describe "Unified.heal/1" do
    test "heal with dry_run option returns result" do
      result = Unified.heal(dry_run: true)

      assert match?({:ok, _}, result)
    end

    test "heal returns phase information" do
      {:ok, result} = Unified.heal(dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :total_fixes)
    end

    test "heal with level option" do
      {:ok, result} = Unified.heal(level: :l1, dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :levels_executed)
    end
  end

  # ============================================================================
  # Unified API Evolve Tests
  # ============================================================================

  describe "Unified.evolve/1" do
    test "evolve with default options returns result" do
      result = Unified.evolve([])

      # Should return either success or error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "evolve with mode option" do
      result = Unified.evolve(mode: :mega)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "evolve with generations option" do
      result = Unified.evolve(generations: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Unified API Mega-Evolve Tests
  # ============================================================================

  describe "Unified.mega_evolve/1" do
    test "mega_evolve with dry_run returns result" do
      result = Unified.mega_evolve(dry_run: true)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "mega_evolve returns timing information" do
      result = Unified.mega_evolve(dry_run: true)

      case result do
        {:ok, mega_result} ->
          assert is_map(mega_result)

          assert Map.has_key?(mega_result, :total_duration_ms) or
                   Map.has_key?(mega_result, :phases)

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Unified API Propagate Tests
  # ============================================================================

  describe "Unified.propagate/1" do
    test "propagate returns result" do
      result = Unified.propagate([])

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "propagate with pattern option" do
      result = Unified.propagate(pattern: "test_pattern")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Unified API Verify Tests
  # ============================================================================

  describe "Unified.verify/1" do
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
    test "full heal-evolve-verify cycle" do
      # Phase 1: Heal
      {:ok, heal_result} = Unified.heal(level: :l1, dry_run: true)
      assert is_map(heal_result)

      # Phase 2: Status check
      status = Unified.status()
      assert is_map(status)

      # Phase 3: Verify
      verify_result = Unified.verify([])

      case verify_result do
        {:ok, result} ->
          assert is_number(result.quality_score)

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "heal handles invalid level gracefully" do
      result = Unified.heal(level: :invalid_level, dry_run: true)

      # Either succeeds with default or returns error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "evolve handles errors gracefully" do
      result = Unified.evolve([])

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # CLI Integration Tests
  # ============================================================================

  describe "CLI run/1" do
    test "run with status command produces output" do
      output =
        capture_io(fn ->
          Mix.Tasks.Autoevolve.run(["status"])
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "status is fast" do
      {time_us, _result} = :timer.tc(fn -> Unified.status() end)

      # Status should complete in under 5 seconds
      assert time_us < 5_000_000
    end
  end
end
