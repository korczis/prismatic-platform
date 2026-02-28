defmodule PrismaticBifurcation.Mathematical.FormalVerificationBenchmarkTest do
  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Mathematical.FormalVerification

  @moduletag :benchmark
  @moduletag timeout: :infinity

  # ============================================================================
  # Benchmark Test Setup
  # ============================================================================

  defp benchmark(name, fun) do
    # Warmup
    Enum.each(1..10, fn _ -> fun.() end)

    # Measure
    measurements =
      Enum.map(1..100, fn _ ->
        {time_us, _result} = :timer.tc(fun)
        time_us
      end)

    avg_us = Enum.sum(measurements) / length(measurements)
    min_us = Enum.min(measurements)
    max_us = Enum.max(measurements)
    median_us = Enum.at(Enum.sort(measurements), div(length(measurements), 2))

    std_dev =
      measurements
      |> Enum.map(fn x -> (x - avg_us) * (x - avg_us) end)
      |> Enum.sum()
      |> then(&(&1 / length(measurements)))
      |> :math.sqrt()

    IO.puts("""

    ====================================
    Benchmark: #{name}
    ====================================
    Iterations:  100
    Average:     #{Float.round(avg_us / 1000, 3)} ms
    Median:      #{Float.round(median_us / 1000, 3)} ms
    Min:         #{Float.round(min_us / 1000, 3)} ms
    Max:         #{Float.round(max_us / 1000, 3)} ms
    Std Dev:     #{Float.round(std_dev / 1000, 3)} ms
    ====================================
    """)

    %{
      avg_us: avg_us,
      median_us: median_us,
      min_us: min_us,
      max_us: max_us,
      std_dev: std_dev
    }
  end

  # ============================================================================
  # Bifurcation Verification Benchmarks
  # ============================================================================

  describe "Hopf bifurcation verification benchmarks" do
    test "benchmark: simple Hopf verification" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      jacobian = [[0.0, -2.0], [2.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Hopf Verification - Simple Case", fn ->
        FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)
      end)

      # Performance assertion: should complete in < 1ms on average
      assert stats.avg_us < 1000
    end

    test "benchmark: Hopf verification with high frequency" do
      eigenvalues = [
        %{real: 0.0, imaginary: 100.0},
        %{real: 0.0, imaginary: -100.0}
      ]

      jacobian = [[0.0, -100.0], [100.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Hopf Verification - High Frequency", fn ->
        FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)
      end)

      # Should have similar performance regardless of frequency magnitude
      assert stats.avg_us < 1000
    end

    test "benchmark: Hopf verification with near-zero real parts" do
      eigenvalues = [
        %{real: 1.0e-10, imaginary: 1.0},
        %{real: -1.0e-10, imaginary: -1.0}
      ]

      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Hopf Verification - Near-Zero Real", fn ->
        FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)
      end)

      assert stats.avg_us < 1000
    end
  end

  describe "saddle-node bifurcation verification benchmarks" do
    test "benchmark: simple saddle-node verification" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 0.0], [1.0, -1.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Saddle-Node Verification - Simple Case", fn ->
        FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)
      end)

      assert stats.avg_us < 1000
    end

    test "benchmark: saddle-node with large coefficients" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -10.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 100.0], [100.0, -10.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Saddle-Node Verification - Large Coefficients", fn ->
        FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)
      end)

      assert stats.avg_us < 1000
    end
  end

  describe "pitchfork bifurcation verification benchmarks" do
    test "benchmark: simple pitchfork verification" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 1.0], [-1.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Pitchfork Verification - Simple Case", fn ->
        FormalVerification.verify_pitchfork_bifurcation(eigenvalues, jacobian, parameters)
      end)

      assert stats.avg_us < 1000
    end

    test "benchmark: pitchfork with symmetry analysis" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 1.0], [-1.0, -2.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Pitchfork Verification - Symmetry Analysis", fn ->
        FormalVerification.verify_pitchfork_bifurcation(
          eigenvalues, jacobian, parameters, symmetry_axis: :x
        )
      end)

      assert stats.avg_us < 1000
    end
  end

  # ============================================================================
  # Stability Analysis Benchmarks
  # ============================================================================

  describe "stability region computation benchmarks" do
    test "benchmark: low resolution (5x5 grid)" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameter_ranges = %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}

      stats = benchmark("Stability Region - 5x5 Grid", fn ->
        FormalVerification.compute_stability_region(jacobian, parameter_ranges, resolution: 5)
      end)

      # Low resolution should be fast
      assert stats.avg_us < 10_000
    end

    test "benchmark: medium resolution (20x20 grid)" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameter_ranges = %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}

      stats = benchmark("Stability Region - 20x20 Grid", fn ->
        FormalVerification.compute_stability_region(jacobian, parameter_ranges, resolution: 20)
      end)

      # Medium resolution - reasonable time
      assert stats.avg_us < 50_000
    end

    test "benchmark: high resolution (50x50 grid)" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameter_ranges = %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}

      stats = benchmark("Stability Region - 50x50 Grid", fn ->
        FormalVerification.compute_stability_region(jacobian, parameter_ranges, resolution: 50)
      end)

      # High resolution - should still complete in reasonable time
      assert stats.avg_us < 200_000
    end

    test "benchmark: parameter-dependent Jacobian function" do
      jacobian_fn = fn params ->
        mu = Map.get(params, :p1, 0.0)
        [[mu, -1.0], [1.0, mu]]
      end

      parameter_ranges = %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}

      stats = benchmark("Stability Region - Function Jacobian (10x10)", fn ->
        FormalVerification.compute_stability_region(jacobian_fn, parameter_ranges, resolution: 10)
      end)

      # Function evaluation overhead
      assert stats.avg_us < 30_000
    end
  end

  describe "Lyapunov function construction benchmarks" do
    test "benchmark: quadratic Lyapunov for stable system" do
      jacobian = [[-1.0, 0.0], [0.0, -2.0]]

      stats = benchmark("Lyapunov Construction - Diagonal Stable", fn ->
        FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)
      end)

      # Simple analytical solution
      assert stats.avg_us < 500
    end

    test "benchmark: quadratic Lyapunov for coupled stable system" do
      jacobian = [[-2.0, -0.5], [-0.5, -1.0]]

      stats = benchmark("Lyapunov Construction - Coupled Stable", fn ->
        FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)
      end)

      assert stats.avg_us < 500
    end

    test "benchmark: failure detection for unstable system" do
      jacobian = [[1.0, 0.0], [0.0, 2.0]]

      stats = benchmark("Lyapunov Construction - Unstable Detection", fn ->
        FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)
      end)

      # Quick failure detection
      assert stats.avg_us < 300
    end
  end

  # ============================================================================
  # Normal Form Computation Benchmarks
  # ============================================================================

  describe "normal form computation benchmarks" do
    test "benchmark: Hopf normal form (order 3)" do
      jacobian = [[0.0, -2.0], [2.0, 0.0]]

      stats = benchmark("Normal Form - Hopf (Order 3)", fn ->
        FormalVerification.compute_normal_form(jacobian, :hopf, order: 3)
      end)

      assert stats.avg_us < 2000
    end

    test "benchmark: Hopf normal form (order 5)" do
      jacobian = [[0.0, -2.0], [2.0, 0.0]]

      stats = benchmark("Normal Form - Hopf (Order 5)", fn ->
        FormalVerification.compute_normal_form(jacobian, :hopf, order: 5)
      end)

      # Higher order slightly slower
      assert stats.avg_us < 3000
    end

    test "benchmark: saddle-node normal form" do
      jacobian = [[0.0, 0.5], [0.0, -1.0]]

      stats = benchmark("Normal Form - Saddle-Node", fn ->
        FormalVerification.compute_normal_form(jacobian, :saddle_node)
      end)

      assert stats.avg_us < 2000
    end

    test "benchmark: pitchfork normal form" do
      jacobian = [[0.0, 1.0], [-1.0, 0.0]]

      stats = benchmark("Normal Form - Pitchfork", fn ->
        FormalVerification.compute_normal_form(jacobian, :pitchfork)
      end)

      assert stats.avg_us < 2000
    end
  end

  # ============================================================================
  # Topological Methods Benchmarks
  # ============================================================================

  describe "topological degree computation benchmarks" do
    test "benchmark: analytical degree computation" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      domain = %{radius: 1.0}

      stats = benchmark("Topological Degree - Analytical", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :analytical)
      end)

      # Analytical method is very fast (determinant-based)
      assert stats.avg_us < 200
    end

    test "benchmark: numerical degree (50 sample points)" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      domain = %{radius: 1.0, sample_points: 50}

      stats = benchmark("Topological Degree - Numerical (50 points)", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)
      end)

      assert stats.avg_us < 5000
    end

    test "benchmark: numerical degree (200 sample points)" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      domain = %{radius: 1.0, sample_points: 200}

      stats = benchmark("Topological Degree - Numerical (200 points)", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)
      end)

      # Linear scaling with sample points
      assert stats.avg_us < 20_000
    end

    test "benchmark: degree for rotation matrix" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      domain = %{radius: 1.0, sample_points: 100}

      stats = benchmark("Topological Degree - Rotation Matrix", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)
      end)

      assert stats.avg_us < 10_000
    end
  end

  describe "Conley index computation benchmarks" do
    test "benchmark: Conley index for stable node" do
      jacobian = [[-1.0, 0.0], [0.0, -1.0]]
      neighborhood = %{type: :ball, radius: 1.0}

      stats = benchmark("Conley Index - Stable Node", fn ->
        FormalVerification.compute_conley_index(jacobian, neighborhood)
      end)

      assert stats.avg_us < 2000
    end

    test "benchmark: Conley index for saddle point" do
      jacobian = [[1.0, 0.0], [0.0, -1.0]]
      neighborhood = %{type: :ball, radius: 1.0}

      stats = benchmark("Conley Index - Saddle Point", fn ->
        FormalVerification.compute_conley_index(jacobian, neighborhood)
      end)

      assert stats.avg_us < 2000
    end

    test "benchmark: Conley index with exit set" do
      jacobian = [[-1.0, 0.5], [-0.5, -1.0]]
      neighborhood = %{type: :ball, radius: 1.0, exit_set: %{boundary: :sphere}}

      stats = benchmark("Conley Index - With Exit Set", fn ->
        FormalVerification.compute_conley_index(jacobian, neighborhood)
      end)

      assert stats.avg_us < 2000
    end
  end

  # ============================================================================
  # Integration Pipeline Benchmarks
  # ============================================================================

  describe "complete verification pipeline benchmarks" do
    test "benchmark: full Hopf analysis pipeline" do
      eigenvalues = [
        %{real: 0.0, imaginary: 1.0},
        %{real: 0.0, imaginary: -1.0}
      ]

      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Full Hopf Pipeline", fn ->
        # Verify bifurcation
        {:ok, _proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        # Compute normal form
        {:ok, _normal_form} = FormalVerification.compute_normal_form(jacobian, :hopf)

        # Compute topological degree
        {:ok, _degree} = FormalVerification.compute_topological_degree(
          jacobian, %{radius: 1.0}, method: :analytical
        )
      end)

      # Complete pipeline should be fast
      assert stats.avg_us < 5000
    end

    test "benchmark: saddle-node with stability analysis" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 0.0], [1.0, -1.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Saddle-Node + Stability Pipeline", fn ->
        # Verify bifurcation
        {:ok, _proof} = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

        # Compute normal form
        {:ok, _normal_form} = FormalVerification.compute_normal_form(jacobian, :saddle_node)

        # Compute stability region (low resolution)
        {:ok, _region} = FormalVerification.compute_stability_region(
          jacobian, %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}, resolution: 5
        )
      end)

      assert stats.avg_us < 10_000
    end

    test "benchmark: pitchfork with topological analysis" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 1.0], [-1.0, 0.0]]
      parameters = %{mu: 0.0}

      stats = benchmark("Pitchfork + Topological Pipeline", fn ->
        # Verify bifurcation
        {:ok, _proof} = FormalVerification.verify_pitchfork_bifurcation(eigenvalues, jacobian, parameters)

        # Compute normal form
        {:ok, _normal_form} = FormalVerification.compute_normal_form(jacobian, :pitchfork)

        # Compute Conley index
        {:ok, _index} = FormalVerification.compute_conley_index(jacobian, %{type: :ball, radius: 1.0})
      end)

      assert stats.avg_us < 5000
    end
  end

  # ============================================================================
  # Comparative Performance Benchmarks
  # ============================================================================

  describe "comparative performance benchmarks" do
    test "benchmark comparison: bifurcation types" do
      eigenvalues_hopf = [
        %{real: 0.0, imaginary: 1.0},
        %{real: 0.0, imaginary: -1.0}
      ]

      eigenvalues_other = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 1.0], [-1.0, 0.0]]
      parameters = %{mu: 0.0}

      hopf_stats = benchmark("Comparison - Hopf", fn ->
        FormalVerification.verify_hopf_bifurcation(eigenvalues_hopf, jacobian, parameters)
      end)

      sn_stats = benchmark("Comparison - Saddle-Node", fn ->
        FormalVerification.verify_saddle_node_bifurcation(eigenvalues_other, jacobian, parameters)
      end)

      pf_stats = benchmark("Comparison - Pitchfork", fn ->
        FormalVerification.verify_pitchfork_bifurcation(eigenvalues_other, jacobian, parameters)
      end)

      # All should be in similar performance range
      assert hopf_stats.avg_us < 2000
      assert sn_stats.avg_us < 2000
      assert pf_stats.avg_us < 2000

      IO.puts("\n=== Performance Comparison ===")
      IO.puts("Hopf:         #{Float.round(hopf_stats.avg_us / 1000, 3)} ms")
      IO.puts("Saddle-Node:  #{Float.round(sn_stats.avg_us / 1000, 3)} ms")
      IO.puts("Pitchfork:    #{Float.round(pf_stats.avg_us / 1000, 3)} ms")
    end

    test "benchmark comparison: topological methods" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      domain = %{radius: 1.0, sample_points: 50}
      neighborhood = %{type: :ball, radius: 1.0}

      analytical_stats = benchmark("Comparison - Analytical Degree", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :analytical)
      end)

      numerical_stats = benchmark("Comparison - Numerical Degree", fn ->
        FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)
      end)

      conley_stats = benchmark("Comparison - Conley Index", fn ->
        FormalVerification.compute_conley_index(jacobian, neighborhood)
      end)

      IO.puts("\n=== Topological Methods Comparison ===")
      IO.puts("Analytical:   #{Float.round(analytical_stats.avg_us / 1000, 3)} ms")
      IO.puts("Numerical:    #{Float.round(numerical_stats.avg_us / 1000, 3)} ms")
      IO.puts("Conley Index: #{Float.round(conley_stats.avg_us / 1000, 3)} ms")

      # Analytical should be fastest
      assert analytical_stats.avg_us < numerical_stats.avg_us
    end

    test "benchmark comparison: normal form orders" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]

      order3_stats = benchmark("Comparison - Normal Form Order 3", fn ->
        FormalVerification.compute_normal_form(jacobian, :hopf, order: 3)
      end)

      order5_stats = benchmark("Comparison - Normal Form Order 5", fn ->
        FormalVerification.compute_normal_form(jacobian, :hopf, order: 5)
      end)

      IO.puts("\n=== Normal Form Order Comparison ===")
      IO.puts("Order 3: #{Float.round(order3_stats.avg_us / 1000, 3)} ms")
      IO.puts("Order 5: #{Float.round(order5_stats.avg_us / 1000, 3)} ms")
      IO.puts("Overhead: #{Float.round((order5_stats.avg_us - order3_stats.avg_us) / 1000, 3)} ms")

      # Higher order slightly slower but not exponentially
      assert order5_stats.avg_us < order3_stats.avg_us * 2.0
    end
  end

  # ============================================================================
  # Scalability Benchmarks
  # ============================================================================

  describe "scalability benchmarks" do
    test "benchmark: stability region resolution scaling" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]
      parameter_ranges = %{p1: {-1.0, 1.0}, p2: {-1.0, 1.0}}

      resolutions = [5, 10, 20, 30]

      results =
        Enum.map(resolutions, fn res ->
          stats = benchmark("Stability Region - #{res}x#{res}", fn ->
            FormalVerification.compute_stability_region(jacobian, parameter_ranges, resolution: res)
          end)

          {res, stats.avg_us}
        end)

      IO.puts("\n=== Resolution Scaling ===")

      Enum.each(results, fn {res, time_us} ->
        IO.puts("#{res}x#{res}: #{Float.round(time_us / 1000, 3)} ms")
      end)

      # Should scale roughly quadratically (O(n^2))
      [{_r1, t1}, {_r2, t2}, {_r3, t3}, {_r4, t4}] = results

      # Each doubling should roughly quadruple time
      assert t2 / t1 > 2.0
      assert t3 / t2 > 2.0
    end

    test "benchmark: numerical degree sample scaling" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      sample_counts = [20, 50, 100, 200]

      results =
        Enum.map(sample_counts, fn samples ->
          domain = %{radius: 1.0, sample_points: samples}

          stats = benchmark("Numerical Degree - #{samples} samples", fn ->
            FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)
          end)

          {samples, stats.avg_us}
        end)

      IO.puts("\n=== Sample Count Scaling ===")

      Enum.each(results, fn {samples, time_us} ->
        IO.puts("#{samples} samples: #{Float.round(time_us / 1000, 3)} ms")
      end)

      # Should scale linearly (O(n))
      [{_s1, t1}, {_s2, t2}, {_s3, t3}, {_s4, t4}] = results

      # Roughly linear scaling
      assert t2 / t1 < 4.0
      assert t3 / t2 < 3.0
      assert t4 / t3 < 3.0
    end
  end
end
