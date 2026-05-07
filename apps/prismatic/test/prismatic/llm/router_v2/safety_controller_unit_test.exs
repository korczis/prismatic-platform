defmodule Prismatic.LLM.RouterV2.SafetyControllerUnitTest do
  @moduledoc """
  Unit tests for SafetyController - pure function tests without GenServer.

  CHARLIE SQUAD - Critical safety path testing for LLM genetic routing.

  These tests cover the pure functions that don't require the GenServer context:
  - Genome parameter validation
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.RouterV2.Genome
  alias Prismatic.LLM.RouterV2.SafetyController

  describe "validate_genome/1" do
    test "returns :ok for valid genome within bounds" do
      genome = Genome.default()

      assert SafetyController.validate_genome(genome) == :ok
    end

    test "returns error for genome with threshold out of bounds (high)" do
      genome = Genome.default()

      # Manually create an invalid genome with out-of-bounds threshold
      invalid_genes =
        Map.update!(genome.genes, :threshold, fn gene ->
          %{gene | value: 0.50}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :threshold in violations
    end

    test "returns error for genome with threshold out of bounds (low)" do
      genome = Genome.default()

      # threshold below minimum (0.03)
      invalid_genes =
        Map.update!(genome.genes, :threshold, fn gene ->
          %{gene | value: 0.01}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :threshold in violations
    end

    test "returns error for genome with cooldown_min out of bounds" do
      genome = Genome.default()

      # cooldown_min below minimum (100)
      invalid_genes =
        Map.update!(genome.genes, :cooldown_min, fn gene ->
          %{gene | value: 50}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :cooldown_min in violations
    end

    test "returns error for genome with multiple violations" do
      genome = Genome.default()

      # Multiple out-of-bounds values
      invalid_genes =
        genome.genes
        |> Map.update!(:threshold, fn gene -> %{gene | value: 0.50} end)
        |> Map.update!(:cooldown_min, fn gene -> %{gene | value: 50} end)
        |> Map.update!(:max_backoff, fn gene -> %{gene | value: 100_000} end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert length(violations) >= 2
    end

    test "accepts genome at exact boundary values" do
      genome = Genome.default()

      # Set all values to their exact minimum bounds
      boundary_genes =
        genome.genes
        |> Map.update!(:threshold, fn gene -> %{gene | value: 0.03} end)
        |> Map.update!(:cooldown_min, fn gene -> %{gene | value: 100} end)
        |> Map.update!(:cooldown_max, fn gene -> %{gene | value: 500} end)

      boundary_genome = %{genome | genes: boundary_genes}

      assert SafetyController.validate_genome(boundary_genome) == :ok
    end

    test "accepts genome at exact maximum boundary values" do
      genome = Genome.default()

      # Set values to their exact maximum bounds
      boundary_genes =
        genome.genes
        |> Map.update!(:threshold, fn gene -> %{gene | value: 0.25} end)
        |> Map.update!(:cooldown_min, fn gene -> %{gene | value: 1000} end)
        |> Map.update!(:cooldown_max, fn gene -> %{gene | value: 2000} end)

      boundary_genome = %{genome | genes: boundary_genes}

      assert SafetyController.validate_genome(boundary_genome) == :ok
    end
  end

  describe "genome boundary validation for all domains" do
    test "validates hysteresis domain parameters" do
      genome = Genome.default()

      # sticky_lease_cycles out of bounds (max is 5)
      invalid_genes =
        Map.update!(genome.genes, :sticky_lease_cycles, fn gene ->
          %{gene | value: 10}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :sticky_lease_cycles in violations
    end

    test "validates backoff domain parameters" do
      genome = Genome.default()

      # backoff_multiplier out of bounds (max is 4.0)
      invalid_genes =
        Map.update!(genome.genes, :backoff_multiplier, fn gene ->
          %{gene | value: 5.0}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :backoff_multiplier in violations
    end

    test "validates circuit breaker domain parameters" do
      genome = Genome.default()

      # circuit_breaker_threshold out of bounds (max is 15)
      invalid_genes =
        Map.update!(genome.genes, :circuit_breaker_threshold, fn gene ->
          %{gene | value: 20}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :circuit_breaker_threshold in violations
    end

    test "validates evolution domain parameters" do
      genome = Genome.default()

      # mutation_rate out of bounds (max is 0.40)
      invalid_genes =
        Map.update!(genome.genes, :mutation_rate, fn gene ->
          %{gene | value: 0.60}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :mutation_rate in violations
    end
  end
end
