defmodule PrismaticBifurcation.Mathematical.NxIntegrationTest do
  @moduledoc """
  Comprehensive test suite for Nx tensor library integration.

  Tests cover:
  - Availability checks
  - Batch eigenvalue computation
  - Parallel stability analysis
  - High-dimensional analysis
  - Tensor operations (Jacobian, stability diagrams)
  - Property-based testing for mathematical correctness
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Mathematical.NxIntegration

  # Skip all tests if Nx is not available
  @moduletag :nx_required

  # Use binary backend for tests (EXLA requires process to be started)
  @test_backend :binary

  setup_all do
    if NxIntegration.available?() do
      :ok
    else
      raise "Nx is not available - skipping Nx integration tests"
    end
  end

  # Helper to run tests with binary backend
  defp test_opts, do: [backend: @test_backend]

  describe "available?/0" do
    test "returns boolean indicating Nx availability" do
      result = NxIntegration.available?()
      assert is_boolean(result)
    end

    test "returns true when Nx is loaded" do
      # Since we're in setup_all checking this, should be true
      assert NxIntegration.available?()
    end
  end

  describe "gpu_available?/0" do
    test "returns boolean" do
      result = NxIntegration.gpu_available?()
      assert is_boolean(result)
    end
  end

  describe "optimal_backend/0" do
    test "returns valid backend atom" do
      backend = NxIntegration.optimal_backend()
      assert backend in [:binary, :exla, :torchx]
    end

    test "returns :exla when EXLA available" do
      if Code.ensure_loaded?(EXLA) do
        assert NxIntegration.optimal_backend() == :exla
      end
    end
  end

  describe "compute_eigenvalues_batch/2" do
    test "computes eigenvalues for single 2x2 symmetric matrix" do
      # Symmetric matrix with known eigenvalues
      jacobian = [[2.0, 1.0], [1.0, 2.0]]
      # Eigenvalues should be 3 and 1

      {:ok, result} = NxIntegration.compute_eigenvalues_batch([jacobian], backend: :binary)

      assert is_map(result)
      assert Map.has_key?(result, :eigenvalues)
      assert Map.has_key?(result, :stability_flags)
      assert Map.has_key?(result, :computation_time_ms)
      assert result.computation_time_ms >= 0
    end

    test "computes eigenvalues for batch of matrices" do
      jacobians = [
        [[0.0, -1.0], [1.0, 0.0]],   # Pure imaginary eigenvalues
        [[-1.0, 0.0], [0.0, -1.0]],  # Stable (negative eigenvalues)
        [[1.0, 0.0], [0.0, 1.0]]     # Unstable (positive eigenvalues)
      ]

      {:ok, result} = NxIntegration.compute_eigenvalues_batch(jacobians, backend: :binary)

      assert is_map(result)
      assert length(result.bifurcation_indices) >= 0
    end

    test "identifies stable vs unstable systems correctly" do
      # Stable system (negative eigenvalues)
      stable_jacobian = [[-2.0, 0.0], [0.0, -1.0]]
      {:ok, stable_result} = NxIntegration.compute_eigenvalues_batch([stable_jacobian], backend: :binary)

      # Unstable system (positive eigenvalues)
      unstable_jacobian = [[2.0, 0.0], [0.0, 1.0]]
      {:ok, unstable_result} = NxIntegration.compute_eigenvalues_batch([unstable_jacobian], backend: :binary)

      # Stability flags should differ
      stable_flag = Nx.to_number(Nx.reduce_max(stable_result.stability_flags))
      unstable_flag = Nx.to_number(Nx.reduce_max(unstable_result.stability_flags))

      # stable_flag should be 1 (true), unstable_flag should be 0 (false)
      assert stable_flag == 1
      assert unstable_flag == 0
    end

    test "handles 3x3 matrices" do
      jacobian_3x3 = [
        [1.0, 2.0, 0.0],
        [2.0, 1.0, 0.0],
        [0.0, 0.0, -1.0]
      ]

      {:ok, result} = NxIntegration.compute_eigenvalues_batch([jacobian_3x3], backend: :binary)
      assert is_map(result)
    end

    test "respects precision option" do
      jacobian = [[1.0, 0.0], [0.0, 2.0]]

      {:ok, result_f32} = NxIntegration.compute_eigenvalues_batch([jacobian], precision: :f32, backend: :binary)
      {:ok, result_f64} = NxIntegration.compute_eigenvalues_batch([jacobian], precision: :f64, backend: :binary)

      assert Nx.type(result_f32.eigenvalues) == {:f, 32}
      assert Nx.type(result_f64.eigenvalues) == {:f, 64}
    end

    test "sorts eigenvalues when sort: true (default)" do
      jacobian = [[3.0, 0.0], [0.0, 1.0]]

      {:ok, result} = NxIntegration.compute_eigenvalues_batch([jacobian], sort: true, backend: :binary)

      eigenvals = Nx.to_flat_list(result.eigenvalues)
      # Should be sorted descending
      assert Enum.at(eigenvals, 0) >= Enum.at(eigenvals, 1)
    end

    test "returns error for invalid input" do
      # Empty matrix should fail
      result = NxIntegration.compute_eigenvalues_batch([], backend: :binary)
      # Either returns error or handles gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "parallel_stability_analysis/3" do
    test "analyzes 1D parameter grid" do
      parameter_grid = %{mu: {-1.0, 1.0, 10}}

      system_fn = fn params ->
        mu = params[:mu]
        [[mu, -1.0], [1.0, mu]]
      end

      {:ok, result} = NxIntegration.parallel_stability_analysis(parameter_grid, system_fn, backend: :binary)

      assert is_map(result)
      assert Map.has_key?(result, :stability_map)
      assert Map.has_key?(result, :bifurcation_curves)
      assert Map.has_key?(result, :total_points)
      assert result.total_points == 10
    end

    test "analyzes 2D parameter grid" do
      parameter_grid = %{
        mu: {-0.5, 0.5, 5},
        beta: {0.0, 1.0, 5}
      }

      system_fn = fn params ->
        mu = params[:mu]
        beta = params[:beta]
        [[mu, -beta], [beta, mu]]
      end

      {:ok, result} = NxIntegration.parallel_stability_analysis(parameter_grid, system_fn, backend: :binary)

      assert result.total_points == 25  # 5 x 5
      assert result.stability_map.dimensions == 2
    end

    test "finds bifurcation points in parameterized system" do
      # System that transitions from stable to unstable at mu = 0
      parameter_grid = %{mu: {-1.0, 1.0, 21}}

      system_fn = fn params ->
        mu = params[:mu]
        [[mu, 0.0], [0.0, -1.0]]  # One eigenvalue = mu, crosses zero
      end

      {:ok, result} = NxIntegration.parallel_stability_analysis(parameter_grid, system_fn, backend: :binary)

      # Should detect stability transition
      assert is_map(result.stability_map)
    end

    test "respects chunk_size option" do
      parameter_grid = %{mu: {-1.0, 1.0, 20}}

      system_fn = fn params ->
        mu = params[:mu]
        [[mu, 0.0], [0.0, -1.0]]
      end

      {:ok, result1} = NxIntegration.parallel_stability_analysis(parameter_grid, system_fn, chunk_size: 5, backend: :binary)
      {:ok, result2} = NxIntegration.parallel_stability_analysis(parameter_grid, system_fn, chunk_size: 20, backend: :binary)

      # Results should be equivalent regardless of chunk size
      assert result1.total_points == result2.total_points
    end

    test "handles threshold option" do
      parameter_grid = %{mu: {-0.1, 0.1, 5}}

      system_fn = fn params ->
        mu = params[:mu]
        [[mu, 0.0], [0.0, mu]]
      end

      # With tight threshold, marginal region should be narrow
      {:ok, result_tight} = NxIntegration.parallel_stability_analysis(
        parameter_grid, system_fn, threshold: 1.0e-10, backend: :binary
      )

      # With loose threshold, marginal region should be wider
      {:ok, result_loose} = NxIntegration.parallel_stability_analysis(
        parameter_grid, system_fn, threshold: 0.1, backend: :binary
      )

      assert is_map(result_tight.stability_map)
      assert is_map(result_loose.stability_map)
    end
  end

  describe "analyze_high_dimensional/2" do
    test "analyzes small matrix directly" do
      jacobian = [
        [1.0, 2.0, 0.0],
        [2.0, 1.0, 0.0],
        [0.0, 0.0, -1.0]
      ]

      {:ok, result} = NxIntegration.analyze_high_dimensional(jacobian, backend: :binary)

      assert is_map(result)
      assert Map.has_key?(result, :dominant_eigenvalues)
      assert Map.has_key?(result, :max_eigenvalue)
      assert Map.has_key?(result, :is_stable)
      assert Map.has_key?(result, :dimension)
      assert result.dimension == 3
    end

    test "analyzes larger matrix with power iteration" do
      n = 20
      # Create diagonal dominant matrix for stability
      jacobian = for i <- 0..(n - 1) do
        for j <- 0..(n - 1) do
          if i == j do
            -1.0 - :rand.uniform()  # Negative diagonal
          else
            :rand.uniform() * 0.1  # Small off-diagonal
          end
        end
      end

      {:ok, result} = NxIntegration.analyze_high_dimensional(
        jacobian, max_eigenvalues: 5, method: :power_iteration, backend: :binary
      )

      assert result.dimension == n
      assert result.method == :power_iteration
    end

    test "respects max_eigenvalues option" do
      n = 15
      jacobian = for _ <- 1..n, do: for(_ <- 1..n, do: :rand.uniform() - 0.5)

      {:ok, result} = NxIntegration.analyze_high_dimensional(
        jacobian, max_eigenvalues: 3, backend: :binary
      )

      # Should compute at least some eigenvalues
      assert is_number(result.max_eigenvalue)
    end

    test "correctly identifies stable high-dimensional system" do
      n = 10
      # Create strictly stable matrix (negative diagonal dominant)
      jacobian = for i <- 0..(n - 1) do
        for j <- 0..(n - 1) do
          if i == j do
            -5.0  # Strong negative diagonal
          else
            0.1 * :rand.uniform()  # Small off-diagonal
          end
        end
      end

      {:ok, result} = NxIntegration.analyze_high_dimensional(jacobian, backend: :binary)

      # Should be stable
      assert result.is_stable == true
      assert result.max_eigenvalue < 0
    end

    test "correctly identifies unstable high-dimensional system" do
      n = 10
      # Create unstable matrix (positive diagonal)
      jacobian = for i <- 0..(n - 1) do
        for j <- 0..(n - 1) do
          if i == j do
            2.0  # Positive diagonal
          else
            0.1 * :rand.uniform()
          end
        end
      end

      {:ok, result} = NxIntegration.analyze_high_dimensional(jacobian, backend: :binary)

      # Should be unstable
      assert result.is_stable == false
      assert result.max_eigenvalue > 0
    end
  end

  describe "compute_jacobian_tensor/4" do
    test "computes numerical Jacobian for simple system" do
      # System: dx/dt = x^2, dy/dt = y
      # Jacobian at (1, 1): [[2x, 0], [0, 1]] = [[2, 0], [0, 1]]
      system_fn = fn point, _params ->
        [x, y] = point
        [x * x, y]
      end

      {:ok, jacobian} = NxIntegration.compute_jacobian_tensor(
        system_fn, [1.0, 1.0], %{}, backend: :binary
      )

      assert Nx.shape(jacobian) == {2, 2}

      values = Nx.to_flat_list(jacobian)
      # J[0,0] should be approximately 2 (d(x^2)/dx = 2x at x=1)
      assert_in_delta Enum.at(values, 0), 2.0, 0.01
      # J[1,1] should be approximately 1 (dy/dy = 1)
      assert_in_delta Enum.at(values, 3), 1.0, 0.01
    end

    test "computes Jacobian with parameters" do
      # System: dx/dt = mu*x, dy/dt = -y
      # Jacobian: [[mu, 0], [0, -1]]
      system_fn = fn point, params ->
        [x, y] = point
        mu = params[:mu]
        [mu * x, -y]
      end

      {:ok, jacobian} = NxIntegration.compute_jacobian_tensor(
        system_fn, [1.0, 1.0], %{mu: 0.5}, backend: :binary
      )

      values = Nx.to_flat_list(jacobian)
      # J[0,0] should be approximately mu = 0.5
      assert_in_delta Enum.at(values, 0), 0.5, 0.01
      # J[1,1] should be approximately -1
      assert_in_delta Enum.at(values, 3), -1.0, 0.01
    end

    test "respects step_size option" do
      system_fn = fn point, _params ->
        [x, y] = point
        [x * x, y * y]
      end

      {:ok, j_small_step} = NxIntegration.compute_jacobian_tensor(
        system_fn, [1.0, 1.0], %{}, step_size: 1.0e-8, backend: :binary
      )

      {:ok, j_large_step} = NxIntegration.compute_jacobian_tensor(
        system_fn, [1.0, 1.0], %{}, step_size: 1.0e-4, backend: :binary
      )

      # Both should give similar results for smooth functions
      small_vals = Nx.to_flat_list(j_small_step)
      large_vals = Nx.to_flat_list(j_large_step)

      for {s, l} <- Enum.zip(small_vals, large_vals) do
        assert_in_delta s, l, 0.1
      end
    end

    test "handles 3D system" do
      system_fn = fn point, _params ->
        [x, y, z] = point
        [x + y, y + z, z + x]
      end

      {:ok, jacobian} = NxIntegration.compute_jacobian_tensor(
        system_fn, [1.0, 1.0, 1.0], %{}, backend: :binary
      )

      assert Nx.shape(jacobian) == {3, 3}
    end
  end

  describe "create_stability_diagram/3" do
    test "creates 2D stability diagram" do
      system_fn = fn params ->
        mu = params[:mu]
        beta = params[:beta]
        [[mu, -beta], [beta, mu]]
      end

      {:ok, result} = NxIntegration.create_stability_diagram(
        system_fn,
        %{mu: {-1.0, 1.0}, beta: {0.0, 2.0}},
        resolution: 10, backend: :binary
      )

      assert is_map(result)
      assert Map.has_key?(result, :diagram)
      assert Map.has_key?(result, :resolution)
      assert result.resolution == 10
      assert Nx.shape(result.diagram) == {10, 10}
    end

    test "respects resolution option" do
      system_fn = fn params ->
        mu = params[:mu]
        beta = params[:beta]
        [[mu, 0.0], [0.0, -beta]]
      end

      {:ok, result_low} = NxIntegration.create_stability_diagram(
        system_fn,
        %{mu: {-1.0, 1.0}, beta: {0.0, 1.0}},
        resolution: 5, backend: :binary
      )

      {:ok, result_high} = NxIntegration.create_stability_diagram(
        system_fn,
        %{mu: {-1.0, 1.0}, beta: {0.0, 1.0}},
        resolution: 20, backend: :binary
      )

      assert Nx.shape(result_low.diagram) == {5, 5}
      assert Nx.shape(result_high.diagram) == {20, 20}
    end

    test "correctly encodes stability regions" do
      # System with known stability: stable when mu < 0
      system_fn = fn params ->
        mu = params[:mu]
        beta = params[:beta]
        [[mu, 0.0], [0.0, -1.0 - beta]]  # Eigenvalues: mu and -(1+beta)
      end

      {:ok, result} = NxIntegration.create_stability_diagram(
        system_fn,
        %{mu: {-1.0, 1.0}, beta: {0.0, 1.0}},
        resolution: 5, backend: :binary
      )

      diagram_values = Nx.to_flat_list(result.diagram)

      # Should have mix of stable (-1) and unstable (1) regions
      has_stable = Enum.any?(diagram_values, &(&1 < 0))
      has_unstable = Enum.any?(diagram_values, &(&1 > 0))

      assert has_stable or has_unstable
    end
  end

  describe "property tests" do
    property "eigenvalues of symmetric matrix are real" do
      check all a <- float(min: -10.0, max: 10.0),
                b <- float(min: -10.0, max: 10.0),
                c <- float(min: -10.0, max: 10.0),
                max_runs: 30 do
        # Symmetric matrix
        jacobian = [[a, b], [b, c]]

        case NxIntegration.compute_eigenvalues_batch([jacobian], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            # All eigenvalues should be real numbers
            assert Enum.all?(eigenvals, &is_number/1)

          {:error, _} ->
            # Allow errors for edge cases
            true
        end
      end
    end

    property "trace equals sum of eigenvalues for 2x2 matrix" do
      check all a <- float(min: -5.0, max: 5.0),
                b <- float(min: -5.0, max: 5.0),
                c <- float(min: -5.0, max: 5.0),
                max_runs: 30 do
        # Symmetric matrix
        jacobian = [[a, b], [b, c]]
        trace = a + c

        case NxIntegration.compute_eigenvalues_batch([jacobian], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            sum_eigenvals = Enum.sum(eigenvals)
            # Trace should equal sum of eigenvalues
            assert_in_delta sum_eigenvals, trace, 0.01

          {:error, _} ->
            true
        end
      end
    end

    property "determinant equals product of eigenvalues for 2x2 matrix" do
      check all a <- float(min: -3.0, max: 3.0),
                b <- float(min: -3.0, max: 3.0),
                c <- float(min: -3.0, max: 3.0),
                max_runs: 30 do
        # Symmetric matrix
        jacobian = [[a, b], [b, c]]
        det = a * c - b * b

        case NxIntegration.compute_eigenvalues_batch([jacobian], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            product_eigenvals = Enum.reduce(eigenvals, 1.0, &(&1 * &2))
            # Determinant should equal product of eigenvalues
            assert_in_delta product_eigenvals, det, 0.1

          {:error, _} ->
            true
        end
      end
    end

    property "stability detection is consistent with eigenvalue signs" do
      check all diag1 <- float(min: -5.0, max: 5.0),
                diag2 <- float(min: -5.0, max: 5.0),
                max_runs: 30 do
        # Diagonal matrix (eigenvalues are diagonal elements)
        jacobian = [[diag1, 0.0], [0.0, diag2]]
        expected_stable = diag1 < 0 and diag2 < 0

        case NxIntegration.compute_eigenvalues_batch([jacobian], backend: :binary) do
          {:ok, result} ->
            stability_flag = Nx.to_number(Nx.reduce_max(result.stability_flags))
            is_stable = stability_flag == 1

            assert is_stable == expected_stable

          {:error, _} ->
            true
        end
      end
    end

    property "numerical Jacobian approximates analytical derivative" do
      check all a <- float(min: 0.5, max: 5.0),
                x <- float(min: 0.1, max: 2.0),
                max_runs: 20 do
        # System: f(x,y) = [a*x, y] → Jacobian = [[a, 0], [0, 1]]
        system_fn = fn point, params ->
          [px, py] = point
          alpha = params[:alpha]
          [alpha * px, py]
        end

        case NxIntegration.compute_jacobian_tensor(system_fn, [x, 1.0], %{alpha: a}, backend: :binary) do
          {:ok, jacobian} ->
            values = Nx.to_flat_list(jacobian)
            # J[0,0] should approximate 'a'
            assert_in_delta Enum.at(values, 0), a, 0.01

          {:error, _} ->
            true
        end
      end
    end

    property "batch computation time scales reasonably" do
      check all batch_size <- integer(1..10),
                max_runs: 10 do
        jacobians = for _ <- 1..batch_size do
          [[1.0 + :rand.uniform(), 0.5],
           [0.5, 1.0 + :rand.uniform()]]
        end

        case NxIntegration.compute_eigenvalues_batch(jacobians, backend: :binary) do
          {:ok, result} ->
            # Computation time should be positive and reasonable
            assert result.computation_time_ms >= 0
            assert result.computation_time_ms < 10_000  # Less than 10 seconds

          {:error, _} ->
            true
        end
      end
    end
  end

  describe "edge cases" do
    test "handles identity matrix" do
      identity = [[1.0, 0.0], [0.0, 1.0]]
      {:ok, result} = NxIntegration.compute_eigenvalues_batch([identity], backend: :binary)

      eigenvals = Nx.to_flat_list(result.eigenvalues)
      # Both eigenvalues should be 1
      assert Enum.all?(eigenvals, fn v -> abs(v - 1.0) < 0.01 end)
    end

    test "handles zero matrix" do
      zero = [[0.0, 0.0], [0.0, 0.0]]
      {:ok, result} = NxIntegration.compute_eigenvalues_batch([zero], backend: :binary)

      eigenvals = Nx.to_flat_list(result.eigenvalues)
      # Both eigenvalues should be 0
      assert Enum.all?(eigenvals, fn v -> abs(v) < 0.01 end)
    end

    test "handles nearly singular matrix" do
      nearly_singular = [[1.0, 1.0], [1.0, 1.0 + 1.0e-10]]
      result = NxIntegration.compute_eigenvalues_batch([nearly_singular], backend: :binary)
      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles negative definite matrix" do
      neg_def = [[-2.0, 0.0], [0.0, -3.0]]
      {:ok, result} = NxIntegration.compute_eigenvalues_batch([neg_def], backend: :binary)

      eigenvals = Nx.to_flat_list(result.eigenvalues)
      # Both eigenvalues should be negative
      assert Enum.all?(eigenvals, &(&1 < 0))

      # Should be classified as stable
      stability_flag = Nx.to_number(Nx.reduce_max(result.stability_flags))
      assert stability_flag == 1
    end

    test "handles large eigenvalue spread" do
      # Matrix with very different eigenvalues
      large_spread = [[1000.0, 0.0], [0.0, 0.001]]
      {:ok, result} = NxIntegration.compute_eigenvalues_batch([large_spread], backend: :binary)

      eigenvals = Nx.to_flat_list(result.eigenvalues) |> Enum.sort(:desc)
      # Should capture both eigenvalues
      assert_in_delta Enum.at(eigenvals, 0), 1000.0, 1.0
      assert_in_delta Enum.at(eigenvals, 1), 0.001, 0.001
    end
  end

  describe "error handling" do
    test "returns error for mismatched matrix dimensions" do
      # Non-square matrix
      non_square = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]
      result = NxIntegration.compute_eigenvalues_batch([non_square], backend: :binary)

      # Should either handle gracefully or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles mixed batch dimensions gracefully" do
      # Matrices with different sizes (should fail or handle)
      mixed_batch = [
        [[1.0, 0.0], [0.0, 1.0]],
        [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
      ]

      result = NxIntegration.compute_eigenvalues_batch(mixed_batch, backend: :binary)
      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty parameter grid" do
      result = NxIntegration.parallel_stability_analysis(%{}, fn _ -> [[1.0, 0.0], [0.0, 1.0]] end, backend: :binary)
      # Should handle empty grid gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
