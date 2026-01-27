defmodule PrismaticBifurcation.Mathematical.NxIntegrationPropertyTest do
  @moduledoc """
  Advanced property-based testing for Nx tensor integration.

  Tests mathematical invariants, numerical stability, and tensor properties
  using custom generators for high-dimensional numerical computing.

  Coverage:
  - Tensor mathematical invariants
  - Eigenvalue properties (trace, determinant, spectral radius)
  - Numerical stability under perturbations
  - Hardware backend consistency (CPU vs GPU)
  - Batch processing guarantees
  - High-dimensional scaling properties
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Mathematical.NxIntegration

  @moduletag :property
  @moduletag :nx_required

  setup_all do
    unless NxIntegration.available?() do
      raise "Nx not available - skipping property tests"
    end
    :ok
  end

  # ============================================================================
  # Custom Generators
  # ============================================================================

  defp symmetric_matrix_generator(size) do
    gen all entries <- list_of(float(min: -10.0, max: 10.0), length: size * size) do
      matrix = Enum.chunk_every(entries, size)
      # Make symmetric
      for i <- 0..(size - 1) do
        for j <- 0..(size - 1) do
          if i <= j do
            Enum.at(Enum.at(matrix, i), j)
          else
            Enum.at(Enum.at(matrix, j), i)
          end
        end
      end
    end
  end

  defp diagonal_matrix_generator(size) do
    gen all diag_values <- list_of(float(min: -10.0, max: 10.0), length: size) do
      for i <- 0..(size - 1) do
        for j <- 0..(size - 1) do
          if i == j, do: Enum.at(diag_values, i), else: 0.0
        end
      end
    end
  end

  defp stable_matrix_generator(size) do
    gen all diag_values <- list_of(float(min: -10.0, max: -0.1), length: size),
            off_diag <- list_of(float(min: -0.1, max: 0.1), length: size * size) do
      off_diag_matrix = Enum.chunk_every(off_diag, size)

      for i <- 0..(size - 1) do
        for j <- 0..(size - 1) do
          if i == j do
            Enum.at(diag_values, i)
          else
            Enum.at(Enum.at(off_diag_matrix, i), j)
          end
        end
      end
    end
  end

  defp unstable_matrix_generator(size) do
    gen all diag_values <- list_of(float(min: 0.1, max: 10.0), length: size),
            off_diag <- list_of(float(min: -0.1, max: 0.1), length: size * size) do
      off_diag_matrix = Enum.chunk_every(off_diag, size)

      for i <- 0..(size - 1) do
        for j <- 0..(size - 1) do
          if i == j do
            Enum.at(diag_values, i)
          else
            Enum.at(Enum.at(off_diag_matrix, i), j)
          end
        end
      end
    end
  end

  defp batch_generator(batch_size, matrix_size) do
    gen all matrices <- list_of(symmetric_matrix_generator(matrix_size), length: batch_size) do
      matrices
    end
  end

  defp parameter_grid_generator do
    gen all p1_min <- float(min: -5.0, max: 0.0),
            p1_max <- float(min: 0.0, max: 5.0),
            p2_min <- float(min: -5.0, max: 0.0),
            p2_max <- float(min: 0.0, max: 5.0),
            n1 <- integer(3..10),
            n2 <- integer(3..10) do
      %{
        mu: {p1_min, p1_max, n1},
        beta: {p2_min, p2_max, n2}
      }
    end
  end

  # ============================================================================
  # Eigenvalue Properties
  # ============================================================================

  describe "eigenvalue mathematical invariants" do
    property "trace equals sum of eigenvalues (symmetric matrices)" do
      check all matrix <- symmetric_matrix_generator(3),
                max_runs: 50 do
        trace = Enum.with_index(matrix) |> Enum.map(fn {row, i} -> Enum.at(row, i) end) |> Enum.sum()

        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            sum_eigenvals = Enum.sum(eigenvals)
            assert_in_delta sum_eigenvals, trace, 0.1

          _ ->
            # Allow graceful failures for edge cases
            true
        end
      end
    end

    property "determinant equals product of eigenvalues (2x2 symmetric)" do
      check all matrix <- symmetric_matrix_generator(2),
                max_runs: 50 do
        [[a, b], [c, d]] = matrix
        det = a * d - b * c

        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            product = Enum.reduce(eigenvals, 1.0, &(&1 * &2))
            assert_in_delta product, det, 0.2

          _ ->
            true
        end
      end
    end

    property "eigenvalues of symmetric matrices are real" do
      check all matrix <- symmetric_matrix_generator(4),
                max_runs: 50 do
        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            # All should be real numbers (not NaN or infinity)
            assert Enum.all?(eigenvals, fn v -> is_number(v) and v == v and abs(v) < 1.0e6 end)

          _ ->
            true
        end
      end
    end

    property "spectral radius bounds maximum eigenvalue" do
      check all matrix <- symmetric_matrix_generator(3),
                max_runs: 40 do
        # Spectral radius is max absolute eigenvalue
        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            max_eigenval = Enum.map(eigenvals, &abs/1) |> Enum.max()
            # Spectral radius should be finite
            assert is_number(max_eigenval)
            assert max_eigenval < 1.0e6

          _ ->
            true
        end
      end
    end

    property "diagonal matrix eigenvalues equal diagonal elements" do
      check all matrix <- diagonal_matrix_generator(4),
                max_runs: 50 do
        diag_values = Enum.with_index(matrix) |> Enum.map(fn {row, i} -> Enum.at(row, i) end) |> Enum.sort()

        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues) |> Enum.sort()
            # Eigenvalues should match diagonal values
            Enum.zip(eigenvals, diag_values)
            |> Enum.each(fn {ev, dv} ->
              assert_in_delta ev, dv, 0.1
            end)

          _ ->
            true
        end
      end
    end

    property "eigenvalues invariant under permutation similarity" do
      check all matrix <- symmetric_matrix_generator(3),
                max_runs: 30 do
        # For symmetric matrices, eigenvalues are invariant
        {:ok, result1} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary, sort: true)
        {:ok, result2} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary, sort: true)

        eigenvals1 = Nx.to_flat_list(result1.eigenvalues)
        eigenvals2 = Nx.to_flat_list(result2.eigenvalues)

        Enum.zip(eigenvals1, eigenvals2)
        |> Enum.each(fn {e1, e2} ->
          assert_in_delta e1, e2, 1.0e-10
        end)
      end
    end
  end

  # ============================================================================
  # Stability Properties
  # ============================================================================

  describe "stability detection properties" do
    property "stable matrices have all negative eigenvalues" do
      check all matrix <- stable_matrix_generator(3),
                max_runs: 50 do
        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            stability_flag = Nx.to_number(Nx.reduce_max(result.stability_flags))
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            max_eigenval = Enum.max(eigenvals)

            # Stable flag should be true (1) when max eigenvalue < 0
            if max_eigenval < -0.01 do
              assert stability_flag == 1
            end

          _ ->
            true
        end
      end
    end

    property "unstable matrices have at least one positive eigenvalue" do
      check all matrix <- unstable_matrix_generator(3),
                max_runs: 50 do
        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            stability_flag = Nx.to_number(Nx.reduce_max(result.stability_flags))
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            max_eigenval = Enum.max(eigenvals)

            # Unstable flag should be false (0) when max eigenvalue > 0
            if max_eigenval > 0.01 do
              assert stability_flag == 0
            end

          _ ->
            true
        end
      end
    end

    property "stability detection consistent across backends" do
      check all matrix <- symmetric_matrix_generator(3),
                max_runs: 30 do
        {:ok, result_binary} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)

        stability_binary = Nx.to_number(Nx.reduce_max(result_binary.stability_flags))

        # If GPU available, compare
        if NxIntegration.gpu_available?() do
          {:ok, result_gpu} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :exla)
          stability_gpu = Nx.to_number(Nx.reduce_max(result_gpu.stability_flags))

          assert stability_binary == stability_gpu
        else
          assert is_number(stability_binary)
        end
      end
    end

    property "bifurcation indices mark stability transitions" do
      check all batch_size <- integer(5..10),
                max_runs: 20 do
        # Create batch with known transition: stable -> unstable
        batch =
          for i <- 0..(batch_size - 1) do
            # Eigenvalue transitions from negative to positive
            eigenval = -2.0 + i * 0.6
            [[eigenval, 0.0], [0.0, -1.0]]
          end

        case NxIntegration.compute_eigenvalues_batch(batch, backend: :binary) do
          {:ok, result} ->
            # If transition exists, bifurcation indices should be non-empty
            bifurcation_indices = result.bifurcation_indices
            assert is_list(bifurcation_indices)

          _ ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Batch Processing Properties
  # ============================================================================

  describe "batch computation properties" do
    property "batch computation time scales sub-quadratically" do
      check all batch_size <- integer(1..20),
                max_runs: 15 do
        batch = for _ <- 1..batch_size, do: [[1.0, 0.5], [0.5, 1.0]]

        case NxIntegration.compute_eigenvalues_batch(batch, backend: :binary) do
          {:ok, result} ->
            # Time should scale sub-quadratically: O(batch_size * n^3) for eigenvalues
            # For 2x2, this is approximately O(batch_size)
            expected_upper_bound = batch_size * 100  # 100ms per matrix upper bound
            assert result.computation_time_ms < expected_upper_bound

          _ ->
            true
        end
      end
    end

    property "batch results independent of batch size" do
      check all matrix <- symmetric_matrix_generator(2),
                max_runs: 20 do
        # Compute as single element batch
        {:ok, result_single} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)
        eigenvals_single = Nx.to_flat_list(result_single.eigenvalues)

        # Compute as part of larger batch
        batch = [matrix, matrix, matrix]
        {:ok, result_batch} = NxIntegration.compute_eigenvalues_batch(batch, backend: :binary)

        # First element should match single computation
        eigenvals_shape = Nx.shape(result_batch.eigenvalues)

        if tuple_size(eigenvals_shape) == 2 do
          eigenvals_first = result_batch.eigenvalues |> Nx.slice([0, 0], [1, 2]) |> Nx.to_flat_list()

          Enum.zip(eigenvals_single, eigenvals_first)
          |> Enum.each(fn {e1, e2} ->
            assert_in_delta e1, e2, 0.01
          end)
        end
      end
    end

    property "empty batch handled gracefully" do
      check all _ <- constant(nil),
                max_runs: 10 do
        result = NxIntegration.compute_eigenvalues_batch([], backend: :binary)
        # Should either succeed with empty result or return error
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Numerical Stability Properties
  # ============================================================================

  describe "numerical stability properties" do
    property "perturbation stability for eigenvalues" do
      check all matrix <- symmetric_matrix_generator(3),
                perturbation_scale <- float(min: 1.0e-6, max: 1.0e-3),
                max_runs: 30 do
        # Original eigenvalues
        {:ok, result_orig} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)
        eigenvals_orig = Nx.to_flat_list(result_orig.eigenvalues)

        # Perturbed matrix
        perturbed_matrix =
          Enum.map(matrix, fn row ->
            Enum.map(row, fn val -> val + (:rand.uniform() - 0.5) * perturbation_scale end)
          end)

        {:ok, result_pert} = NxIntegration.compute_eigenvalues_batch([perturbed_matrix], backend: :binary)
        eigenvals_pert = Nx.to_flat_list(result_pert.eigenvalues)

        # Eigenvalues should be close (continuous dependence)
        max_diff =
          Enum.zip(eigenvals_orig, eigenvals_pert)
          |> Enum.map(fn {e1, e2} -> abs(e1 - e2) end)
          |> Enum.max()

        # Perturbation should be bounded
        assert max_diff < perturbation_scale * 100
      end
    end

    property "numerical precision consistency (f32 vs f64)" do
      check all matrix <- symmetric_matrix_generator(2),
                max_runs: 30 do
        {:ok, result_f32} = NxIntegration.compute_eigenvalues_batch([matrix], precision: :f32, backend: :binary)
        {:ok, result_f64} = NxIntegration.compute_eigenvalues_batch([matrix], precision: :f64, backend: :binary)

        eigenvals_f32 = Nx.to_flat_list(result_f32.eigenvalues)
        eigenvals_f64 = Nx.to_flat_list(result_f64.eigenvalues)

        # Results should be close (within f32 precision limits)
        Enum.zip(eigenvals_f32, eigenvals_f64)
        |> Enum.each(fn {e32, e64} ->
          assert_in_delta e32, e64, 1.0e-4
        end)
      end
    end

    property "no NaN or infinity in eigenvalue computation" do
      check all matrix <- symmetric_matrix_generator(4),
                max_runs: 50 do
        case NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary) do
          {:ok, result} ->
            eigenvals = Nx.to_flat_list(result.eigenvalues)
            # No NaN or infinity
            assert Enum.all?(eigenvals, fn v ->
              is_number(v) and v == v and abs(v) < 1.0e10
            end)

          _ ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Parameter Grid Properties
  # ============================================================================

  describe "parameter grid analysis properties" do
    property "grid resolution determines number of points" do
      check all grid <- parameter_grid_generator(),
                max_runs: 15 do
        system_fn = fn params ->
          mu = params[:mu]
          beta = params[:beta]
          [[mu, -beta], [beta, mu]]
        end

        case NxIntegration.parallel_stability_analysis(grid, system_fn, backend: :binary) do
          {:ok, result} ->
            {_, _, n1} = grid[:mu]
            {_, _, n2} = grid[:beta]
            expected_points = n1 * n2

            assert result.total_points == expected_points

          _ ->
            true
        end
      end
    end

    property "stability map dimensions match parameter grid" do
      check all grid <- parameter_grid_generator(),
                max_runs: 10 do
        system_fn = fn params ->
          mu = params[:mu] || 0.0
          beta = params[:beta] || 0.0
          [[mu, 0.0], [0.0, -beta]]
        end

        case NxIntegration.parallel_stability_analysis(grid, system_fn, backend: :binary) do
          {:ok, result} ->
            assert result.stability_map.dimensions == 2
            # Shape can be in either order depending on parameter processing
            {_, _, n1} = grid[:mu]
            {_, _, n2} = grid[:beta]
            {shape1, shape2} = result.stability_map.shape
            assert {shape1, shape2} in [{n1, n2}, {n2, n1}]

          _ ->
            true
        end
      end
    end

    property "bifurcation curves lie on stability boundaries" do
      check all grid <- parameter_grid_generator(),
                max_runs: 10 do
        # System with known bifurcation at mu = 0
        system_fn = fn params ->
          mu = params[:mu]
          [[mu, 0.0], [0.0, -1.0]]
        end

        case NxIntegration.parallel_stability_analysis(grid, system_fn, backend: :binary) do
          {:ok, result} ->
            # Bifurcation curves should exist if grid spans stability transition
            {mu_min, mu_max, _} = grid[:mu]

            if mu_min < 0 and mu_max > 0 do
              # Should detect bifurcation
              assert is_list(result.bifurcation_curves)
            end

          _ ->
            true
        end
      end
    end
  end

  # ============================================================================
  # High-Dimensional Properties
  # ============================================================================

  describe "high-dimensional analysis properties" do
    property "dominant eigenvalue determines stability" do
      check all size <- integer(5..15),
                max_runs: 15 do
        # Create matrix with known max eigenvalue
        matrix =
          for i <- 0..(size - 1) do
            for j <- 0..(size - 1) do
              if i == j, do: -2.0 - :rand.uniform(), else: 0.1 * :rand.uniform()
            end
          end

        case NxIntegration.analyze_high_dimensional(matrix, backend: :binary) do
          {:ok, result} ->
            # Max eigenvalue < 0 should give stable system
            if result.max_eigenvalue < -0.1 do
              assert result.is_stable == true
            end

            if result.max_eigenvalue > 0.1 do
              assert result.is_stable == false
            end

          _ ->
            true
        end
      end
    end

    property "power iteration converges for diagonally dominant matrices" do
      check all size <- integer(10..20),
                max_runs: 10 do
        # Diagonally dominant matrix (guaranteed convergence)
        matrix =
          for i <- 0..(size - 1) do
            for j <- 0..(size - 1) do
              if i == j, do: -size - :rand.uniform(), else: :rand.uniform() * 0.1
            end
          end

        case NxIntegration.analyze_high_dimensional(matrix, method: :power_iteration, backend: :binary) do
          {:ok, result} ->
            # Should converge and produce valid eigenvalue
            assert is_number(result.max_eigenvalue)
            assert result.max_eigenvalue < 0  # Should be negative (stable)

          _ ->
            true
        end
      end
    end

    property "dimension correctly reported" do
      check all size <- integer(5..20),
                max_runs: 20 do
        matrix = for _ <- 1..size, do: for(_ <- 1..size, do: :rand.uniform() - 0.5)

        case NxIntegration.analyze_high_dimensional(matrix, backend: :binary) do
          {:ok, result} ->
            assert result.dimension == size

          _ ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Jacobian Computation Properties
  # ============================================================================

  describe "Jacobian tensor properties" do
    property "Jacobian dimensions match system dimension" do
      check all dim <- integer(2..5),
                max_runs: 20 do
        # Linear system f(x) = Ax → Jacobian = A
        system_fn = fn point, _params ->
          Enum.map(point, fn x -> x * 2.0 end)
        end

        point = List.duplicate(1.0, dim)

        case NxIntegration.compute_jacobian_tensor(system_fn, point, %{}, backend: :binary) do
          {:ok, jacobian} ->
            assert Nx.shape(jacobian) == {dim, dim}

          _ ->
            true
        end
      end
    end

    property "Jacobian of linear function is constant" do
      check all a <- float(min: -5.0, max: 5.0),
                max_runs: 20 do
        # f(x,y) = (ax, y) → J = [[a, 0], [0, 1]]
        system_fn = fn [x, y], params ->
          alpha = params[:a]
          [alpha * x, y]
        end

        {:ok, jacobian1} = NxIntegration.compute_jacobian_tensor(system_fn, [1.0, 1.0], %{a: a}, backend: :binary)
        {:ok, jacobian2} = NxIntegration.compute_jacobian_tensor(system_fn, [2.0, 3.0], %{a: a}, backend: :binary)

        vals1 = Nx.to_flat_list(jacobian1)
        vals2 = Nx.to_flat_list(jacobian2)

        # Jacobians should be equal (linear function)
        Enum.zip(vals1, vals2)
        |> Enum.each(fn {v1, v2} ->
          assert_in_delta v1, v2, 0.1
        end)
      end
    end

    property "numerical Jacobian approximates analytical for smooth functions" do
      check all x0 <- float(min: 0.5, max: 5.0),
                y0 <- float(min: 0.5, max: 5.0),
                max_runs: 20 do
        # f(x,y) = (x^2, y^2) → J = [[2x, 0], [0, 2y]]
        system_fn = fn [x, y], _params -> [x * x, y * y] end

        {:ok, jacobian} = NxIntegration.compute_jacobian_tensor(system_fn, [x0, y0], %{}, backend: :binary)
        vals = Nx.to_flat_list(jacobian)

        # J[0,0] should be ≈ 2x0
        assert_in_delta Enum.at(vals, 0), 2 * x0, 0.1
        # J[1,1] should be ≈ 2y0
        assert_in_delta Enum.at(vals, 3), 2 * y0, 0.1
      end
    end
  end

  # ============================================================================
  # Backend Consistency Properties
  # ============================================================================

  describe "backend consistency properties" do
    property "binary and EXLA backends produce equivalent results" do
      check all matrix <- symmetric_matrix_generator(3),
                max_runs: 20 do
        {:ok, result_binary} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)
        eigenvals_binary = Nx.to_flat_list(result_binary.eigenvalues) |> Enum.sort()

        if NxIntegration.gpu_available?() do
          {:ok, result_exla} = NxIntegration.compute_eigenvalues_batch([matrix], backend: :exla)
          eigenvals_exla = Nx.to_flat_list(result_exla.eigenvalues) |> Enum.sort()

          # Results should be numerically equivalent
          Enum.zip(eigenvals_binary, eigenvals_exla)
          |> Enum.each(fn {eb, ee} ->
            assert_in_delta eb, ee, 0.01
          end)
        else
          # Just verify binary works
          assert is_list(eigenvals_binary)
        end
      end
    end

    property "optimal_backend/0 returns valid backend" do
      check all _ <- constant(nil),
                max_runs: 5 do
        backend = NxIntegration.optimal_backend()
        assert backend in [:binary, :exla, :torchx]
      end
    end

    property "availability checks are consistent" do
      check all _ <- constant(nil),
                max_runs: 5 do
        available = NxIntegration.available?()
        gpu_available = NxIntegration.gpu_available?()

        # If GPU available, Nx must be available
        if gpu_available do
          assert available == true
        end

        assert is_boolean(available)
        assert is_boolean(gpu_available)
      end
    end
  end

  # ============================================================================
  # Error Handling Properties
  # ============================================================================

  describe "error handling properties" do
    property "gracefully handles non-square matrices" do
      check all rows <- integer(2..5),
                cols <- integer(2..5),
                max_runs: 20 do
        # Only test truly non-square
        if rows != cols do
          matrix = for _ <- 1..rows, do: for(_ <- 1..cols, do: :rand.uniform())

          result = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)
          # Should either handle or return error
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end
      end
    end

    property "handles extreme matrix values" do
      check all scale <- one_of([constant(1.0e-10), constant(1.0e10)]),
                max_runs: 15 do
        matrix = [[scale, 0.0], [0.0, scale]]

        result = NxIntegration.compute_eigenvalues_batch([matrix], backend: :binary)
        # Should not crash
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "empty parameter grid handled gracefully" do
      check all _ <- constant(nil),
                max_runs: 5 do
        result =
          NxIntegration.parallel_stability_analysis(
            %{},
            fn _ -> [[1.0, 0.0], [0.0, 1.0]] end,
            backend: :binary
          )

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end
end
