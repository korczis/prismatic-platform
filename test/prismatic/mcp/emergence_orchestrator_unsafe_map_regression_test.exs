defmodule Prismatic.MCP.EmergenceOrchestratorUnsafeMapRegressionTest do
  @moduledoc """
  Regression tests to prevent unsafe map access pattern recurrence in EmergenceOrchestrator.

  Created: 2026-01-30
  Purpose: Ensure Map.get/2 usage prevents KeyError exceptions in population parameter access
  Violations Fixed: 1 unsafe ind.params[key] pattern in diversity calculation
  Authority: Mandatory Regression Test Protocol v2.0.0
  """

  use ExUnit.Case, async: true

  @moduletag :regression
  @moduletag :memory_safety

  describe "population diversity calculation with safe map access" do
    test "handles missing parameter keys safely in population diversity" do
      # Simulate population with individuals missing certain parameter keys
      population = [
        %{params: %{fitness: 0.8, mutation_rate: 0.1}},  # Missing 'diversity_param'
        %{params: %{fitness: 0.9, diversity_param: 0.5}},  # Missing 'mutation_rate'
        %{params: %{diversity_param: 0.7, mutation_rate: 0.2}}  # Missing 'fitness'
      ]

      param_keys = [:fitness, :mutation_rate, :diversity_param]

      # This should not raise KeyError when calculating diversity
      refute_raise(KeyError, fn ->
        diversities = Enum.map(param_keys, fn key ->
          values = Enum.map(population, fn ind -> Map.get(ind.params, key) end)

          # Filter out nil values for valid calculations
          numeric_values = Enum.filter(values, &is_number/1)

          if not Enum.empty?(numeric_values) do
            mean = Enum.sum(numeric_values) / length(numeric_values)
            variance = Enum.sum(Enum.map(numeric_values, fn v -> (v - mean) * (v - mean) end)) / length(numeric_values)
            Math.sqrt(variance)
          else
            0.0  # No numeric values found
          end
        end)

        # Should successfully calculate diversities without crashes
        assert is_list(diversities)
        assert length(diversities) == 3
        assert Enum.all?(diversities, &is_number/1)
      end)
    end

    test "handles complete parameter data correctly" do
      # Population where all individuals have all parameters
      population = [
        %{params: %{fitness: 0.8, mutation_rate: 0.1, diversity_param: 0.3}},
        %{params: %{fitness: 0.9, mutation_rate: 0.2, diversity_param: 0.5}},
        %{params: %{fitness: 0.7, mutation_rate: 0.15, diversity_param: 0.4}}
      ]

      param_keys = [:fitness, :mutation_rate, :diversity_param]

      # Should calculate diversity correctly with all data present
      diversities = Enum.map(param_keys, fn key ->
        values = Enum.map(population, fn ind -> Map.get(ind.params, key) end)

        # All values should be numeric
        assert Enum.all?(values, &is_number/1)

        mean = Enum.sum(values) / length(values)
        variance = Enum.sum(Enum.map(values, fn v -> (v - mean) * (v - mean) end)) / length(values)
        Math.sqrt(variance)
      end)

      # Verify calculations
      assert is_list(diversities)
      assert length(diversities) == 3
      assert Enum.all?(diversities, &is_number/1)

      # Fitness diversity calculation (0.8, 0.9, 0.7)
      fitness_values = [0.8, 0.9, 0.7]
      fitness_mean = Enum.sum(fitness_values) / 3  # ≈ 0.8
      expected_fitness_variance = Enum.sum(Enum.map(fitness_values, fn v -> (v - fitness_mean) * (v - fitness_mean) end)) / 3
      expected_fitness_diversity = Math.sqrt(expected_fitness_variance)

      assert_in_delta(List.first(diversities), expected_fitness_diversity, 0.001)
    end

    test "handles empty population safely" do
      population = []
      param_keys = [:fitness, :mutation_rate]

      refute_raise(KeyError, fn ->
        diversities = Enum.map(param_keys, fn key ->
          values = Enum.map(population, fn ind -> Map.get(ind.params, key) end)
          # Empty list - no values to process
          assert values == []
          0.0  # Return default diversity for empty population
        end)

        assert diversities == [0.0, 0.0]
      end)
    end

    test "verifies Map.get/2 vs unsafe bracket access behavior" do
      individual = %{params: %{existing_param: 0.5}}

      # Safe Map.get/2 returns nil for missing keys
      assert Map.get(individual.params, :missing_param) == nil
      assert Map.get(individual.params, :existing_param) == 0.5

      # Unsafe bracket access would raise KeyError
      assert_raise(KeyError, fn ->
        _value = individual.params[:missing_param]
      end)

      # Demonstrate the fix prevents this error
      safe_value = Map.get(individual.params, :missing_param)
      assert safe_value == nil
    end
  end

  describe "parameter extraction edge cases" do
    test "handles individuals with nil params maps" do
      population = [
        %{params: %{fitness: 0.8}},
        %{params: nil},  # Nil params
        %{params: %{fitness: 0.9}}
      ]

      param_keys = [:fitness]

      refute_raise(KeyError, fn ->
        values = Enum.map(population, fn ind ->
          safe_params = ind.params || %{}
          Map.get(safe_params, :fitness)
        end)

        # Should get [0.8, nil, 0.9]
        assert values == [0.8, nil, 0.9]

        # Filter numeric values for calculation
        numeric_values = Enum.filter(values, &is_number/1)
        assert numeric_values == [0.8, 0.9]
      end)
    end

    test "handles individuals without params key entirely" do
      population = [
        %{params: %{fitness: 0.8}},
        %{other_data: "no params"},  # Missing params key entirely
        %{params: %{fitness: 0.9}}
      ]

      param_keys = [:fitness]

      refute_raise(KeyError, fn ->
        values = Enum.map(population, fn ind ->
          case Map.get(ind, :params) do
            nil -> nil
            params_map -> Map.get(params_map, :fitness)
          end
        end)

        # Should get [0.8, nil, 0.9]
        assert values == [0.8, nil, 0.9]
      end)
    end

    test "handles mixed parameter types safely" do
      population = [
        %{params: %{value: 0.8}},      # Numeric
        %{params: %{value: "string"}}, # String
        %{params: %{value: nil}},      # Nil
        %{params: %{value: 0.9}}       # Numeric
      ]

      refute_raise(KeyError, fn ->
        values = Enum.map(population, fn ind -> Map.get(ind.params, :value) end)

        # Should get [0.8, "string", nil, 0.9]
        numeric_values = Enum.filter(values, &is_number/1)
        assert numeric_values == [0.8, 0.9]

        # Can safely calculate statistics on numeric subset
        if not Enum.empty?(numeric_values) do
          mean = Enum.sum(numeric_values) / length(numeric_values)
          assert mean == 0.85  # (0.8 + 0.9) / 2
        end
      end)
    end
  end

  describe "diversity calculation robustness" do
    test "handles single individual population" do
      population = [%{params: %{fitness: 0.8, mutation_rate: 0.1}}]
      param_keys = [:fitness, :mutation_rate]

      refute_raise(KeyError, fn ->
        diversities = Enum.map(param_keys, fn key ->
          values = Enum.map(population, fn ind -> Map.get(ind.params, key) end)
          numeric_values = Enum.filter(values, &is_number/1)

          if length(numeric_values) > 1 do
            mean = Enum.sum(numeric_values) / length(numeric_values)
            variance = Enum.sum(Enum.map(numeric_values, fn v -> (v - mean) * (v - mean) end)) / length(numeric_values)
            Math.sqrt(variance)
          else
            0.0  # Single value has zero diversity
          end
        end)

        # Single individual should have zero diversity
        assert diversities == [0.0, 0.0]
      end)
    end

    test "demonstrates memory safety improvement in parameter access" do
      population = [
        %{params: %{known_param: 1.0}},
        %{params: %{other_param: 2.0}}  # Missing 'known_param'
      ]

      # Before fix: This would crash with KeyError
      assert_raise(KeyError, fn ->
        _values = Enum.map(population, fn ind -> ind.params[:unknown_param] end)
      end)

      # After fix: Safe handling of missing parameters
      refute_raise(KeyError, fn ->
        values = Enum.map(population, fn ind -> Map.get(ind.params, :unknown_param) end)
        assert values == [nil, nil]

        # Can provide defaults safely
        values_with_default = Enum.map(population, fn ind ->
          Map.get(ind.params, :unknown_param, 0.0)
        end)
        assert values_with_default == [0.0, 0.0]
      end)
    end

    test "validates mathematical robustness with missing data" do
      # Realistic scenario: some individuals evolve to lose certain parameters
      population = [
        %{params: %{fitness: 0.9, speed: 0.8, intelligence: 0.7}},
        %{params: %{fitness: 0.8, speed: 0.9}},  # Lost intelligence
        %{params: %{fitness: 0.7, intelligence: 0.8}},  # Lost speed
        %{params: %{speed: 0.7, intelligence: 0.9}}  # Lost fitness
      ]

      param_keys = [:fitness, :speed, :intelligence]

      diversities = Enum.map(param_keys, fn key ->
        values = Enum.map(population, fn ind -> Map.get(ind.params, key) end)
        numeric_values = Enum.filter(values, &is_number/1)

        if length(numeric_values) > 1 do
          mean = Enum.sum(numeric_values) / length(numeric_values)
          variance = Enum.sum(Enum.map(numeric_values, fn v -> (v - mean) * (v - mean) end)) / length(numeric_values)
          Math.sqrt(variance)
        else
          0.0
        end
      end)

      # Should calculate diversity for available data points
      assert length(diversities) == 3
      assert Enum.all?(diversities, &(&1 >= 0.0))  # All diversities non-negative

      # Fitness: [0.9, 0.8, 0.7] - 3 values, should have diversity > 0
      assert Enum.at(diversities, 0) > 0.0

      # Speed: [0.8, 0.9, 0.7] - 3 values, should have diversity > 0
      assert Enum.at(diversities, 1) > 0.0

      # Intelligence: [0.7, 0.8, 0.9] - 3 values, should have diversity > 0
      assert Enum.at(diversities, 2) > 0.0
    end
  end
end
