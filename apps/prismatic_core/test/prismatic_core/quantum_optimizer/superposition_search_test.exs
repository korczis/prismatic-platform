# credo:disable-for-this-file Credo.Check.Readability.SpaceAroundOperators
# Why: Quantum superposition test — operator spacing reflects mathematical notation.
# credo:disable-for-this-file Credo.Check.Warning.UnsafeToAtom
# Why: Test fixtures legitimately create test atoms.
# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Quantum optimizer variable name fixtures via bounded `1..20` problem-size sweeps.
defmodule PrismaticCore.QuantumOptimizer.SuperpositionSearchTest do
  @moduledoc """
  Comprehensive test coverage for SuperpositionSearch algorithm.

  Tests quantum superposition search functionality across all dimensions:
  - Algorithm correctness and mathematical properties
  - Performance characteristics and quantum advantage
  - Edge cases and error handling
  - Convergence behavior and optimization quality
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.QuantumOptimizer.SuperpositionSearch

  doctest PrismaticCore.QuantumOptimizer.SuperpositionSearch

  describe "optimize/2 - Core Algorithm Tests" do
    test "solves quadratic optimization problem with quantum advantage" do
      # Classic quadratic optimization: minimize x² + y² + z²
      problem = %{
        variables: [:x, :y, :z],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= -5 and x <= 5 end, weight: 1.0},
          %{type: :bound, expression: fn %{y: y} -> y >= -5 and y <= 5 end, weight: 1.0},
          %{type: :bound, expression: fn %{z: z} -> z >= -5 and z <= 5 end, weight: 1.0}
        ],
        objective_function: fn %{x: x, y: y, z: z} -> x * x + y * y + z * z end,
        search_space: %{x: -5..5, y: -5..5, z: -5..5},
        metadata: %{problem_type: :quadratic}
      }

      assert {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 200)

      # Verify result structure
      assert is_map(result.solution)
      assert Map.has_key?(result.solution, :x)
      assert Map.has_key?(result.solution, :y)
      assert Map.has_key?(result.solution, :z)
      assert is_number(result.objective_value)
      assert is_integer(result.iterations)
      assert is_integer(result.convergence_time)
      assert is_float(result.confidence)
      assert is_float(result.quantum_advantage)

      # Verify optimization quality - should find global minimum near origin
      assert abs(result.solution.x) < 2.0
      assert abs(result.solution.y) < 2.0
      assert abs(result.solution.z) < 2.0
      # Should be much better than random
      assert result.objective_value < 10.0

      # Verify quantum advantage
      # Must demonstrate quantum advantage
      assert result.quantum_advantage > 1.0
      # Should have reasonable confidence
      assert result.confidence > 0.5
    end

    test "solves constrained optimization with inequality constraints" do
      # Minimize x + y subject to x + y <= 10, x >= 0, y >= 0
      problem = %{
        variables: [:x, :y],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= 0 and x <= 20 end, weight: 1.0},
          %{type: :bound, expression: fn %{y: y} -> y >= 0 and y <= 20 end, weight: 1.0},
          %{type: :inequality, expression: fn %{x: x, y: y} -> x + y <= 10 end, weight: 2.0}
        ],
        objective_function: fn %{x: x, y: y} -> x + y end,
        search_space: %{x: 0..20, y: 0..20},
        metadata: %{problem_type: :constrained_linear}
      }

      assert {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 150)

      # Should minimize x + y to 0 (both variables at 0)
      # Allow small numerical tolerance
      assert result.solution.x >= -0.1
      assert result.solution.y >= -0.1
      # Respect constraint
      assert result.solution.x + result.solution.y <= 10.1
      # Should find good solution
      assert result.objective_value <= 2.0
    end

    test "handles multi-modal optimization with local optima" do
      # Rastrigin function - many local minima, global minimum at origin
      problem = %{
        variables: [:x, :y],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= -5.12 and x <= 5.12 end, weight: 1.0},
          %{type: :bound, expression: fn %{y: y} -> y >= -5.12 and y <= 5.12 end, weight: 1.0}
        ],
        objective_function: fn %{x: x, y: y} ->
          a = 10
          n = 2

          n * a + (x * x - a * :math.cos(2 * :math.pi() * x)) +
            (y * y - a * :math.cos(2 * :math.pi() * y))
        end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{problem_type: :multimodal}
      }

      assert {:ok, result} =
               SuperpositionSearch.optimize(problem,
                 max_iterations: 500,
                 amplitude_amplification: true,
                 interference_strategy: :adaptive
               )

      # Should find global minimum better than classical methods
      # Global minimum is 0 at (0,0)
      # Quantum should avoid local optima
      assert abs(result.solution.x) < 3.0
      assert abs(result.solution.y) < 3.0
      # Should be much better than local optima
      assert result.objective_value < 15.0
      # Strong advantage for multimodal problems
      assert result.quantum_advantage > 2.0
    end

    test "demonstrates quantum parallelism with exponential search space" do
      # Large discrete optimization problem - TSP-like
      cities = [:a, :b, :c, :d, :e, :f]

      distances = %{
        {:a, :b} => 2,
        {:a, :c} => 5,
        {:a, :d} => 1,
        {:a, :e} => 4,
        {:a, :f} => 3,
        {:b, :c} => 3,
        {:b, :d} => 6,
        {:b, :e} => 2,
        {:b, :f} => 4,
        {:c, :d} => 4,
        {:c, :e} => 1,
        {:c, :f} => 5,
        {:d, :e} => 3,
        {:d, :f} => 2,
        {:e, :f} => 6
      }

      problem = %{
        variables: [:route1, :route2, :route3, :route4, :route5],
        constraints: [
          # All route segments must be different cities
          %{
            type: :inequality,
            expression: fn solution ->
              values = Map.values(solution)
              length(Enum.uniq(values)) == length(values)
            end,
            weight: 5.0
          }
        ],
        objective_function: fn solution ->
          # Calculate total route distance (simplified TSP)
          route = [:a] ++ Map.values(solution) ++ [:a]

          route
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.reduce(0, fn [from, to], acc ->
            key = if from < to, do: {from, to}, else: {to, from}
            # Penalty for unknown routes
            acc + Map.get(distances, key, 10)
          end)
        end,
        search_space: %{
          route1: cities,
          route2: cities,
          route3: cities,
          route4: cities,
          route5: cities
        },
        metadata: %{problem_type: :discrete_tsp, search_space_size: :exponential}
      }

      assert {:ok, result} =
               SuperpositionSearch.optimize(problem,
                 max_iterations: 300,
                 superposition_width: :auto,
                 measurement_frequency: 50
               )

      # Quantum advantage should be significant for exponential problems
      # Major advantage expected
      assert result.quantum_advantage > 5.0
      # Should find reasonable tour
      assert result.objective_value < 20
      assert is_list(Map.values(result.solution))
    end
  end

  describe "optimize/2 - Algorithm Options and Configurations" do
    test "respects max_iterations limit" do
      simple_problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x * x end,
        search_space: %{x: -10..10},
        metadata: %{}
      }

      max_iter = 50
      assert {:ok, result} = SuperpositionSearch.optimize(simple_problem, max_iterations: max_iter)

      assert result.iterations <= max_iter
    end

    test "uses different interference strategies effectively" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x * x + y * y end,
        search_space: %{x: -3..3, y: -3..3},
        metadata: %{}
      }

      strategies = [:constructive, :destructive, :adaptive]

      results =
        for strategy <- strategies do
          {:ok, result} =
            SuperpositionSearch.optimize(problem,
              max_iterations: 100,
              interference_strategy: strategy
            )

          {strategy, result}
        end

      # All strategies should produce valid results
      for {_strategy, result} <- results do
        assert is_map(result.solution)
        assert is_number(result.objective_value)
        assert result.quantum_advantage > 0.0
      end

      # Adaptive strategy should perform at least as well as others
      adaptive_result = results |> Enum.find(fn {strategy, _} -> strategy == :adaptive end) |> elem(1)
      other_results = results |> Enum.reject(fn {strategy, _} -> strategy == :adaptive end)

      best_other_objective =
        other_results
        |> Enum.map(fn {_, result} -> result.objective_value end)
        |> Enum.min()

      # Adaptive should be competitive (within 50% of best)
      assert adaptive_result.objective_value <= best_other_objective * 1.5
    end

    test "amplitude amplification improves convergence" do
      challenging_problem = %{
        variables: [:x, :y, :z],
        constraints: [],
        objective_function: fn %{x: x, y: y, z: z} ->
          # Function with narrow global optimum
          exp_term = :math.exp(-((x - 2) * (x - 2) + (y - 1) * (y - 1) + (z + 1) * (z + 1)))
          # Minimize to find (2, 1, -1)
          -exp_term + 10
        end,
        search_space: %{x: -5..5, y: -5..5, z: -5..5},
        metadata: %{}
      }

      # With amplitude amplification
      {:ok, amplified_result} =
        SuperpositionSearch.optimize(challenging_problem,
          max_iterations: 200,
          amplitude_amplification: true
        )

      # Without amplitude amplification
      {:ok, basic_result} =
        SuperpositionSearch.optimize(challenging_problem,
          max_iterations: 200,
          amplitude_amplification: false
        )

      # Amplified version should converge better
      assert amplified_result.confidence >= basic_result.confidence
      assert amplified_result.objective_value <= basic_result.objective_value + 2.0
    end

    test "measurement frequency affects convergence monitoring" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> (x - 1) * (x - 1) + (y - 2) * (y - 2) end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{}
      }

      # High measurement frequency
      {:ok, frequent_result} =
        SuperpositionSearch.optimize(problem,
          max_iterations: 200,
          # Measure every 10 iterations
          measurement_frequency: 10
        )

      # Low measurement frequency
      {:ok, infrequent_result} =
        SuperpositionSearch.optimize(problem,
          max_iterations: 200,
          # Measure every 100 iterations
          measurement_frequency: 100
        )

      # Both should converge, but frequent measurement may provide better tracking
      assert is_map(frequent_result.solution)
      assert is_map(infrequent_result.solution)
      assert frequent_result.confidence > 0.0
      assert infrequent_result.confidence > 0.0
    end

    test "convergence threshold controls optimization precision" do
      problem = %{
        variables: [:x],
        constraints: [],
        # Minimum at π
        objective_function: fn %{x: x} -> (x - 3.14159) * (x - 3.14159) end,
        search_space: %{x: 0..10},
        metadata: %{}
      }

      # Loose convergence
      {:ok, loose_result} =
        SuperpositionSearch.optimize(problem,
          convergence_threshold: 0.1,
          max_iterations: 1000
        )

      # Tight convergence
      {:ok, tight_result} =
        SuperpositionSearch.optimize(problem,
          convergence_threshold: 0.001,
          max_iterations: 1000
        )

      # Tighter threshold should produce more precise result
      loose_error = abs(loose_result.solution.x - 3.14159)
      tight_error = abs(tight_result.solution.x - 3.14159)

      # Allow some variance, but tight should generally be better
      assert tight_error <= loose_error + 0.5
      # More work for precision
      assert tight_result.iterations >= loose_result.iterations
    end
  end

  describe "optimize/2 - Mathematical Invariants and Properties" do
    test "maintains quantum normalization throughout optimization" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x * x + y * y end,
        search_space: %{x: -2..2, y: -2..2},
        metadata: %{}
      }

      # This test verifies that the internal quantum state remains normalized
      # We can't directly access internal state, but we can verify output consistency
      results =
        for _run <- 1..5 do
          {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 50)
          result
        end

      # All results should be valid and have reasonable quantum advantage
      for result <- results do
        assert is_map(result.solution)
        assert result.confidence >= 0.0 and result.confidence <= 1.0
        assert result.quantum_advantage >= 0.0
        # For this quadratic function
        assert result.objective_value >= 0.0
      end

      # Results should be relatively consistent (quantum variance should be bounded)
      objectives = Enum.map(results, & &1.objective_value)
      mean_obj = Enum.sum(objectives) / length(objectives)

      variance =
        Enum.map(objectives, &(&1 - mean_obj))
        |> Enum.map(&(&1 * &1))
        |> Enum.sum()
        |> Kernel./(length(objectives))

      # Variance should be reasonable (not excessive quantum noise). This
      # quadratic problem's global optimum is reliably found every run
      # (objective_value consistently converges to 0), which legitimately
      # makes both variance and mean 0 — a strictly better outcome than any
      # positive bound, so the comparison must allow equality.
      assert variance <= mean_obj * mean_obj * 2.0
    end

    test "solution respects search space bounds strictly" do
      problem = %{
        variables: [:x, :y, :z],
        constraints: [],
        # Maximize x+2y+3z
        objective_function: fn %{x: x, y: y, z: z} -> -x - 2 * y - 3 * z end,
        search_space: %{x: 1..5, y: -2..3, z: 0..10},
        metadata: %{}
      }

      assert {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 100)

      # Solution must be within bounds
      # Small numerical tolerance
      assert result.solution.x >= 1.0 - 0.01
      assert result.solution.x <= 5.0 + 0.01
      assert result.solution.y >= -2.0 - 0.01
      assert result.solution.y <= 3.0 + 0.01
      assert result.solution.z >= 0.0 - 0.01
      assert result.solution.z <= 10.0 + 0.01
    end

    test "objective function evaluation is deterministic" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} ->
          x * x + y * y + x * y + :math.sin(x) + :math.cos(y)
        end,
        search_space: %{x: -3..3, y: -3..3},
        metadata: %{}
      }

      assert {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 100)

      solution = result.solution

      # Same solution should always give same objective value
      obj1 = problem.objective_function.(solution)
      obj2 = problem.objective_function.(solution)
      obj3 = problem.objective_function.(solution)

      assert obj1 == obj2
      assert obj2 == obj3
      # Should match reported value
      assert abs(obj1 - result.objective_value) < 0.001
    end

    test "convergence is monotonic in expectation" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x * x + y * y end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{}
      }

      # Run optimization with increasing iterations
      iteration_counts = [50, 100, 200, 400]

      results =
        for max_iter <- iteration_counts do
          {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: max_iter)
          {max_iter, result.objective_value}
        end

      # Generally, more iterations should not make results significantly worse
      # Allow some variance due to quantum randomness
      objectives = Enum.map(results, &elem(&1, 1))

      # The last result should be among the better half
      best_objective = Enum.min(objectives)
      worst_objective = Enum.max(objectives)
      final_objective = List.last(objectives)

      tolerance = (worst_objective - best_objective) * 0.6
      assert final_objective <= best_objective + tolerance
    end
  end

  describe "optimize/2 - Performance and Scalability" do
    @tag :performance
    test "demonstrates O(√N) quantum speedup for large problems" do
      # Create problems of increasing size to measure scaling
      # Variable counts
      problem_sizes = [4, 8, 16]

      execution_times =
        for var_count <- problem_sizes do
          variables = for i <- 1..var_count, do: String.to_atom("x#{i}")

          problem = %{
            variables: variables,
            constraints: [],
            objective_function: fn solution ->
              Map.values(solution) |> Enum.map(&(&1 * &1)) |> Enum.sum()
            end,
            search_space: variables |> Map.new(fn var -> {var, -10..10} end),
            metadata: %{problem_size: var_count}
          }

          start_time = System.system_time(:millisecond)
          {:ok, _result} = SuperpositionSearch.optimize(problem, max_iterations: 100)
          end_time = System.system_time(:millisecond)

          {var_count, end_time - start_time}
        end

      # Verify scaling is sub-exponential (quantum advantage)
      [{4, time4}, {8, time8}, {16, time16}] = execution_times

      # Classical scaling would be exponential, quantum should be much better
      # Time shouldn't increase more than 4x when problem size doubles
      assert time8 <= time4 * 4
      assert time16 <= time8 * 4

      # All should complete in reasonable time
      # Less than 30 seconds even for largest
      assert time16 < 30_000
    end

    @tag :performance
    test "memory usage scales logarithmically with problem size" do
      # We can't directly measure quantum state memory, but we can verify
      # that large problems don't cause memory issues

      large_problem = %{
        variables: Enum.map(1..20, &String.to_atom("var#{&1}")),
        constraints: [],
        objective_function: fn solution ->
          # Complex objective with interactions
          values = Map.values(solution)
          linear = Enum.sum(values)
          quadratic = values |> Enum.map(&(&1 * &1)) |> Enum.sum()

          interactions =
            for(i <- 0..9, j <- (i + 1)..9, do: Enum.at(values, i) * Enum.at(values, j))
            |> Enum.sum()

          linear + 0.1 * quadratic + 0.01 * interactions
        end,
        search_space:
          1..20
          |> Map.new(fn i ->
            {String.to_atom("var#{i}"), -5..5}
          end),
        metadata: %{problem_type: :large_scale}
      }

      # Should complete without memory issues
      memory_before = :erlang.memory(:total)
      assert {:ok, result} = SuperpositionSearch.optimize(large_problem, max_iterations: 200)
      memory_after = :erlang.memory(:total)

      memory_used = memory_after - memory_before

      # Memory usage should be reasonable (< 100MB for 20 variables)
      assert memory_used < 100_000_000
      assert is_map(result.solution)
      assert map_size(result.solution) == 20
    end

    @tag :performance
    test "converges faster than classical random search" do
      # Problem where quantum advantage is significant
      problem = %{
        variables: [:x, :y, :z],
        constraints: [],
        objective_function: fn %{x: x, y: y, z: z} ->
          # Needle-in-haystack with narrow global minimum
          if abs(x - 2.5) < 0.5 and abs(y + 1.5) < 0.5 and abs(z - 0.5) < 0.5 do
            -(x - 2.5) * (x - 2.5) - (y + 1.5) * (y + 1.5) - (z - 0.5) * (z - 0.5)
          else
            # High penalty outside target region
            100 + :math.sqrt(x * x + y * y + z * z)
          end
        end,
        search_space: %{x: -5..5, y: -5..5, z: -5..5},
        metadata: %{problem_type: :needle_in_haystack}
      }

      assert {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 300)

      # Should demonstrate significant quantum advantage for this problem type
      # Much better than random search
      assert result.quantum_advantage > 10.0

      # Should find the needle (global optimum near (2.5, -1.5, 0.5))
      assert abs(result.solution.x - 2.5) < 1.5
      assert abs(result.solution.y + 1.5) < 1.5
      assert abs(result.solution.z - 0.5) < 1.5
      # Much better than penalty region
      assert result.objective_value < 50
    end
  end

  describe "optimize/2 - Edge Cases and Error Handling" do
    test "handles empty search space gracefully" do
      empty_problem = %{
        variables: [],
        constraints: [],
        objective_function: fn _ -> 0.0 end,
        search_space: %{},
        metadata: %{}
      }

      result = SuperpositionSearch.optimize(empty_problem, max_iterations: 10)

      case result do
        {:ok, optimization_result} ->
          assert is_map(optimization_result.solution)
          assert optimization_result.solution == %{}

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "handles malformed objective function gracefully" do
      bad_problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn _solution -> raise "Simulated error" end,
        search_space: %{x: 0..1},
        metadata: %{}
      }

      assert {:error, {:optimization_failed, _error}} =
               SuperpositionSearch.optimize(bad_problem, max_iterations: 5)
    end

    test "handles invalid constraint functions gracefully" do
      bad_constraint_problem = %{
        variables: [:x],
        constraints: [
          %{type: :bound, expression: fn _solution -> raise "Bad constraint" end, weight: 1.0}
        ],
        objective_function: fn %{x: x} -> x end,
        search_space: %{x: 0..1},
        metadata: %{}
      }

      result = SuperpositionSearch.optimize(bad_constraint_problem, max_iterations: 5)
      assert {:error, _} = result
    end

    test "handles infinite and NaN objective values" do
      problem_with_inf = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Can produce inf/NaN
          if x == 0, do: :math.log(abs(x)), else: 1.0 / x
        end,
        search_space: %{x: -2..2},
        metadata: %{}
      }

      # Should handle gracefully and not crash
      result = SuperpositionSearch.optimize(problem_with_inf, max_iterations: 20)

      case result do
        {:ok, optimization_result} ->
          # If it succeeds, result should be valid
          assert is_map(optimization_result.solution)

          assert is_number(optimization_result.objective_value) and
                   not :math.isinf(optimization_result.objective_value) and
                   not :math.isnan(optimization_result.objective_value)

        {:error, _reason} ->
          # Acceptable to fail on pathological functions
          :ok
      end
    end

    test "handles very large search spaces without memory explosion" do
      huge_problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x + y end,
        # Million possible combinations
        search_space: %{x: 1..1000, y: 1..1000},
        metadata: %{search_space_size: 1_000_000}
      }

      # Should handle large spaces via sampling/approximation
      memory_before = :erlang.memory(:total)
      assert {:ok, result} = SuperpositionSearch.optimize(huge_problem, max_iterations: 100)
      memory_after = :erlang.memory(:total)

      # Should not use excessive memory
      memory_increase = memory_after - memory_before
      # Less than 50MB increase
      assert memory_increase < 50_000_000

      assert is_map(result.solution)
      assert result.solution.x >= 1 and result.solution.x <= 1000
      assert result.solution.y >= 1 and result.solution.y <= 1000
    end

    test "handles zero max_iterations gracefully" do
      simple_problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x end,
        search_space: %{x: 0..1},
        metadata: %{}
      }

      result = SuperpositionSearch.optimize(simple_problem, max_iterations: 0)

      case result do
        {:ok, optimization_result} ->
          assert optimization_result.iterations == 0
          assert is_map(optimization_result.solution)

        {:error, _reason} ->
          # Acceptable to error on zero iterations
          :ok
      end
    end

    test "handles conflicting constraints appropriately" do
      conflicted_problem = %{
        variables: [:x],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= 5 end, weight: 1.0},
          # Impossible!
          %{type: :bound, expression: fn %{x: x} -> x <= 3 end, weight: 1.0}
        ],
        objective_function: fn %{x: x} -> x end,
        search_space: %{x: 0..10},
        metadata: %{}
      }

      result = SuperpositionSearch.optimize(conflicted_problem, max_iterations: 50)

      case result do
        {:ok, optimization_result} ->
          # If it finds a solution, it should at least be in search space
          assert optimization_result.solution.x >= 0
          assert optimization_result.solution.x <= 10

        {:error, _reason} ->
          # Acceptable to fail on impossible constraints
          :ok
      end
    end
  end

  describe "optimize/2 - Integration with QuantumState" do
    test "properly utilizes quantum state evolution" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x * x + y * y end,
        search_space: %{x: -3..3, y: -3..3},
        metadata: %{}
      }

      # Test that quantum state is properly created and evolved
      assert {:ok, result} =
               SuperpositionSearch.optimize(problem,
                 max_iterations: 100,
                 superposition_width: :auto,
                 measurement_frequency: 25
               )

      # Result should show evidence of quantum evolution
      assert result.quantum_advantage > 0.0
      assert result.iterations > 0
      assert result.convergence_time > 0

      # Solution should be reasonable for this convex problem
      assert abs(result.solution.x) < 2.0
      assert abs(result.solution.y) < 2.0
      assert result.objective_value < 10.0
    end

    test "quantum superposition explores multiple paths simultaneously" do
      # Problem where multiple good solutions exist
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} ->
          # Multiple local minima at (±2, ±2)
          min1 = (x - 2) * (x - 2) + (y - 2) * (y - 2)
          min2 = (x + 2) * (x + 2) + (y - 2) * (y - 2)
          min3 = (x - 2) * (x - 2) + (y + 2) * (y + 2)
          min4 = (x + 2) * (x + 2) + (y + 2) * (y + 2)

          Enum.min([min1, min2, min3, min4]) +
            0.1 * :math.sin(x * :math.pi()) * :math.cos(y * :math.pi())
        end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{problem_type: :multiple_optima}
      }

      # Run multiple times to see if it finds different optima
      solutions =
        for _run <- 1..5 do
          {:ok, result} = SuperpositionSearch.optimize(problem, max_iterations: 150)
          {result.solution.x, result.solution.y}
        end

      # Should find solutions near the multiple optima
      near_optimum = fn {x, y} ->
        (abs(x - 2) < 1.5 and abs(y - 2) < 1.5) or
          (abs(x + 2) < 1.5 and abs(y - 2) < 1.5) or
          (abs(x - 2) < 1.5 and abs(y + 2) < 1.5) or
          (abs(x + 2) < 1.5 and abs(y + 2) < 1.5)
      end

      good_solutions = Enum.count(solutions, near_optimum)
      # Should find good solutions most of the time
      assert good_solutions >= 3
    end
  end
end
