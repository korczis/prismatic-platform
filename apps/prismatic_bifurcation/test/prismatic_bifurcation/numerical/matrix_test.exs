defmodule PrismaticBifurcation.Numerical.MatrixTest do
  @moduledoc """
  Comprehensive tests for matrix operations and eigenvalue computation.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Matrix

  @epsilon 1.0e-6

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

  # Helper functions

  defp assert_matrices_equal(a, b, tolerance \\ @epsilon) do
    Enum.zip(a, b)
    |> Enum.each(fn {row_a, row_b} ->
      Enum.zip(row_a, row_b)
      |> Enum.each(fn {val_a, val_b} ->
        assert_in_delta val_a, val_b, tolerance
      end)
    end)
  end
end
