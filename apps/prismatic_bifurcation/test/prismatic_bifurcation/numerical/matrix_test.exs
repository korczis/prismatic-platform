defmodule PrismaticBifurcation.Numerical.MatrixTest do
  @moduledoc """
  Comprehensive tests for matrix operations and eigenvalue computation.

  ARCHER SUPREME Quality Standard:
  - Known solution tests with exact eigenvalues
  - Numerical stability tests
  - Mathematical correctness validation
  - Edge case coverage
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Matrix

  @epsilon 1.0e-6
  @loose_epsilon 1.0e-3

  # Run doctests for all public functions
  doctest PrismaticBifurcation.Numerical.Matrix

  describe "identity/1" do
    test "creates 1x1 identity matrix" do
      assert Matrix.identity(1) == [[1.0]]
    end

    test "creates 3x3 identity matrix" do
      expected = [
        [1.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0]
      ]
      assert Matrix.identity(3) == expected
    end
  end

  describe "dimensions/1" do
    test "returns dimensions of empty matrix" do
      assert Matrix.dimensions([]) == {0, 0}
    end

    test "returns dimensions of rectangular matrix" do
      matrix = [[1, 2, 3], [4, 5, 6]]
      assert Matrix.dimensions(matrix) == {2, 3}
    end
  end

  describe "transpose/1" do
    test "transposes square matrix" do
      matrix = [[1, 2], [3, 4]]
      expected = [[1, 3], [2, 4]]
      assert Matrix.transpose(matrix) == expected
    end

    test "transposes rectangular matrix" do
      matrix = [[1, 2, 3], [4, 5, 6]]
      expected = [[1, 4], [2, 5], [3, 6]]
      assert Matrix.transpose(matrix) == expected
    end

    test "transpose of empty matrix" do
      assert Matrix.transpose([]) == []
    end
  end

  describe "multiply/2" do
    test "multiplies two 2x2 matrices" do
      a = [[1.0, 2.0], [3.0, 4.0]]
      b = [[5.0, 6.0], [7.0, 8.0]]

      {:ok, result} = Matrix.multiply(a, b)

      expected = [[19.0, 22.0], [43.0, 50.0]]
      assert_matrices_equal(result, expected)
    end

    test "multiplies identity matrix" do
      a = [[1.0, 2.0], [3.0, 4.0]]
      i = Matrix.identity(2)

      {:ok, result} = Matrix.multiply(a, i)
      assert_matrices_equal(result, a)
    end

    test "returns error for incompatible dimensions" do
      a = [[1.0, 2.0]]
      b = [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]

      assert {:error, :incompatible_dimensions} = Matrix.multiply(a, b)
    end
  end

  describe "dot_product/2" do
    test "computes dot product of two vectors" do
      v1 = [1.0, 2.0, 3.0]
      v2 = [4.0, 5.0, 6.0]

      result = Matrix.dot_product(v1, v2)
      assert_in_delta result, 32.0, @epsilon
    end

    test "dot product with zero vector" do
      v1 = [1.0, 2.0, 3.0]
      v2 = [0.0, 0.0, 0.0]

      result = Matrix.dot_product(v1, v2)
      assert_in_delta result, 0.0, @epsilon
    end
  end

  describe "norm/1" do
    test "computes Euclidean norm" do
      vector = [3.0, 4.0]
      assert_in_delta Matrix.norm(vector), 5.0, @epsilon
    end

    test "norm of unit vector" do
      vector = [1.0, 0.0, 0.0]
      assert_in_delta Matrix.norm(vector), 1.0, @epsilon
    end
  end

  describe "normalize/1" do
    test "normalizes vector to unit length" do
      vector = [3.0, 4.0]
      normalized = Matrix.normalize(vector)

      assert_in_delta Matrix.norm(normalized), 1.0, @epsilon
    end

    test "handles zero vector" do
      vector = [0.0, 0.0, 0.0]
      # Should return the original vector
      result = Matrix.normalize(vector)
      assert result == vector
    end
  end

  describe "eigenvalues/1" do
    test "computes eigenvalues of 2x2 matrix with real eigenvalues" do
      # Matrix with known eigenvalues 5 and 2
      matrix = [[4.0, 1.0], [2.0, 3.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      assert length(eigenvalues) == 2

      # Check that real parts match expected eigenvalues (5 and 2)
      real_parts = Enum.map(eigenvalues, & &1.real) |> Enum.sort()
      assert_in_delta Enum.at(real_parts, 0), 2.0, 0.1
      assert_in_delta Enum.at(real_parts, 1), 5.0, 0.1
    end

    test "computes eigenvalues of 2x2 matrix with complex eigenvalues" do
      # Rotation matrix has complex eigenvalues
      angle = :math.pi() / 4
      matrix = [
        [:math.cos(angle), -:math.sin(angle)],
        [:math.sin(angle), :math.cos(angle)]
      ]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      assert length(eigenvalues) == 2

      # Complex conjugate pair
      [e1, e2] = eigenvalues
      assert_in_delta e1.real, e2.real, @epsilon
      assert_in_delta abs(e1.imaginary), abs(e2.imaginary), @epsilon
    end

    test "computes eigenvalues of 1x1 matrix" do
      matrix = [[5.0]]
      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      assert length(eigenvalues) == 1
      assert_in_delta hd(eigenvalues).real, 5.0, @epsilon
    end

    test "returns error for non-square matrix" do
      matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]
      assert {:error, :matrix_not_square} = Matrix.eigenvalues(matrix)
    end

    test "handles empty matrix" do
      {:ok, eigenvalues} = Matrix.eigenvalues([])
      assert eigenvalues == []
    end

    test "computes eigenvalues of diagonal matrix" do
      matrix = [[1.0, 0.0, 0.0], [0.0, 2.0, 0.0], [0.0, 0.0, 3.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      real_parts = Enum.map(eigenvalues, & &1.real) |> Enum.sort()
      assert_in_delta Enum.at(real_parts, 0), 1.0, 0.1
      assert_in_delta Enum.at(real_parts, 1), 2.0, 0.1
      assert_in_delta Enum.at(real_parts, 2), 3.0, 0.1
    end
  end

  describe "qr_decomposition/1" do
    test "decomposes 2x2 matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]

      {q, r} = Matrix.qr_decomposition(matrix)

      # Q should be orthogonal (Q * Q^T = I)
      {:ok, qt} = Matrix.multiply(q, Matrix.transpose(q))
      assert_matrices_equal(qt, Matrix.identity(2), 0.1)

      # A = Q * R
      {:ok, reconstructed} = Matrix.multiply(q, r)
      assert_matrices_equal(reconstructed, matrix, 0.1)
    end
  end

  describe "trace/1" do
    test "computes trace of square matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      assert_in_delta Matrix.trace(matrix), 5.0, @epsilon
    end
  end

  describe "frobenius_norm/1" do
    test "computes Frobenius norm" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      expected = :math.sqrt(1 + 4 + 9 + 16)
      assert_in_delta Matrix.frobenius_norm(matrix), expected, @epsilon
    end
  end

  # ============================================================================
  # Additional Tests for Complete Coverage (ARCHER SUPREME Standard)
  # ============================================================================

  describe "add/2" do
    test "adds two matrices element-wise" do
      a = [[1.0, 2.0], [3.0, 4.0]]
      b = [[5.0, 6.0], [7.0, 8.0]]

      {:ok, result} = Matrix.add(a, b)

      expected = [[6.0, 8.0], [10.0, 12.0]]
      assert_matrices_equal(result, expected)
    end

    test "adding zero matrix returns original" do
      a = [[1.0, 2.0], [3.0, 4.0]]
      zeros = Matrix.zeros(2, 2)

      {:ok, result} = Matrix.add(a, zeros)
      assert_matrices_equal(result, a)
    end

    test "returns error for incompatible dimensions" do
      a = [[1.0, 2.0]]
      b = [[1.0], [2.0]]

      assert {:error, :incompatible_dimensions} = Matrix.add(a, b)
    end
  end

  describe "subtract/2" do
    test "subtracts two matrices element-wise" do
      a = [[5.0, 6.0], [7.0, 8.0]]
      b = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, result} = Matrix.subtract(a, b)

      expected = [[4.0, 4.0], [4.0, 4.0]]
      assert_matrices_equal(result, expected)
    end

    test "subtracting matrix from itself returns zeros" do
      a = [[1.0, 2.0], [3.0, 4.0]]

      {:ok, result} = Matrix.subtract(a, a)

      expected = Matrix.zeros(2, 2)
      assert_matrices_equal(result, expected)
    end

    test "returns error for incompatible dimensions" do
      a = [[1.0, 2.0, 3.0]]
      b = [[1.0, 2.0]]

      assert {:error, :incompatible_dimensions} = Matrix.subtract(a, b)
    end
  end

  describe "scale/2" do
    test "scales matrix by scalar" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      result = Matrix.scale(matrix, 2.0)

      expected = [[2.0, 4.0], [6.0, 8.0]]
      assert_matrices_equal(result, expected)
    end

    test "scaling by zero returns zero matrix" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      result = Matrix.scale(matrix, 0.0)

      expected = Matrix.zeros(2, 2)
      assert_matrices_equal(result, expected)
    end

    test "scaling by one returns original" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      result = Matrix.scale(matrix, 1.0)

      assert_matrices_equal(result, matrix)
    end

    test "scaling by negative inverts signs" do
      matrix = [[1.0, -2.0], [-3.0, 4.0]]
      result = Matrix.scale(matrix, -1.0)

      expected = [[-1.0, 2.0], [3.0, -4.0]]
      assert_matrices_equal(result, expected)
    end
  end

  describe "multiply_vector/2" do
    test "multiplies matrix by vector" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      vector = [1.0, 2.0]

      {:ok, result} = Matrix.multiply_vector(matrix, vector)

      expected = [5.0, 11.0]
      assert_vectors_equal(result, expected)
    end

    test "multiplying by zero vector returns zero vector" do
      matrix = [[1.0, 2.0], [3.0, 4.0]]
      vector = [0.0, 0.0]

      {:ok, result} = Matrix.multiply_vector(matrix, vector)

      expected = [0.0, 0.0]
      assert_vectors_equal(result, expected)
    end

    test "identity matrix preserves vector" do
      identity = Matrix.identity(3)
      vector = [1.0, 2.0, 3.0]

      {:ok, result} = Matrix.multiply_vector(identity, vector)

      assert_vectors_equal(result, vector)
    end

    test "returns error for incompatible dimensions" do
      matrix = [[1.0, 2.0]]
      vector = [1.0, 2.0, 3.0]

      assert {:error, :incompatible_dimensions} = Matrix.multiply_vector(matrix, vector)
    end
  end

  describe "zeros/2" do
    test "creates matrix of all zeros" do
      zeros = Matrix.zeros(3, 2)

      assert Matrix.dimensions(zeros) == {3, 2}

      Enum.each(zeros, fn row ->
        Enum.each(row, fn val ->
          assert_in_delta val, 0.0, @epsilon
        end)
      end)
    end
  end

  # ============================================================================
  # Known Solution Tests (Mathematical Correctness)
  # ============================================================================

  describe "eigenvalues with known solutions" do
    test "2x2 symmetric matrix with known eigenvalues 1 and 3" do
      # Matrix: [[2, 1], [1, 2]] has eigenvalues 1 and 3
      matrix = [[2.0, 1.0], [1.0, 2.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      real_parts = Enum.map(eigenvalues, & &1.real) |> Enum.sort()
      assert_in_delta Enum.at(real_parts, 0), 1.0, 0.1
      assert_in_delta Enum.at(real_parts, 1), 3.0, 0.1
    end

    test "2x2 matrix with repeated eigenvalue" do
      # Identity scaled by 5 has eigenvalue 5 with multiplicity 2
      matrix = [[5.0, 0.0], [0.0, 5.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      Enum.each(eigenvalues, fn ev ->
        assert_in_delta ev.real, 5.0, @epsilon
        assert_in_delta ev.imaginary, 0.0, @epsilon
      end)
    end

    test "3x3 diagonal matrix eigenvalues are diagonal entries" do
      matrix = [[2.0, 0.0, 0.0], [0.0, 5.0, 0.0], [0.0, 0.0, 8.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      real_parts = Enum.map(eigenvalues, & &1.real) |> Enum.sort()
      assert_in_delta Enum.at(real_parts, 0), 2.0, 0.2
      assert_in_delta Enum.at(real_parts, 1), 5.0, 0.2
      assert_in_delta Enum.at(real_parts, 2), 8.0, 0.2
    end

    test "rotation matrix has complex eigenvalues on unit circle" do
      # 90 degree rotation matrix
      matrix = [[0.0, -1.0], [1.0, 0.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      # Eigenvalues should be i and -i (pure imaginary)
      Enum.each(eigenvalues, fn ev ->
        assert_in_delta ev.real, 0.0, @epsilon
        assert abs(ev.imaginary) > 0.9
      end)
    end

    test "nilpotent matrix has zero eigenvalues" do
      # Strictly upper triangular matrix is nilpotent
      matrix = [[0.0, 1.0], [0.0, 0.0]]

      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

      Enum.each(eigenvalues, fn ev ->
        assert_in_delta ev.real, 0.0, @epsilon
        assert_in_delta ev.imaginary, 0.0, @epsilon
      end)
    end
  end

  describe "QR decomposition mathematical properties" do
    test "R matrix is upper triangular" do
      matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 10.0]]

      {_q, r} = Matrix.qr_decomposition(matrix)

      # Check lower triangular part is near zero
      assert_in_delta Enum.at(Enum.at(r, 1), 0), 0.0, @loose_epsilon
      assert_in_delta Enum.at(Enum.at(r, 2), 0), 0.0, @loose_epsilon
      assert_in_delta Enum.at(Enum.at(r, 2), 1), 0.0, @loose_epsilon
    end

    test "QR decomposition of identity returns identity for both Q and R" do
      identity = Matrix.identity(3)

      {q, r} = Matrix.qr_decomposition(identity)

      # Q should be approximately identity
      assert_matrices_equal(q, identity, @loose_epsilon)

      # R should be approximately identity
      assert_matrices_equal(r, identity, @loose_epsilon)
    end
  end

  describe "trace mathematical properties" do
    test "trace of identity matrix equals n" do
      Enum.each(1..5, fn n ->
        identity = Matrix.identity(n)
        assert_in_delta Matrix.trace(identity), n * 1.0, @epsilon
      end)
    end

    test "trace is invariant under transpose" do
      matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]]
      transposed = Matrix.transpose(matrix)

      assert_in_delta Matrix.trace(matrix), Matrix.trace(transposed), @epsilon
    end

    test "trace of sum equals sum of traces" do
      a = [[1.0, 2.0], [3.0, 4.0]]
      b = [[5.0, 6.0], [7.0, 8.0]]

      {:ok, sum} = Matrix.add(a, b)

      assert_in_delta Matrix.trace(sum), Matrix.trace(a) + Matrix.trace(b), @epsilon
    end
  end

  describe "numerical stability tests" do
    test "handles very small numbers without numerical issues" do
      matrix = [[1.0e-10, 2.0e-10], [3.0e-10, 4.0e-10]]

      # Should not crash
      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)
      assert length(eigenvalues) == 2

      # Frobenius norm should work
      norm = Matrix.frobenius_norm(matrix)
      assert norm > 0
    end

    test "handles moderately large numbers" do
      matrix = [[1.0e5, 2.0e5], [3.0e5, 4.0e5]]

      # Should not crash
      {:ok, eigenvalues} = Matrix.eigenvalues(matrix)
      assert length(eigenvalues) == 2
    end

    test "operations preserve reasonable precision for 3x3 multiplication" do
      a = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]]
      b = [[9.0, 8.0, 7.0], [6.0, 5.0, 4.0], [3.0, 2.0, 1.0]]

      {:ok, result} = Matrix.multiply(a, b)

      # Known result for this multiplication
      expected = [[30.0, 24.0, 18.0], [84.0, 69.0, 54.0], [138.0, 114.0, 90.0]]
      assert_matrices_equal(result, expected, @epsilon)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp assert_matrices_equal(a, b, tolerance \\ @epsilon) do
    Enum.zip(a, b)
    |> Enum.each(fn {row_a, row_b} ->
      Enum.zip(row_a, row_b)
      |> Enum.each(fn {val_a, val_b} ->
        assert_in_delta val_a, val_b, tolerance
      end)
    end)
  end

  defp assert_vectors_equal(v1, v2, tolerance \\ @epsilon) do
    assert length(v1) == length(v2)

    Enum.zip(v1, v2)
    |> Enum.each(fn {a, b} ->
      assert_in_delta a, b, tolerance
    end)
  end
end
