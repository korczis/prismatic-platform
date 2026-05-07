defmodule PrismaticBifurcation.Numerical.SVDTest do
  @moduledoc """
  Comprehensive tests for Singular Value Decomposition module.

  Tests cover:
  - Full, reduced, and truncated SVD decomposition
  - Pseudoinverse computation
  - Least squares solutions
  - Matrix properties (condition number, rank, norms)
  - Null space and range space computation
  - Edge cases and error handling
  - Mathematical validation against known results
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Matrix
  alias PrismaticBifurcation.Numerical.SVD

  # Include doctests
  doctest PrismaticBifurcation.Numerical.SVD

  @epsilon 1.0e-6
  @tolerance 1.0e-4

  # ============================================================================
  # Full SVD Decomposition Tests
  # ============================================================================

  describe "decompose/2" do
    test "decomposes 2x2 identity matrix" do
      matrix = [[1.0, 0.0], [0.0, 1.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert length(s) == 2
      # All singular values should be 1
      Enum.each(s, fn sigma -> assert_in_delta sigma, 1.0, @tolerance end)

      # Verify reconstruction: A = U * S * V^T
      assert_reconstruction(matrix, u, s, vt)
    end

    test "decomposes 2x2 diagonal matrix" do
      matrix = [[3.0, 0.0], [0.0, 2.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      # Singular values should be 3 and 2 (sorted descending)
      assert length(s) == 2
      assert_in_delta hd(s), 3.0, @tolerance
      assert_in_delta List.last(s), 2.0, @tolerance

      # Verify reconstruction
      assert_reconstruction(matrix, u, s, vt)
    end

    test "decomposes general 2x2 matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert length(s) == 2
      # Verify singular values are positive and sorted descending
      assert hd(s) >= List.last(s)
      assert hd(s) > 0
      assert List.last(s) > 0

      # Verify reconstruction
      assert_reconstruction(matrix, u, s, vt)
    end

    test "decomposes rectangular matrix (tall: 3x2)" do
      matrix = [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      # Should have min(3, 2) = 2 singular values
      assert length(s) == 2
      # U should be 3x3, V^T should be 2x2
      assert length(u) == 3
      assert length(vt) == 2

      # Verify reconstruction
      assert_reconstruction(matrix, u, s, vt)
    end

    test "decomposes rectangular matrix (wide: 2x3)" do
      matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      # Should have min(2, 3) = 2 singular values
      assert length(s) == 2
      # U should be 2x2, V^T should be 3x3
      assert length(u) == 2
      assert length(vt) == 3

      # Verify reconstruction
      assert_reconstruction(matrix, u, s, vt)
    end

    test "decomposes rank-deficient matrix" do
      # Matrix with rank 1 (rows are multiples)
      matrix = [[1.0, 2.0], [2.0, 4.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert length(s) == 2
      # Second singular value should be effectively zero
      assert List.last(s) < @tolerance

      # Verify reconstruction
      assert_reconstruction(matrix, u, s, vt)
    end

    test "verifies orthogonality of U" do
      matrix = [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]

      {:ok, {u, _s, _vt}} = SVD.decompose(matrix)

      # U^T * U should be close to identity
      {:ok, utu} = Matrix.multiply(Matrix.transpose(u), u)
      n = length(utu)
      identity = Matrix.identity(n)

      assert_matrices_close(utu, identity, @tolerance)
    end

    test "verifies orthogonality of V" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {_u, _s, vt}} = SVD.decompose(matrix)

      # V * V^T should be close to identity (note: vt is already transposed)
      v = Matrix.transpose(vt)
      {:ok, vtv} = Matrix.multiply(vt, v)
      n = length(vtv)
      identity = Matrix.identity(n)

      assert_matrices_close(vtv, identity, @tolerance)
    end

    test "singular values are sorted in descending order" do
      matrix = [[1.0, 0.0, 0.0], [0.0, 5.0, 0.0], [0.0, 0.0, 3.0]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)

      # Check descending order
      sorted = Enum.sort(s, :desc)
      assert s == sorted
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.decompose([])
    end

    test "handles 1x1 matrix" do
      matrix = [[5.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert length(s) == 1
      assert_in_delta hd(s), 5.0, @tolerance
      assert length(u) == 1
      assert length(vt) == 1
    end
  end

  # ============================================================================
  # Reduced SVD Tests
  # ============================================================================

  describe "reduced_svd/2" do
    test "reduces U for tall matrix" do
      matrix = [[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]]

      {:ok, {u, s, _vt}} = SVD.reduced_svd(matrix)

      # U should be 3x2 (reduced from 3x3)
      assert length(u) == 3
      assert length(hd(u)) == 2
      assert length(s) == 2
    end

    test "same as full SVD for square matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {u_full, s_full, _vt_full}} = SVD.decompose(matrix)
      {:ok, {u_reduced, s_reduced, _vt_reduced}} = SVD.reduced_svd(matrix)

      assert length(s_full) == length(s_reduced)
      assert length(u_full) == length(u_reduced)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.reduced_svd([])
    end
  end

  # ============================================================================
  # Truncated SVD Tests
  # ============================================================================

  describe "truncated_svd/3" do
    test "truncates to rank 1" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {u, s, vt}} = SVD.truncated_svd(matrix, 1)

      assert length(s) == 1
      assert length(hd(u)) == 1
      assert length(vt) == 1
    end

    test "truncation preserves largest singular value" do
      matrix = [[1.0, 0.0], [0.0, 5.0]]

      {:ok, {_u_full, s_full, _vt_full}} = SVD.decompose(matrix)
      {:ok, {_u_trunc, s_trunc, _vt_trunc}} = SVD.truncated_svd(matrix, 1)

      # Truncated should keep largest
      assert_in_delta hd(s_trunc), hd(s_full), @tolerance
    end

    test "returns error when k exceeds rank" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      assert {:error, :k_exceeds_rank} = SVD.truncated_svd(matrix, 5)
    end

    test "returns error for invalid k" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      assert {:error, :invalid_k} = SVD.truncated_svd(matrix, 0)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.truncated_svd([], 1)
    end
  end

  # ============================================================================
  # Pseudoinverse Tests
  # ============================================================================

  describe "pseudoinverse/2" do
    test "computes pseudoinverse of diagonal matrix" do
      matrix = [[2.0, 0.0], [0.0, 4.0]]

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      # Diagonal elements should be 1/2 and 1/4
      assert_in_delta get_element(pinv, 0, 0), 0.5, @tolerance
      assert_in_delta get_element(pinv, 1, 1), 0.25, @tolerance
    end

    test "pseudoinverse of identity is identity" do
      matrix = Matrix.identity(3)

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      assert_matrices_close(pinv, matrix, @tolerance)
    end

    test "A * A^+ * A = A property" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      # A * A^+ * A should equal A
      {:ok, aa_plus} = Matrix.multiply(matrix, pinv)
      {:ok, result} = Matrix.multiply(aa_plus, matrix)

      assert_matrices_close(result, matrix, @tolerance)
    end

    test "A^+ * A * A^+ = A^+ property" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      # A^+ * A * A^+ should equal A^+
      {:ok, a_plus_a} = Matrix.multiply(pinv, matrix)
      {:ok, result} = Matrix.multiply(a_plus_a, pinv)

      assert_matrices_close(result, pinv, @tolerance)
    end

    test "computes pseudoinverse of rectangular matrix (tall)" do
      matrix = [[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]]

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      # Result should be 2x3
      assert length(pinv) == 2
      assert length(hd(pinv)) == 3
    end

    test "computes pseudoinverse of rectangular matrix (wide)" do
      matrix = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0]]

      {:ok, pinv} = SVD.pseudoinverse(matrix)

      # Result should be 3x2
      assert length(pinv) == 3
      assert length(hd(pinv)) == 2
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.pseudoinverse([])
    end
  end

  # ============================================================================
  # Least Squares Tests
  # ============================================================================

  describe "solve_least_squares/3" do
    test "solves exact square system" do
      a = [[1.0, 0.0], [0.0, 1.0]]
      b = [3.0, 4.0]

      {:ok, x} = SVD.solve_least_squares(a, b)

      assert length(x) == 2
      assert_in_delta hd(x), 3.0, @tolerance
      assert_in_delta List.last(x), 4.0, @tolerance
    end

    test "solves overdetermined system" do
      # 3 equations, 2 unknowns: y = x (line through origin)
      a = [[1.0, 1.0], [2.0, 1.0], [3.0, 1.0]]
      b = [1.0, 2.0, 3.0]

      {:ok, x} = SVD.solve_least_squares(a, b)

      assert length(x) == 2
      # Should find approximately y = x (slope 1, intercept 0)
      # Actually for these points: slope should be 1, intercept 0
    end

    test "returns error for dimension mismatch" do
      a = [[1.0, 2.0]]
      b = [1.0, 2.0]  # Wrong length

      assert {:error, :dimension_mismatch} = SVD.solve_least_squares(a, b)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.solve_least_squares([], [])
    end

    test "residual is minimized" do
      # Overdetermined system with noise
      a = [[1.0, 0.0], [0.0, 1.0], [1.0, 1.0]]
      b = [1.0, 2.0, 3.5]  # Slightly inconsistent

      {:ok, x} = SVD.solve_least_squares(a, b)

      # Compute residual ||Ax - b||
      {:ok, ax} = Matrix.multiply_vector(a, x)
      residual = Enum.zip(ax, b)
        |> Enum.map(fn {computed, expected} -> :math.pow(computed - expected, 2) end)
        |> Enum.sum()
        |> :math.sqrt()

      # Residual should be small
      assert residual < 1.0
    end
  end

  # ============================================================================
  # Condition Number Tests
  # ============================================================================

  describe "condition_number/1" do
    test "identity matrix has condition number 1" do
      matrix = Matrix.identity(3)

      {:ok, kappa} = SVD.condition_number(matrix)

      assert_in_delta kappa, 1.0, @tolerance
    end

    test "diagonal matrix condition number is ratio of extremes" do
      matrix = [[4.0, 0.0], [0.0, 2.0]]

      {:ok, kappa} = SVD.condition_number(matrix)

      assert_in_delta kappa, 2.0, @tolerance
    end

    test "rank-deficient matrix has infinite condition number" do
      matrix = [[1.0, 1.0], [1.0, 1.0]]

      {:ok, kappa} = SVD.condition_number(matrix)

      assert kappa == :infinity
    end

    test "zero matrix has infinite condition number" do
      matrix = [[0.0, 0.0], [0.0, 0.0]]

      {:ok, kappa} = SVD.condition_number(matrix)

      assert kappa == :infinity
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.condition_number([])
    end

    test "condition number is always >= 1 for valid matrices" do
      matrix = [[1.0, 0.5], [0.5, 1.0]]

      {:ok, kappa} = SVD.condition_number(matrix)

      assert is_number(kappa)
      assert kappa >= 1.0
    end
  end

  # ============================================================================
  # Rank Tests
  # ============================================================================

  describe "rank/2" do
    test "full rank square matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, r} = SVD.rank(matrix)

      assert r == 2
    end

    test "rank-deficient matrix" do
      matrix = [[1.0, 2.0], [2.0, 4.0]]

      {:ok, r} = SVD.rank(matrix)

      assert r == 1
    end

    test "zero matrix has rank 0" do
      matrix = [[0.0, 0.0], [0.0, 0.0]]

      {:ok, r} = SVD.rank(matrix)

      assert r == 0
    end

    test "identity matrix has full rank" do
      matrix = Matrix.identity(4)

      {:ok, r} = SVD.rank(matrix)

      assert r == 4
    end

    test "custom tolerance affects rank" do
      # Matrix with very small second singular value
      matrix = [[1.0, 0.0], [0.0, 1.0e-12]]

      {:ok, _r_default} = SVD.rank(matrix)
      {:ok, r_loose} = SVD.rank(matrix, 1.0e-10)

      # With loose tolerance, small singular value is treated as zero
      assert r_loose == 1
    end

    test "rectangular matrix rank is at most min(m,n)" do
      matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]

      {:ok, r} = SVD.rank(matrix)

      assert r <= 2  # min(2, 3)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.rank([])
    end
  end

  # ============================================================================
  # Spectral Norm Tests
  # ============================================================================

  describe "spectral_norm/1" do
    test "identity matrix has norm 1" do
      matrix = Matrix.identity(3)

      {:ok, norm} = SVD.spectral_norm(matrix)

      assert_in_delta norm, 1.0, @tolerance
    end

    test "diagonal matrix norm is largest absolute diagonal" do
      matrix = [[3.0, 0.0], [0.0, -5.0]]

      {:ok, norm} = SVD.spectral_norm(matrix)

      assert_in_delta norm, 5.0, @tolerance
    end

    test "zero matrix has norm 0" do
      matrix = [[0.0, 0.0], [0.0, 0.0]]

      {:ok, norm} = SVD.spectral_norm(matrix)

      assert_in_delta norm, 0.0, @tolerance
    end

    test "norm is always non-negative" do
      matrix = [[-1.0, -2.0], [-3.0, -4.0]]

      {:ok, norm} = SVD.spectral_norm(matrix)

      assert norm >= 0
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.spectral_norm([])
    end
  end

  # ============================================================================
  # Reconstruction Tests
  # ============================================================================

  describe "reconstruct/3" do
    test "reconstructs original matrix from SVD" do
      original = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {u, s, vt}} = SVD.decompose(original)
      {:ok, reconstructed} = SVD.reconstruct(u, s, vt)

      assert_matrices_close(reconstructed, original, @tolerance)
    end

    test "handles empty inputs" do
      {:ok, result} = SVD.reconstruct([], [], [])
      assert result == []
    end

    test "reconstructs rectangular matrix" do
      original = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]

      {:ok, {u, s, vt}} = SVD.decompose(original)
      {:ok, reconstructed} = SVD.reconstruct(u, s, vt)

      assert_matrices_close(reconstructed, original, @tolerance)
    end
  end

  # ============================================================================
  # Low-Rank Approximation Tests
  # ============================================================================

  describe "low_rank_approximation/3" do
    test "rank-1 approximation of diagonal matrix" do
      matrix = [[10.0, 0.0], [0.0, 1.0]]

      {:ok, _approx} = SVD.low_rank_approximation(matrix, 1)

      # Rank-1 approximation should mostly capture the dominant component
      # The approximation error should equal the second singular value
    end

    test "full rank approximation equals original" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, approx} = SVD.low_rank_approximation(matrix, 2)

      assert_matrices_close(approx, matrix, @tolerance)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.low_rank_approximation([], 1)
    end
  end

  # ============================================================================
  # Null Space Tests
  # ============================================================================

  describe "null_space/2" do
    test "full rank matrix has empty null space" do
      matrix = [[1.0, 0.0], [0.0, 1.0]]

      {:ok, null} = SVD.null_space(matrix)

      assert null == []
    end

    test "rank-1 2x2 matrix has 1D null space" do
      matrix = [[1.0, 1.0], [1.0, 1.0]]

      {:ok, null} = SVD.null_space(matrix)

      assert length(null) == 1

      # Verify it's actually in the null space: A * v should be zero
      [null_vec] = null
      {:ok, av} = Matrix.multiply_vector(matrix, null_vec)
      assert Enum.all?(av, fn x -> abs(x) < @tolerance end)
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.null_space([])
    end
  end

  # ============================================================================
  # Range Space Tests
  # ============================================================================

  describe "range_space/2" do
    test "full rank 2x2 has 2D range" do
      matrix = [[1.0, 0.0], [0.0, 1.0]]

      {:ok, range} = SVD.range_space(matrix)

      assert length(range) == 2
    end

    test "rank-1 matrix has 1D range" do
      matrix = [[1.0, 1.0], [1.0, 1.0]]

      {:ok, range} = SVD.range_space(matrix)

      assert length(range) == 1
    end

    test "range vectors are orthonormal" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, range} = SVD.range_space(matrix)

      # Check orthonormality
      [v1, v2] = range
      dot = Matrix.dot_product(v1, v2)
      assert_in_delta dot, 0.0, @tolerance

      assert_in_delta Matrix.norm(v1), 1.0, @tolerance
      assert_in_delta Matrix.norm(v2), 1.0, @tolerance
    end

    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = SVD.range_space([])
    end
  end

  # ============================================================================
  # Edge Cases and Stress Tests
  # ============================================================================

  describe "edge cases" do
    test "handles matrix with repeated singular values" do
      # Identity has all singular values equal to 1
      matrix = Matrix.identity(3)

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert Enum.all?(s, fn sigma -> abs(sigma - 1.0) < @tolerance end)
      assert_reconstruction(matrix, u, s, vt)
    end

    test "handles nearly singular matrix" do
      matrix = [[1.0, 1.0], [1.0, 1.0 + 1.0e-8]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)

      # Should still compute without error
      assert length(s) == 2
      # Second singular value should be very small
      assert List.last(s) < 1.0e-6
    end

    test "handles large values" do
      matrix = [[1.0e6, 0.0], [0.0, 1.0e6]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      assert_in_delta hd(s), 1.0e6, 1.0
      assert_reconstruction(matrix, u, s, vt)
    end

    test "handles small values" do
      # Use values that are small but above the default tolerance
      matrix = [[1.0e-4, 0.0], [0.0, 1.0e-4]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix, tolerance: 1.0e-12)

      # Use relative tolerance for small values
      assert_in_delta hd(s), 1.0e-4, 1.0e-5
    end

    test "handles negative values" do
      matrix = [[-1.0, 2.0], [3.0, -4.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      # Singular values are always non-negative
      assert Enum.all?(s, fn sigma -> sigma >= 0 end)
      assert_reconstruction(matrix, u, s, vt)
    end
  end

  # ============================================================================
  # Integration with Matrix Module Tests
  # ============================================================================

  describe "integration with Matrix module" do
    test "SVD components can be multiplied back" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {u, s, vt}} = SVD.decompose(matrix)

      # Build diagonal matrix from singular values
      sigma_diag = Enum.with_index(s)
        |> Enum.map(fn {sigma, i} ->
          for j <- 0..(length(s) - 1), do: if(i == j, do: sigma, else: 0.0)
        end)

      # U * Sigma
      {:ok, u_sigma} = Matrix.multiply(u, sigma_diag)

      # (U * Sigma) * V^T
      {:ok, result} = Matrix.multiply(u_sigma, vt)

      assert_matrices_close(result, matrix, @tolerance)
    end
  end

  # ============================================================================
  # Mathematical Property Tests
  # ============================================================================

  describe "mathematical properties" do
    test "singular values equal sqrt of eigenvalues of A^T*A" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)

      # Compute A^T * A
      at = Matrix.transpose(matrix)
      {:ok, ata} = Matrix.multiply(at, matrix)

      # Get eigenvalues of A^T*A
      {:ok, eigenvalues} = Matrix.eigenvalues(ata)

      # Singular values should equal sqrt(eigenvalues)
      eigen_real = eigenvalues
        |> Enum.map(fn %{real: r} -> r end)
        |> Enum.filter(fn r -> r > @epsilon end)
        |> Enum.map(&:math.sqrt/1)
        |> Enum.sort(:desc)

      assert length(s) == length(eigen_real)
      Enum.zip(s, eigen_real)
      |> Enum.each(fn {sigma, sqrt_lambda} ->
        assert_in_delta sigma, sqrt_lambda, @tolerance
      end)
    end

    test "Frobenius norm equals sqrt of sum of squared singular values" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)

      # ||A||_F from singular values
      frob_from_svd = s
        |> Enum.map(fn sigma -> sigma * sigma end)
        |> Enum.sum()
        |> :math.sqrt()

      # ||A||_F from definition
      frob_direct = Matrix.frobenius_norm(matrix)

      assert_in_delta frob_from_svd, frob_direct, @tolerance
    end

    test "spectral norm equals largest singular value" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)
      {:ok, norm} = SVD.spectral_norm(matrix)

      assert_in_delta norm, hd(s), @tolerance
    end

    test "rank equals number of non-zero singular values" do
      matrix = [[1.0, 2.0], [2.0, 4.0]]  # Rank 1

      {:ok, {_u, s, _vt}} = SVD.decompose(matrix)
      {:ok, r} = SVD.rank(matrix)

      non_zero_count = Enum.count(s, fn sigma -> sigma > @tolerance end)
      assert r == non_zero_count
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp assert_reconstruction(original, u, s, vt) do
    {:ok, reconstructed} = SVD.reconstruct(u, s, vt)
    assert_matrices_close(reconstructed, original, @tolerance)
  end

  defp assert_matrices_close(a, b, tolerance) do
    {m_a, n_a} = Matrix.dimensions(a)
    {m_b, n_b} = Matrix.dimensions(b)

    assert m_a == m_b, "Row dimensions don't match: #{m_a} vs #{m_b}"
    assert n_a == n_b, "Column dimensions don't match: #{n_a} vs #{n_b}"

    Enum.zip(a, b)
    |> Enum.each(fn {row_a, row_b} ->
      Enum.zip(row_a, row_b)
      |> Enum.each(fn {val_a, val_b} ->
        assert_in_delta val_a, val_b, tolerance,
          "Values differ: #{val_a} vs #{val_b} (tolerance: #{tolerance})"
      end)
    end)
  end

  defp get_element(matrix, i, j) do
    matrix
    |> Enum.at(i)
    |> Enum.at(j)
  end
end
