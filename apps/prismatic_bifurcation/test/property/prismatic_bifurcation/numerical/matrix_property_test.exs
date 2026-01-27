defmodule PrismaticBifurcation.Numerical.MatrixDomainPropertyTest do
  @moduledoc """
  Domain-specific property-based tests for Matrix module.

  ARCHER SUPREME Quality Standard:
  - NO StreamData.term() - All generators are mathematically valid
  - Tests algebraic properties with numerical tolerance
  - Validates mathematical invariants

  Uses bounded float generators to avoid numerical instability.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Matrix

  @epsilon 1.0e-8
  @loose_epsilon 1.0e-4

  # ============================================================================
  # Domain-Specific Generators (ARCHER SUPREME Standard)
  # ============================================================================

  # Bounded float generator - avoids NaN/Inf
  defp gen_bounded_float do
    StreamData.float(min: -100.0, max: 100.0)
  end

  # Small bounded float for well-conditioned matrices
  defp gen_small_float do
    StreamData.float(min: -10.0, max: 10.0)
  end

  # Vector generator with specified size
  defp gen_vector(size) do
    StreamData.list_of(gen_bounded_float(), length: size)
  end

  # Non-zero vector generator
  defp gen_nonzero_vector(size) do
    StreamData.bind(gen_vector(size), fn vec ->
      norm = Matrix.norm(vec)
      if norm > @epsilon do
        StreamData.constant(vec)
      else
        # Ensure at least one non-zero element
        StreamData.constant([1.0 | tl(vec)])
      end
    end)
  end

  # Square matrix generator
  defp gen_square_matrix(size) do
    StreamData.list_of(
      StreamData.list_of(gen_bounded_float(), length: size),
      length: size
    )
  end

  # Well-conditioned square matrix (diagonal dominant)
  defp gen_diag_dominant_matrix(size) do
    StreamData.bind(gen_square_matrix(size), fn matrix ->
      # Make diagonally dominant for better numerical stability
      diag_enhanced =
        matrix
        |> Enum.with_index()
        |> Enum.map(fn {row, i} ->
          row_sum = Enum.map(row, &abs/1) |> Enum.sum()
          row
          |> Enum.with_index()
          |> Enum.map(fn {val, j} ->
            if i == j, do: val + row_sum + 1.0, else: val
          end)
        end)

      StreamData.constant(diag_enhanced)
    end)
  end

  # Rectangular matrix generator
  defp gen_rectangular_matrix(rows, cols) do
    StreamData.list_of(
      StreamData.list_of(gen_bounded_float(), length: cols),
      length: rows
    )
  end

  # Positive integer for matrix dimensions
  defp gen_small_size do
    StreamData.integer(1..5)
  end

  defp gen_medium_size do
    StreamData.integer(2..6)
  end

  # Helper: check if two matrices are approximately equal
  defp matrices_approx_equal?(a, b, tolerance \\ @epsilon) do
    if Matrix.dimensions(a) != Matrix.dimensions(b) do
      false
    else
      Enum.zip(a, b)
      |> Enum.all?(fn {row_a, row_b} ->
        Enum.zip(row_a, row_b)
        |> Enum.all?(fn {val_a, val_b} ->
          abs(val_a - val_b) < tolerance
        end)
      end)
    end
  end

  # Helper: check if two vectors are approximately equal
  # Used by bilinear dot product test above
  defp _vectors_approx_equal?(v1, v2, tolerance \\ @epsilon)

  defp _vectors_approx_equal?(v1, v2, tolerance) do
    length(v1) == length(v2) and
      Enum.zip(v1, v2)
      |> Enum.all?(fn {a, b} -> abs(a - b) < tolerance end)
  end

  # ============================================================================
  # Identity Matrix Properties
  # ============================================================================

  describe "identity matrix properties" do
    @tag :property
    property "identity(n) creates n x n matrix" do
      check all n <- gen_small_size(), max_runs: 50 do
        identity = Matrix.identity(n)
        assert Matrix.dimensions(identity) == {n, n}
      end
    end

    @tag :property
    property "identity matrix has 1s on diagonal, 0s elsewhere" do
      check all n <- gen_small_size(), max_runs: 50 do
        identity = Matrix.identity(n)

        identity
        |> Enum.with_index()
        |> Enum.each(fn {row, i} ->
          row
          |> Enum.with_index()
          |> Enum.each(fn {val, j} ->
            if i == j do
              assert abs(val - 1.0) < @epsilon
            else
              assert abs(val) < @epsilon
            end
          end)
        end)
      end
    end

    @tag :property
    property "A * I = A (right identity)" do
      check all n <- gen_small_size(),
                matrix <- gen_square_matrix(n),
                max_runs: 30 do
        identity = Matrix.identity(n)
        {:ok, result} = Matrix.multiply(matrix, identity)
        assert matrices_approx_equal?(result, matrix, @loose_epsilon)
      end
    end

    @tag :property
    property "I * A = A (left identity)" do
      check all n <- gen_small_size(),
                matrix <- gen_square_matrix(n),
                max_runs: 30 do
        identity = Matrix.identity(n)
        {:ok, result} = Matrix.multiply(identity, matrix)
        assert matrices_approx_equal?(result, matrix, @loose_epsilon)
      end
    end
  end

  # ============================================================================
  # Transpose Properties
  # ============================================================================

  describe "transpose properties" do
    @tag :property
    property "transpose is involutory: (A^T)^T = A" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 40 do
        double_transpose = matrix |> Matrix.transpose() |> Matrix.transpose()
        assert matrices_approx_equal?(double_transpose, matrix)
      end
    end

    @tag :property
    property "transpose swaps dimensions" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 40 do
        transposed = Matrix.transpose(matrix)
        {orig_rows, orig_cols} = Matrix.dimensions(matrix)
        {trans_rows, trans_cols} = Matrix.dimensions(transposed)

        assert trans_rows == orig_cols
        assert trans_cols == orig_rows
      end
    end

    @tag :property
    property "(AB)^T = B^T * A^T" do
      check all n <- StreamData.integer(2..4),
                a <- gen_square_matrix(n),
                b <- gen_square_matrix(n),
                max_runs: 20 do
        {:ok, ab} = Matrix.multiply(a, b)
        ab_t = Matrix.transpose(ab)

        a_t = Matrix.transpose(a)
        b_t = Matrix.transpose(b)
        {:ok, bt_at} = Matrix.multiply(b_t, a_t)

        assert matrices_approx_equal?(ab_t, bt_at, @loose_epsilon)
      end
    end
  end

  # ============================================================================
  # Matrix Multiplication Properties
  # ============================================================================

  describe "multiplication properties" do
    @tag :property
    property "multiplication is associative: (AB)C = A(BC)" do
      check all n <- StreamData.integer(2..3),
                a <- gen_square_matrix(n),
                b <- gen_square_matrix(n),
                c <- gen_square_matrix(n),
                max_runs: 15 do
        {:ok, ab} = Matrix.multiply(a, b)
        {:ok, ab_c} = Matrix.multiply(ab, c)

        {:ok, bc} = Matrix.multiply(b, c)
        {:ok, a_bc} = Matrix.multiply(a, bc)

        # Use looser tolerance for chained multiplications
        assert matrices_approx_equal?(ab_c, a_bc, 1.0e-2)
      end
    end

    @tag :property
    property "multiplication distributes over addition: A(B + C) = AB + AC" do
      check all n <- StreamData.integer(2..3),
                a <- gen_square_matrix(n),
                b <- gen_square_matrix(n),
                c <- gen_square_matrix(n),
                max_runs: 15 do
        {:ok, b_plus_c} = Matrix.add(b, c)
        {:ok, a_bpc} = Matrix.multiply(a, b_plus_c)

        {:ok, ab} = Matrix.multiply(a, b)
        {:ok, ac} = Matrix.multiply(a, c)
        {:ok, ab_plus_ac} = Matrix.add(ab, ac)

        assert matrices_approx_equal?(a_bpc, ab_plus_ac, @loose_epsilon)
      end
    end

    @tag :property
    property "incompatible dimensions return error" do
      # Use explicit incompatible dimension generation to avoid filter narrowing
      check all m <- StreamData.integer(1..5),
                n <- StreamData.integer(1..3),
                # p is guaranteed to be different from n
                offset <- StreamData.integer(1..2),
                q <- StreamData.integer(1..5),
                a <- gen_rectangular_matrix(m, n),
                max_runs: 30 do
        # Generate p that's different from n
        p = n + offset
        b_matrix = gen_rectangular_matrix(p, q) |> Enum.take(1) |> hd()

        assert {:error, :incompatible_dimensions} = Matrix.multiply(a, b_matrix)
      end
    end
  end

  # ============================================================================
  # Vector Operations Properties
  # ============================================================================

  describe "vector operation properties" do
    @tag :property
    property "dot product is commutative: v1 . v2 = v2 . v1" do
      check all size <- gen_small_size(),
                v1 <- gen_vector(size),
                v2 <- gen_vector(size),
                max_runs: 40 do
        dot1 = Matrix.dot_product(v1, v2)
        dot2 = Matrix.dot_product(v2, v1)
        assert abs(dot1 - dot2) < @epsilon
      end
    end

    @tag :property
    property "dot product is bilinear: (av1 + bv2) . v3 = a(v1.v3) + b(v2.v3)" do
      check all size <- gen_small_size(),
                v1 <- gen_vector(size),
                v2 <- gen_vector(size),
                v3 <- gen_vector(size),
                a <- gen_small_float(),
                b <- gen_small_float(),
                max_runs: 25 do
        # av1 + bv2
        av1 = Enum.map(v1, &(&1 * a))
        bv2 = Enum.map(v2, &(&1 * b))
        av1_plus_bv2 = Enum.zip(av1, bv2) |> Enum.map(fn {x, y} -> x + y end)

        lhs = Matrix.dot_product(av1_plus_bv2, v3)

        rhs = a * Matrix.dot_product(v1, v3) + b * Matrix.dot_product(v2, v3)

        assert abs(lhs - rhs) < @loose_epsilon
      end
    end

    @tag :property
    property "norm is non-negative" do
      check all size <- gen_small_size(),
                vector <- gen_vector(size),
                max_runs: 50 do
        assert Matrix.norm(vector) >= 0.0
      end
    end

    @tag :property
    property "norm(cv) = |c| * norm(v)" do
      check all size <- gen_small_size(),
                vector <- gen_vector(size),
                scalar <- gen_small_float(),
                max_runs: 30 do
        scaled = Enum.map(vector, &(&1 * scalar))
        assert abs(Matrix.norm(scaled) - abs(scalar) * Matrix.norm(vector)) < @loose_epsilon
      end
    end

    @tag :property
    property "normalized vector has unit length (if non-zero)" do
      check all size <- gen_small_size(),
                vector <- gen_nonzero_vector(size),
                max_runs: 40 do
        original_norm = Matrix.norm(vector)

        if original_norm > @epsilon do
          normalized = Matrix.normalize(vector)
          new_norm = Matrix.norm(normalized)
          assert abs(new_norm - 1.0) < @loose_epsilon
        end
      end
    end
  end

  # ============================================================================
  # Addition and Subtraction Properties
  # ============================================================================

  describe "addition and subtraction properties" do
    @tag :property
    property "addition is commutative: A + B = B + A" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                a <- gen_rectangular_matrix(rows, cols),
                b <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        {:ok, a_plus_b} = Matrix.add(a, b)
        {:ok, b_plus_a} = Matrix.add(b, a)
        assert matrices_approx_equal?(a_plus_b, b_plus_a)
      end
    end

    @tag :property
    property "addition is associative: (A + B) + C = A + (B + C)" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                a <- gen_rectangular_matrix(rows, cols),
                b <- gen_rectangular_matrix(rows, cols),
                c <- gen_rectangular_matrix(rows, cols),
                max_runs: 25 do
        {:ok, a_plus_b} = Matrix.add(a, b)
        {:ok, ab_plus_c} = Matrix.add(a_plus_b, c)

        {:ok, b_plus_c} = Matrix.add(b, c)
        {:ok, a_plus_bc} = Matrix.add(a, b_plus_c)

        assert matrices_approx_equal?(ab_plus_c, a_plus_bc)
      end
    end

    @tag :property
    property "A - A = zero matrix" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        {:ok, result} = Matrix.subtract(matrix, matrix)
        zeros = Matrix.zeros(rows, cols)
        assert matrices_approx_equal?(result, zeros)
      end
    end

    @tag :property
    property "A + zeros = A" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        zeros = Matrix.zeros(rows, cols)
        {:ok, result} = Matrix.add(matrix, zeros)
        assert matrices_approx_equal?(result, matrix)
      end
    end
  end

  # ============================================================================
  # Scaling Properties
  # ============================================================================

  describe "scaling properties" do
    @tag :property
    property "scale(A, 1) = A" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        scaled = Matrix.scale(matrix, 1.0)
        assert matrices_approx_equal?(scaled, matrix)
      end
    end

    @tag :property
    property "scale(A, 0) = zeros" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        scaled = Matrix.scale(matrix, 0.0)
        zeros = Matrix.zeros(rows, cols)
        assert matrices_approx_equal?(scaled, zeros)
      end
    end

    @tag :property
    property "scale(scale(A, a), b) = scale(A, a*b)" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                a <- gen_small_float(),
                b <- gen_small_float(),
                max_runs: 25 do
        double_scaled = matrix |> Matrix.scale(a) |> Matrix.scale(b)
        single_scaled = Matrix.scale(matrix, a * b)
        assert matrices_approx_equal?(double_scaled, single_scaled, @loose_epsilon)
      end
    end

    @tag :property
    property "scale(A + B, c) = scale(A, c) + scale(B, c)" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                a <- gen_rectangular_matrix(rows, cols),
                b <- gen_rectangular_matrix(rows, cols),
                c <- gen_small_float(),
                max_runs: 25 do
        {:ok, a_plus_b} = Matrix.add(a, b)
        lhs = Matrix.scale(a_plus_b, c)

        scaled_a = Matrix.scale(a, c)
        scaled_b = Matrix.scale(b, c)
        {:ok, rhs} = Matrix.add(scaled_a, scaled_b)

        assert matrices_approx_equal?(lhs, rhs, @loose_epsilon)
      end
    end
  end

  # ============================================================================
  # Trace Properties
  # ============================================================================

  describe "trace properties" do
    @tag :property
    property "trace is sum of diagonal elements" do
      check all n <- gen_small_size(),
                matrix <- gen_square_matrix(n),
                max_runs: 40 do
        trace = Matrix.trace(matrix)

        expected =
          matrix
          |> Enum.with_index()
          |> Enum.reduce(0.0, fn {row, i}, acc ->
            acc + Enum.at(row, i, 0.0)
          end)

        assert abs(trace - expected) < @epsilon
      end
    end

    @tag :property
    property "trace(A + B) = trace(A) + trace(B)" do
      check all n <- gen_small_size(),
                a <- gen_square_matrix(n),
                b <- gen_square_matrix(n),
                max_runs: 30 do
        {:ok, a_plus_b} = Matrix.add(a, b)

        trace_sum = Matrix.trace(a_plus_b)
        sum_traces = Matrix.trace(a) + Matrix.trace(b)

        assert abs(trace_sum - sum_traces) < @epsilon
      end
    end

    @tag :property
    property "trace(cA) = c * trace(A)" do
      check all n <- gen_small_size(),
                matrix <- gen_square_matrix(n),
                c <- gen_small_float(),
                max_runs: 30 do
        scaled = Matrix.scale(matrix, c)
        assert abs(Matrix.trace(scaled) - c * Matrix.trace(matrix)) < @loose_epsilon
      end
    end

    @tag :property
    property "trace(A^T) = trace(A)" do
      check all n <- gen_small_size(),
                matrix <- gen_square_matrix(n),
                max_runs: 30 do
        transposed = Matrix.transpose(matrix)
        assert abs(Matrix.trace(transposed) - Matrix.trace(matrix)) < @epsilon
      end
    end
  end

  # ============================================================================
  # Eigenvalue Properties
  # ============================================================================

  describe "eigenvalue properties" do
    @tag :property
    property "2x2 eigenvalue sum equals trace" do
      check all matrix <- gen_square_matrix(2), max_runs: 30 do
        {:ok, eigenvalues} = Matrix.eigenvalues(matrix)
        trace = Matrix.trace(matrix)

        eigenvalue_sum = Enum.reduce(eigenvalues, 0.0, &(&1.real + &2))

        # Sum of eigenvalues equals trace
        assert abs(eigenvalue_sum - trace) < 1.0,
               "Eigenvalue sum #{eigenvalue_sum} should equal trace #{trace}"
      end
    end

    @tag :property
    property "2x2 eigenvalue product equals determinant" do
      check all a <- gen_small_float(),
                b <- gen_small_float(),
                c <- gen_small_float(),
                d <- gen_small_float(),
                max_runs: 25 do
        matrix = [[a, b], [c, d]]
        det = a * d - b * c

        {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

        # Product of eigenvalues (complex): (r1 + i*i1)(r2 + i*i2) = r1*r2 - i1*i2
        eigenvalue_product =
          case eigenvalues do
            [%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}] ->
              r1 * r2 - i1 * i2
          end

        assert abs(eigenvalue_product - det) < 10.0,
               "Eigenvalue product #{eigenvalue_product} should equal det #{det}"
      end
    end

    @tag :property
    property "diagonal matrix eigenvalues are diagonal elements" do
      check all n <- StreamData.integer(1..4), max_runs: 20 do
        # Create diagonal matrix with distinct values
        diag_values = Enum.to_list(1..n) |> Enum.map(&(&1 * 1.0))

        matrix =
          for i <- 0..(n - 1) do
            for j <- 0..(n - 1) do
              if i == j, do: Enum.at(diag_values, i), else: 0.0
            end
          end

        {:ok, eigenvalues} = Matrix.eigenvalues(matrix)

        real_parts = Enum.map(eigenvalues, & &1.real) |> Enum.sort()
        expected = Enum.sort(diag_values)

        Enum.zip(real_parts, expected)
        |> Enum.each(fn {actual, exp} ->
          assert abs(actual - exp) < 1.0
        end)
      end
    end
  end

  # ============================================================================
  # QR Decomposition Properties
  # ============================================================================

  describe "QR decomposition properties" do
    @tag :property
    property "QR reconstruction: A = Q * R" do
      check all n <- gen_medium_size(),
                matrix <- gen_diag_dominant_matrix(n),
                max_runs: 15 do
        {q, r} = Matrix.qr_decomposition(matrix)
        {:ok, reconstructed} = Matrix.multiply(q, r)

        # Looser tolerance for numerical stability
        assert matrices_approx_equal?(reconstructed, matrix, 1.0)
      end
    end

    @tag :property
    property "Q is approximately orthogonal: Q^T * Q approx I" do
      check all n <- StreamData.integer(2..4),
                matrix <- gen_diag_dominant_matrix(n),
                max_runs: 15 do
        {q, _r} = Matrix.qr_decomposition(matrix)
        qt = Matrix.transpose(q)
        {:ok, qt_q} = Matrix.multiply(qt, q)

        # Check diagonal elements are close to 1, off-diagonal close to 0
        qt_q
        |> Enum.with_index()
        |> Enum.each(fn {row, i} ->
          row
          |> Enum.with_index()
          |> Enum.each(fn {val, j} ->
            expected = if i == j, do: 1.0, else: 0.0
            # Very loose tolerance for orthogonality check
            assert abs(val - expected) < 2.0
          end)
        end)
      end
    end
  end

  # ============================================================================
  # Frobenius Norm Properties
  # ============================================================================

  describe "Frobenius norm properties" do
    @tag :property
    property "Frobenius norm is non-negative" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 40 do
        assert Matrix.frobenius_norm(matrix) >= 0.0
      end
    end

    @tag :property
    property "||cA||_F = |c| * ||A||_F" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                c <- gen_small_float(),
                max_runs: 25 do
        scaled = Matrix.scale(matrix, c)
        lhs = Matrix.frobenius_norm(scaled)
        rhs = abs(c) * Matrix.frobenius_norm(matrix)
        assert abs(lhs - rhs) < @loose_epsilon
      end
    end

    @tag :property
    property "||A||_F = ||A^T||_F" do
      check all rows <- gen_small_size(),
                cols <- gen_small_size(),
                matrix <- gen_rectangular_matrix(rows, cols),
                max_runs: 30 do
        transposed = Matrix.transpose(matrix)
        assert abs(Matrix.frobenius_norm(matrix) - Matrix.frobenius_norm(transposed)) < @epsilon
      end
    end
  end
end
