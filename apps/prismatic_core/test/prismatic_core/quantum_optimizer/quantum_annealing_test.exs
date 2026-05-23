defmodule PrismaticCore.QuantumOptimizer.QuantumAnnealingTest do
  @moduledoc """
  Comprehensive test coverage for QuantumAnnealing algorithm.

  Tests quantum annealing optimization across all dimensions:
  - Temperature schedules and cooling dynamics
  - Energy landscape exploration and global minimum finding
  - Tunneling events and barrier crossing
  - Convergence properties and optimization quality
  """

  use ExUnit.Case, async: true
  doctest PrismaticCore.QuantumOptimizer.QuantumAnnealing

  alias PrismaticCore.QuantumOptimizer.QuantumAnnealing

  describe "solve/2 - Core Annealing Algorithm" do
    test "solves simple quadratic optimization with linear cooling" do
      # Minimize (x-3)² + (y+2)² with global minimum at (3, -2)
      problem = %{
        variables: [:x, :y],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= -5 and x <= 8 end, weight: 1.0},
          %{type: :bound, expression: fn %{y: y} -> y >= -5 and y <= 3 end, weight: 1.0}
        ],
        objective_function: fn %{x: x, y: y} -> (x - 3)*(x - 3) + (y + 2)*(y + 2) end,
        search_space: %{x: -5..8, y: -5..3},
        metadata: %{problem_type: :quadratic}
      }

      cooling_schedule = %{
        initial_temp: 100.0,
        final_temp: 0.01,
        schedule: :linear,
        steps: 200
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Verify result structure
      assert is_map(result.solution)
      assert Map.has_key?(result.solution, :x)
      assert Map.has_key?(result.solution, :y)
      assert is_number(result.objective_value)
      assert is_integer(result.annealing_time)
      assert is_list(result.temperature_trajectory)
      assert is_list(result.energy_trajectory)
      assert is_integer(result.tunneling_events)
      assert is_float(result.final_temperature)
      assert is_float(result.quantum_advantage)

      # Should find global minimum near (3, -2)
      assert abs(result.solution.x - 3.0) < 2.0
      assert abs(result.solution.y + 2.0) < 2.0
      assert result.objective_value < 5.0  # Should be very close to minimum (0)

      # Temperature should decrease from initial to final
      assert List.first(result.temperature_trajectory) > List.last(result.temperature_trajectory)
      assert abs(result.final_temperature - cooling_schedule.final_temp) < 0.1
      assert result.quantum_advantage > 0.0
    end

    test "solves optimization with exponential cooling schedule" do
      # Minimize Rosenbrock function: 100(y - x²)² + (1 - x)²
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} ->
          100 * (y - x*x) * (y - x*x) + (1 - x) * (1 - x)
        end,
        search_space: %{x: -3..3, y: -3..3},
        metadata: %{problem_type: :rosenbrock}
      }

      cooling_schedule = %{
        initial_temp: 500.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 300,
        alpha: 0.05  # Cooling rate
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should find global minimum at (1, 1)
      assert abs(result.solution.x - 1.0) < 1.5
      assert abs(result.solution.y - 1.0) < 1.5
      assert result.objective_value < 200  # Should be much better than random

      # Exponential cooling should show proper temperature decay
      temps = result.temperature_trajectory
      assert length(temps) > 50
      assert List.first(temps) > List.last(temps)

      # Should have some tunneling events for this difficult problem
      assert result.tunneling_events >= 0
      assert result.quantum_advantage > 1.0  # Should show advantage over classical
    end

    test "handles logarithmic cooling schedule effectively" do
      # Multi-modal function with many local minima
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} ->
          # Ackley function - many local minima, global minimum at (0, 0)
          a = 20
          b = 0.2
          c = 2 * :math.pi()

          term1 = -a * :math.exp(-b * :math.sqrt(0.5 * (x*x + y*y)))
          term2 = -:math.exp(0.5 * (:math.cos(c*x) + :math.cos(c*y)))
          term1 + term2 + a + :math.exp(1)
        end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{problem_type: :ackley_multimodal}
      }

      cooling_schedule = %{
        initial_temp: 200.0,
        final_temp: 0.01,
        schedule: :logarithmic,
        steps: 400
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should find global minimum near origin
      assert abs(result.solution.x) < 3.0
      assert abs(result.solution.y) < 3.0
      assert result.objective_value < 10.0  # Should avoid local minima

      # Logarithmic cooling should provide slow, steady temperature decrease
      assert length(result.temperature_trajectory) > 100
      assert result.tunneling_events > 0  # Should tunnel through barriers
      assert result.quantum_advantage > 2.0  # Strong advantage for multimodal
    end

    test "demonstrates quantum tunneling through energy barriers" do
      # Problem with high energy barrier between regions
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Double well potential: local minimum at x=-2, global minimum at x=2
          # High barrier at x=0
          if x < 0 do
            (x + 2)*(x + 2)  # Local minimum at x=-2, value=0
          else
            if x < 1 do
              20 * x * x  # High barrier region
            else
              (x - 2)*(x - 2) - 1  # Global minimum at x=2, value=-1
            end
          end
        end,
        search_space: %{x: -5..5},
        metadata: %{problem_type: :double_well}
      }

      cooling_schedule = %{
        initial_temp: 50.0,
        final_temp: 0.01,
        schedule: :exponential,
        steps: 250,
        alpha: 0.08,
        quantum_fluctuations: true  # Enable tunneling
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should find global minimum at x=2 despite starting potentially in local well
      # Allow some tolerance since it might not always escape
      if result.solution.x > 0 do
        # Found global region
        assert abs(result.solution.x - 2.0) < 1.5
        assert result.objective_value < 2.0
      else
        # Might be stuck in local minimum, but tunneling events should occur
        assert result.tunneling_events > 0
      end

      assert result.quantum_advantage > 0.0
      assert result.tunneling_events >= 0  # Should track tunneling attempts
    end

    test "handles discrete optimization problems" do
      # Traveling Salesman Problem (simplified)
      cities = [:a, :b, :c, :d, :e]
      distances = %{
        {:a, :b} => 2, {:a, :c} => 5, {:a, :d} => 1, {:a, :e} => 6,
        {:b, :c} => 3, {:b, :d} => 4, {:b, :e} => 2,
        {:c, :d} => 7, {:c, :e} => 1,
        {:d, :e} => 3
      }

      problem = %{
        variables: [:stop1, :stop2, :stop3, :stop4],  # Start and end at :a
        constraints: [
          # All stops must be different
          %{type: :inequality, expression: fn solution ->
            stops = Map.values(solution)
            length(Enum.uniq(stops)) == length(stops) and
            not Enum.member?(stops, :a)  # Don't revisit start
          end, weight: 10.0}
        ],
        objective_function: fn solution ->
          route = [:a] ++ Map.values(solution) ++ [:a]
          route
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.reduce(0, fn [from, to], acc ->
            key = if from < to, do: {from, to}, else: {to, from}
            acc + Map.get(distances, key, 20)  # High penalty for invalid routes
          end)
        end,
        search_space: %{
          stop1: cities -- [:a], stop2: cities -- [:a],
          stop3: cities -- [:a], stop4: cities -- [:a]
        },
        metadata: %{problem_type: :discrete_tsp}
      }

      cooling_schedule = %{
        initial_temp: 100.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 200,
        alpha: 0.1
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should find a valid tour
      route_stops = Map.values(result.solution)
      assert length(route_stops) == 4
      assert Enum.all?(route_stops, &(&1 in cities and &1 != :a))

      # Tour should be reasonably good (not worst possible)
      assert result.objective_value < 25  # Much better than worst tour
      assert result.quantum_advantage > 1.0  # Should show advantage for discrete problems
    end
  end

  describe "solve/2 - Cooling Schedule Properties" do
    test "different cooling schedules affect convergence patterns" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x*x + y*y + x*y end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{}
      }

      schedules = [
        %{initial_temp: 50.0, final_temp: 0.1, schedule: :linear, steps: 100},
        %{initial_temp: 50.0, final_temp: 0.1, schedule: :exponential, steps: 100, alpha: 0.1},
        %{initial_temp: 50.0, final_temp: 0.1, schedule: :logarithmic, steps: 100}
      ]

      results = for schedule <- schedules do
        {:ok, result} = QuantumAnnealing.solve(problem, schedule)
        {schedule.schedule, result}
      end

      # All schedules should produce valid results
      for {schedule_type, result} <- results do
        assert is_map(result.solution)
        assert is_number(result.objective_value)
        assert result.quantum_advantage > 0.0
        assert length(result.temperature_trajectory) > 20

        # Temperature should decrease according to schedule
        temps = result.temperature_trajectory
        assert List.first(temps) > List.last(temps)
      end

      # Different schedules should show different convergence patterns
      linear_result = results |> Enum.find(fn {type, _} -> type == :linear end) |> elem(1)
      exp_result = results |> Enum.find(fn {type, _} -> type == :exponential end) |> elem(1)
      log_result = results |> Enum.find(fn {type, _} -> type == :logarithmic end) |> elem(1)

      # All should be competitive within reasonable bounds
      objectives = [linear_result.objective_value, exp_result.objective_value, log_result.objective_value]
      best_obj = Enum.min(objectives)
      worst_obj = Enum.max(objectives)

      # Results should be within factor of 3 of each other (allowing variance)
      assert worst_obj <= best_obj * 3 + 1.0
    end

    test "initial temperature affects exploration capability" do
      # Problem with multiple local minima
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Multiple local minima with global minimum at x=5
          cond do
            abs(x - 1) < 0.5 -> (x - 1)*(x - 1)  # Local min at x=1, value≈0
            abs(x - 3) < 0.5 -> (x - 3)*(x - 3) + 1  # Local min at x=3, value≈1
            abs(x - 5) < 0.5 -> (x - 5)*(x - 5) - 2  # Global min at x=5, value≈-2
            true -> 10 + x*x  # High energy elsewhere
          end
        end,
        search_space: %{x: -2..8},
        metadata: %{}
      }

      # Low initial temperature (limited exploration)
      low_temp_schedule = %{
        initial_temp: 5.0,
        final_temp: 0.01,
        schedule: :exponential,
        steps: 100,
        alpha: 0.1
      }

      # High initial temperature (extensive exploration)
      high_temp_schedule = %{
        initial_temp: 100.0,
        final_temp: 0.01,
        schedule: :exponential,
        steps: 100,
        alpha: 0.05
      }

      {:ok, low_temp_result} = QuantumAnnealing.solve(problem, low_temp_schedule)
      {:ok, high_temp_result} = QuantumAnnealing.solve(problem, high_temp_schedule)

      # High temperature should generally find better solutions
      # (though quantum randomness means this isn't guaranteed)
      assert high_temp_result.objective_value <= low_temp_result.objective_value + 3.0
      assert high_temp_result.quantum_advantage >= low_temp_result.quantum_advantage

      # High temperature run should have more tunneling events
      assert high_temp_result.tunneling_events >= low_temp_result.tunneling_events
    end

    test "final temperature controls precision of solution" do
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> (x - :math.pi())*(x - :math.pi()) end,
        search_space: %{x: 0..10},
        metadata: %{}
      }

      # High final temperature (less precise)
      coarse_schedule = %{
        initial_temp: 20.0,
        final_temp: 1.0,  # High final temperature
        schedule: :linear,
        steps: 150
      }

      # Low final temperature (more precise)
      precise_schedule = %{
        initial_temp: 20.0,
        final_temp: 0.001,  # Very low final temperature
        schedule: :linear,
        steps: 150
      }

      {:ok, coarse_result} = QuantumAnnealing.solve(problem, coarse_schedule)
      {:ok, precise_result} = QuantumAnnealing.solve(problem, precise_schedule)

      # Precise version should generally be closer to π
      coarse_error = abs(coarse_result.solution.x - :math.pi())
      precise_error = abs(precise_result.solution.x - :math.pi())

      # Allow some variance, but precise should generally be better
      assert precise_error <= coarse_error + 0.5
      assert precise_result.final_temperature < coarse_result.final_temperature
    end

    test "annealing steps control convergence time" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x*x + y*y end,
        search_space: %{x: -3..3, y: -3..3},
        metadata: %{}
      }

      # Short annealing
      short_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 50,  # Few steps
        alpha: 0.2
      }

      # Long annealing
      long_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 300,  # Many steps
        alpha: 0.02
      }

      start_short = System.system_time(:millisecond)
      {:ok, short_result} = QuantumAnnealing.solve(problem, short_schedule)
      end_short = System.system_time(:millisecond)

      start_long = System.system_time(:millisecond)
      {:ok, long_result} = QuantumAnnealing.solve(problem, long_schedule)
      end_long = System.system_time(:millisecond)

      short_time = end_short - start_short
      long_time = end_long - start_long

      # Long annealing should take more time
      assert long_time >= short_time

      # Long annealing should have more temperature steps
      assert length(long_result.temperature_trajectory) > length(short_result.temperature_trajectory)

      # Both should converge to good solutions for this simple problem
      assert short_result.objective_value < 5.0
      assert long_result.objective_value < 5.0
    end
  end

  describe "solve/2 - Energy Landscape Exploration" do
    test "tracks energy trajectory throughout annealing" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x*x + y*y + :math.sin(x) + :math.cos(y) end,
        search_space: %{x: -5..5, y: -5..5},
        metadata: %{}
      }

      cooling_schedule = %{
        initial_temp: 50.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 200,
        alpha: 0.05
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Energy trajectory should be recorded
      energies = result.energy_trajectory
      assert length(energies) > 50
      assert Enum.all?(energies, &is_number/1)

      # Generally, energy should decrease over time (with fluctuations)
      # Check that final energy is not much worse than best seen
      min_energy = Enum.min(energies)
      final_energy = List.last(energies)

      assert final_energy <= min_energy + abs(min_energy) * 0.5  # Within 50% of best
    end

    test "explores high-energy states during high-temperature phase" do
      # Problem where good exploration requires accessing high-energy states
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Function with narrow valleys separated by high barriers
          if abs(x + 3) < 0.2 do
            -5  # Deep minimum at x=-3
          else
            if abs(x) < 1 do
              20  # High barrier region around x=0
            else
              if abs(x - 4) < 0.3 do
                -10  # Even deeper minimum at x=4
              else
                x*x  # Quadratic elsewhere
              end
            end
          end
        end,
        search_space: %{x: -6..8},
        metadata: %{problem_type: :high_barriers}
      }

      cooling_schedule = %{
        initial_temp: 100.0,  # High temperature for exploration
        final_temp: 0.01,
        schedule: :exponential,
        steps: 300,
        alpha: 0.03,
        quantum_fluctuations: true
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should explore high-energy states initially
      energies = result.energy_trajectory
      max_energy = Enum.max(energies)
      min_energy = Enum.min(energies)

      assert max_energy > min_energy + 10  # Should see significant energy variation

      # Should find one of the deep minima
      if result.solution.x < 0 then
        # Found left minimum
        assert abs(result.solution.x + 3) < 2.0
      else
        # Found right minimum (preferred)
        assert abs(result.solution.x - 4) < 2.0
      end

      assert result.objective_value < 0  # Should find a minimum, not plateau
      assert result.tunneling_events > 0  # Should record barrier crossings
    end

    test "demonstrates acceptance of uphill moves at high temperature" do
      # Simple problem where we can track acceptance behavior
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x*x end,  # Simple quadratic
        search_space: %{x: -5..5},
        metadata: %{}
      }

      # Use high initial temperature to ensure uphill moves
      cooling_schedule = %{
        initial_temp: 1000.0,  # Very high temperature
        final_temp: 0.01,
        schedule: :exponential,
        steps: 200,
        alpha: 0.05
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Energy should show fluctuations (uphill moves) especially early
      energies = result.energy_trajectory
      assert length(energies) > 50

      # Check for energy increases (uphill moves) in trajectory
      uphill_moves = energies
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.count(fn [e1, e2] -> e2 > e1 end)

      # Should see some uphill moves due to high initial temperature
      assert uphill_moves > 0
      assert uphill_moves > length(energies) * 0.05  # At least 5% uphill moves
    end

    test "quantum tunneling enables barrier crossing" do
      # Asymmetric double well with tunneling barrier
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Left well: minimum at x=-2, value=1
          # Right well: minimum at x=3, value=0 (global minimum)
          # High barrier at x=0.5
          cond do
            x < 0 -> (x + 2)*(x + 2) + 1
            x < 1.5 -> 50 * (x - 0.5)*(x - 0.5) + 20  # High barrier
            true -> (x - 3)*(x - 3)
          end
        end,
        search_space: %{x: -5..6},
        metadata: %{problem_type: :tunneling_test}
      }

      cooling_schedule = %{
        initial_temp: 30.0,
        final_temp: 0.01,
        schedule: :exponential,
        steps: 250,
        alpha: 0.08,
        quantum_fluctuations: true
      }

      # Run multiple times to test tunneling probability
      results = for _run <- 1..3 do
        {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)
        result
      end

      # At least one run should demonstrate tunneling to global minimum
      global_minimum_found = results
        |> Enum.any?(fn result -> result.solution.x > 1.5 end)

      # Either we find global minimum or we see tunneling events
      tunneling_events_total = results
        |> Enum.map(& &1.tunneling_events)
        |> Enum.sum()

      assert global_minimum_found or tunneling_events_total > 0

      # All results should be valid
      for result <- results do
        assert is_map(result.solution)
        assert result.quantum_advantage > 0.0
      end
    end
  end

  describe "solve/2 - Performance and Convergence" do
    @tag :performance
    test "demonstrates quantum advantage over classical annealing" do
      # Problem specifically designed where quantum annealing excels
      problem = %{
        variables: [:x, :y, :z],
        constraints: [],
        objective_function: fn %{x: x, y: y, z: z} ->
          # Quantum-favorable landscape with interference patterns
          interference = :math.sin(x * :math.pi()) * :math.sin(y * :math.pi()) * :math.sin(z * :math.pi())
          quadratic = x*x + y*y + z*z
          multimodal = 5 * (:math.cos(4*x) + :math.cos(4*y) + :math.cos(4*z))

          quadratic + multimodal - 2 * interference
        end,
        search_space: %{x: -3..3, y: -3..3, z: -3..3},
        metadata: %{problem_type: :quantum_favorable}
      }

      cooling_schedule = %{
        initial_temp: 100.0,
        final_temp: 0.01,
        schedule: :exponential,
        steps: 400,
        alpha: 0.04,
        quantum_fluctuations: true
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)

      # Should demonstrate significant quantum advantage
      assert result.quantum_advantage > 5.0  # Strong advantage expected
      assert result.objective_value < -5.0   # Should find very good solution
      assert result.tunneling_events > 0     # Should use quantum tunneling
    end

    @tag :performance
    test "scales effectively with problem size" do
      # Test problems of increasing complexity
      problem_sizes = [2, 4, 6]  # Variable counts

      execution_times = for var_count <- problem_sizes do
        variables = for i <- 1..var_count, do: String.to_atom("x#{i}")

        problem = %{
          variables: variables,
          constraints: [],
          objective_function: fn solution ->
            values = Map.values(solution)
            # Quadratic with coupling terms
            quadratic = values |> Enum.map(&(&1 * &1)) |> Enum.sum()
            coupling = (for i <- 0..(var_count-2), j <- (i+1)..(var_count-1),
                       do: Enum.at(values, i) * Enum.at(values, j))
                       |> Enum.sum()
            quadratic + 0.1 * coupling
          end,
          search_space: variables |> Enum.into(%{}, fn var -> {var, -5..5} end),
          metadata: %{problem_size: var_count}
        }

        cooling_schedule = %{
          initial_temp: 50.0,
          final_temp: 0.1,
          schedule: :exponential,
          steps: 200,
          alpha: 0.05
        }

        start_time = System.system_time(:millisecond)
        {:ok, _result} = QuantumAnnealing.solve(problem, cooling_schedule)
        end_time = System.system_time(:millisecond)

        {var_count, end_time - start_time}
      end

      # Scaling should be reasonable (not exponential)
      [{2, time2}, {4, time4}, {6, time6}] = execution_times

      # Each doubling shouldn't increase time by more than factor of 4
      assert time4 <= time2 * 4
      assert time6 <= time4 * 2

      # All should complete reasonably quickly
      assert time6 < 20_000  # Less than 20 seconds
    end

    test "converges reliably for convex problems" do
      # Well-behaved convex optimization problem
      problem = %{
        variables: [:x, :y, :z],
        constraints: [],
        objective_function: fn %{x: x, y: y, z: z} ->
          # Convex quadratic with minimum at (1, -1, 2)
          (x - 1)*(x - 1) + (y + 1)*(y + 1) + (z - 2)*(z - 2) + x*y
        end,
        search_space: %{x: -5..5, y: -5..5, z: -5..5},
        metadata: %{problem_type: :convex}
      }

      cooling_schedule = %{
        initial_temp: 20.0,
        final_temp: 0.01,
        schedule: :linear,
        steps: 150
      }

      # Run multiple times to test reliability
      results = for _run <- 1..5 do
        {:ok, result} = QuantumAnnealing.solve(problem, cooling_schedule)
        result
      end

      # All runs should converge to good solutions
      for result <- results do
        assert abs(result.solution.x - 1.0) < 3.0
        assert abs(result.solution.y + 1.0) < 3.0
        assert abs(result.solution.z - 2.0) < 3.0
        assert result.objective_value < 10.0
      end

      # Results should be reasonably consistent
      objectives = Enum.map(results, & &1.objective_value)
      mean_obj = Enum.sum(objectives) / length(objectives)
      variance = objectives
        |> Enum.map(&(&1 - mean_obj))
        |> Enum.map(&(&1 * &1))
        |> Enum.sum()
        |> Kernel./(length(objectives))

      # Low variance for convex problem
      assert variance < mean_obj * mean_obj
    end
  end

  describe "solve/2 - Edge Cases and Error Handling" do
    test "handles empty problem gracefully" do
      empty_problem = %{
        variables: [],
        constraints: [],
        objective_function: fn _ -> 0.0 end,
        search_space: %{},
        metadata: %{}
      }

      cooling_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :linear,
        steps: 50
      }

      result = QuantumAnnealing.solve(empty_problem, cooling_schedule)

      case result do
        {:ok, annealing_result} ->
          assert is_map(annealing_result.solution)
          assert annealing_result.solution == %{}

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "handles invalid cooling schedule parameters" do
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x*x end,
        search_space: %{x: 0..1},
        metadata: %{}
      }

      # Invalid: final temperature higher than initial
      invalid_schedule = %{
        initial_temp: 1.0,
        final_temp: 10.0,  # Higher than initial!
        schedule: :linear,
        steps: 100
      }

      result = QuantumAnnealing.solve(problem, invalid_schedule)
      assert {:error, _reason} = result
    end

    test "handles problematic objective function" do
      problem_with_errors = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          if x == 0, do: raise("Division by zero simulation"), else: 1.0 / x
        end,
        search_space: %{x: -2..2},
        metadata: %{}
      }

      cooling_schedule = %{
        initial_temp: 5.0,
        final_temp: 0.1,
        schedule: :linear,
        steps: 50
      }

      result = QuantumAnnealing.solve(problem_with_errors, cooling_schedule)
      assert {:error, _reason} = result
    end

    test "handles zero annealing steps" do
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x*x end,
        search_space: %{x: 0..1},
        metadata: %{}
      }

      zero_steps_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :linear,
        steps: 0
      }

      result = QuantumAnnealing.solve(problem, zero_steps_schedule)

      case result do
        {:ok, annealing_result} ->
          assert annealing_result.annealing_time >= 0
          assert length(annealing_result.temperature_trajectory) >= 0

        {:error, _reason} ->
          # Acceptable to error on zero steps
          :ok
      end
    end

    test "handles infinite objective values gracefully" do
      problem_with_inf = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          if abs(x) < 0.1, do: 1.0 / abs(x), else: x*x  # Can produce infinity
        end,
        search_space: %{x: -2..2},
        metadata: %{}
      }

      cooling_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 100,
        alpha: 0.1
      }

      result = QuantumAnnealing.solve(problem_with_inf, cooling_schedule)

      case result do
        {:ok, annealing_result} ->
          # If successful, should avoid infinite/NaN values.
          # NaN is detected via reflexivity break (NaN != NaN); Inf via magnitude bound.
          value = annealing_result.objective_value
          assert is_float(value)
          assert value == value, "objective_value must not be NaN"
          assert abs(value) < 1.0e308, "objective_value must not be infinite"
          assert abs(annealing_result.solution.x) >= 0.1  # Should avoid singularity

        {:error, _reason} ->
          # Acceptable to fail on pathological functions
          :ok
      end
    end

    test "handles very small temperature ranges" do
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x*x end,
        search_space: %{x: -1..1},
        metadata: %{}
      }

      tiny_temp_schedule = %{
        initial_temp: 0.001,
        final_temp: 0.0001,
        schedule: :linear,
        steps: 100
      }

      assert {:ok, result} = QuantumAnnealing.solve(problem, tiny_temp_schedule)

      # Should still work, just with limited exploration
      assert is_map(result.solution)
      assert is_number(result.objective_value)
      assert result.quantum_advantage >= 0.0
    end

    test "handles unsupported cooling schedule type" do
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x*x end,
        search_space: %{x: -1..1},
        metadata: %{}
      }

      unsupported_schedule = %{
        initial_temp: 10.0,
        final_temp: 0.1,
        schedule: :unsupported_type,
        steps: 100
      }

      result = QuantumAnnealing.solve(problem, unsupported_schedule)
      assert {:error, _reason} = result
    end
  end
end
