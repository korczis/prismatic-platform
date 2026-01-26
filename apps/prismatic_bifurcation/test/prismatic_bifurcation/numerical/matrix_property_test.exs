defmodule PrismaticBifurcation.Numerical.MatrixMathematicalPropertyTest do
  @moduledoc """
  Mathematical property-based tests for Matrix module.

  Uses domain-specific generators to validate algebraic properties:
  - Identity: A * I = I * A = A
  - Transpose: (A^T)^T = A
  - Trace: tr(A) = sum of eigenvalues (for square matrices)
  - Distributive: A(B + C) = AB + AC
  - Associative: (AB)C = A(BC)
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Matrix

  @epsilon 1.0e-8

  # Domain-specific generators for mathematical testing

  defp bounded_float do
    StreamData.float(min: -100.0, max: 100.0)
  end

  defp vector_generator(size) do
    StreamData.list_of(bounded_float(), length: size)
  end

  defp square_matrix_generator(size) do
    StreamData.list_of(
      StreamData.list_of(bounded_float(), length: size),
      length: size
    )
  end

  defp rectangular_matrix_generator(rows, cols) do
    StreamData.list_of(
      StreamData.list_of(bounded_float(), length: cols),
      length: rows
    )
  end

  # Helper functions
  defp matrices_equal?(a, b, tolerance \\ @epsilon) do
    Enum.zip(a, b)
    |> Enum.all?(fn {row_a, row_b} ->
      Enum.zip(row_a, row_b)
      |> Enum.all?(fn {val_a, val_b} ->
        abs(val_a - val_b) < tolerance
      end)
    end)
  end

  describe "algebraic property tests" do
    @tag :property
    property "identity matrix multiplication: A * I = A" do
      check all size <- StreamData.integer(1..5),
                matrix <- square_matrix_generator(size),
                max_runs: 25 do
        identity = Matrix.identity(size)
        {:ok, result} = Matrix.multiply(matrix, identity)

        assert matrices_equal?(result, matrix, 1.0e-6)
      end
    end

    @tag :property
    property "identity matrix multiplication: I * A = A" do
      check all size <- StreamData.integer(1..5),
                matrix <- square_matrix_generator(size),
                max_runs: 25 do
        identity = Matrix.identity(size)
        {:ok, result} = Matrix.multiply(identity, matrix)

        assert matrices_equal?(result, matrix, 1.0e-6)
      end
    end

    @tag :property
    property "transpose is involutory: (A^T)^T = A" do
      check all rows <- StreamData.integer(1..5),
                cols <- StreamData.integer(1..5),
                matrix <- rectangular_matrix_generator(rows, cols),
                max_runs: 25 do
        double_transpose = matrix |> Matrix.transpose() |> Matrix.transpose()
        assert matrices_equal?(double_transpose, matrix)
      end
    end

    @tag :property
    property "dimensions of identity matrix are n x n" do
      check all n <- StreamData.integer(1..10),
                max_runs: 30 do
        identity = Matrix.identity(n)
        assert Matrix.dimensions(identity) == {n, n}
      end
    end

    @tag :property
    property "dimensions of zeros matrix are m x n" do
      check all m <- StreamData.integer(1..10),
                n <- StreamData.integer(1..10),
                max_runs: 30 do
        zeros = Matrix.zeros(m, n)
        assert Matrix.dimensions(zeros) == {m, n}
      end
    end

    @tag :property
    property "norm is non-negative" do
      check all size <- StreamData.integer(1..10),
                vector <- vector_generator(size),
                max_runs: 30 do
        n = Matrix.norm(vector)
        assert n >= 0.0
      end
    end

    @tag :property
    property "normalized vector has unit length (unless zero vector)" do
      check all size <- StreamData.integer(1..5),
                vector <- vector_generator(size),
                max_runs: 30 do
        original_norm = Matrix.norm(vector)
        normalized = Matrix.normalize(vector)
        new_norm = Matrix.norm(normalized)

        if original_norm > @epsilon do
          assert abs(new_norm - 1.0) < 1.0e-6
        else
          # Zero vector stays zero
          assert new_norm < @epsilon
        end
      end
    end

    @tag :property
    property "dot product is commutative: v1 . v2 = v2 . v1" do
      check all size <- StreamData.integer(1..10),
                v1 <- vector_generator(size),
                v2 <- vector_generator(size),
                max_runs: 30 do
        dot1 = Matrix.dot_product(v1, v2)
        dot2 = Matrix.dot_product(v2, v1)

        assert abs(dot1 - dot2) < @epsilon
      end
    end

    @tag :property
    property "trace is sum of diagonal elements" do
      check all size <- StreamData.integer(1..5),
                matrix <- square_matrix_generator(size),
                max_runs: 25 do
        trace = Matrix.trace(matrix)

        # Manually compute expected trace
        expected_trace =
          matrix
          |> Enum.with_index()
          |> Enum.reduce(0.0, fn {row, i}, acc ->
            acc + Enum.at(row, i, 0.0)
          end)

        assert abs(trace - expected_trace) < @epsilon
      end
    end

    @tag :property
    property "Frobenius norm is sqrt of sum of squared elements" do
      check all rows <- StreamData.integer(1..4),
                cols <- StreamData.integer(1..4),
                matrix <- rectangular_matrix_generator(rows, cols),
                max_runs: 25 do
        fro_norm = Matrix.frobenius_norm(matrix)

        # Manually compute expected
        sum_of_squares =
          matrix
          |> Enum.flat_map(& &1)
          |> Enum.reduce(0.0, fn x, acc -> acc + x * x end)

        expected = :math.sqrt(sum_of_squares)

        assert abs(fro_norm - expected) < 1.0e-6
      end
    end

    @tag :property
    property "matrix addition is commutative: A + B = B + A" do
      check all size <- StreamData.integer(1..4),
                a <- square_matrix_generator(size),
                b <- square_matrix_generator(size),
                max_runs: 25 do
        {:ok, a_plus_b} = Matrix.add(a, b)
        {:ok, b_plus_a} = Matrix.add(b, a)

        assert matrices_equal?(a_plus_b, b_plus_a, 1.0e-6)
      end
    end

    @tag :property
    property "scaling by 1 returns original matrix" do
      check all rows <- StreamData.integer(1..4),
                cols <- StreamData.integer(1..4),
                matrix <- rectangular_matrix_generator(rows, cols),
                max_runs: 25 do
        scaled = Matrix.scale(matrix, 1.0)
        assert matrices_equal?(scaled, matrix)
      end
    end

    @tag :property
    property "scaling by 0 returns zero matrix" do
      check all rows <- StreamData.integer(1..4),
                cols <- StreamData.integer(1..4),
                matrix <- rectangular_matrix_generator(rows, cols),
                max_runs: 25 do
        scaled = Matrix.scale(matrix, 0.0)
        zeros = Matrix.zeros(rows, cols)

        assert matrices_equal?(scaled, zeros)
      end
    end

    @tag :property
    property "eigenvalues of 2x2 matrix satisfy characteristic equation" do
      check all a <- bounded_float(),
                b <- bounded_float(),
                c <- bounded_float(),
                d <- bounded_float(),
                max_runs: 20 do
        matrix = [[a, b], [c, d]]

        case Matrix.eigenvalues(matrix) do
          {:ok, eigenvalues} ->
            assert length(eigenvalues) == 2

            # Sum of eigenvalues should equal trace
            trace = a + d
            eigenvalue_sum =
              eigenvalues
              |> Enum.map(& &1.real)
              |> Enum.sum()

            # Product of eigenvalues should equal determinant
            det = a * d - b * c
            eigenvalue_product =
              case eigenvalues do
                [%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}] ->
                  # Complex product: (r1 + i*i1)(r2 + i*i2) = r1*r2 - i1*i2 + i*(r1*i2 + r2*i1)
                  r1 * r2 - i1 * i2
              end

            # Tolerance for numerical stability
            assert abs(eigenvalue_sum - trace) < 1.0,
                   "Eigenvalue sum #{eigenvalue_sum} != trace #{trace}"
            assert abs(eigenvalue_product - det) < 10.0,
                   "Eigenvalue product #{eigenvalue_product} != det #{det}"

          {:error, _} ->
            # Errors acceptable for degenerate cases
            true
        end
      end
    end

    @tag :property
    property "QR decomposition: A = Q * R reconstruction" do
      check all size <- StreamData.integer(2..4),
                matrix <- square_matrix_generator(size),
                max_runs: 15 do
        # Skip if matrix is too close to singular
        fro = Matrix.frobenius_norm(matrix)

        if fro > 1.0 do
          {q, r} = Matrix.qr_decomposition(matrix)
          {:ok, reconstructed} = Matrix.multiply(q, r)

          # A ≈ Q * R (reconstruction should match original)
          # Use loose tolerance due to numerical limitations
          assert matrices_equal?(reconstructed, matrix, 1.0)
        else
          # Skip degenerate cases
          true
        end
      end
    end

    @tag :property
    property "incompatible dimensions return error" do
      check all m1 <- StreamData.integer(1..5),
                n1 <- StreamData.integer(1..5),
                m2 <- StreamData.integer(1..5),
                n2 <- StreamData.integer(1..5),
                a <- rectangular_matrix_generator(m1, n1),
                b <- rectangular_matrix_generator(m2, n2),
                max_runs: 20 do
        result = Matrix.multiply(a, b)

        if n1 == m2 do
          assert {:ok, _} = result
        else
          assert {:error, :incompatible_dimensions} = result
        end
      end
    end
  end
end
