defmodule PrismaticBifurcation.Numerical.MatrixBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Matrix module.

  Measures performance characteristics across different matrix sizes,
  operations, and computational patterns to establish baselines
  for linear algebra operations in bifurcation analysis.
  """
  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Numerical.Matrix

  # Matrix generators
  defp random_matrix(rows, cols) do
    for _ <- 1..rows do
      for _ <- 1..cols, do: :rand.uniform() * 10 - 5
    end
  end

  defp random_vector(size) do
    for _ <- 1..size, do: :rand.uniform() * 10 - 5
  end

  defp symmetric_matrix(size) do
    base = random_matrix(size, size)
    # Make symmetric: A_sym = (A + A^T) / 2
    transposed = Matrix.transpose(base)
    {:ok, sum} = Matrix.add(base, transposed)
    Matrix.scale(sum, 0.5)
  end

  defp diagonal_matrix(size) do
    for i <- 0..(size - 1) do
      for j <- 0..(size - 1) do
        if i == j, do: :rand.uniform() * 10, else: 0.0
      end
    end
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark basic operations by matrix size" do
    sizes = [
      {"2x2", 2},
      {"5x5", 5},
      {"10x10", 10},
      {"25x25", 25},
      {"50x50", 50}
    ]

    benchmark_data = for {name, size} <- sizes do
      matrix = random_matrix(size, size)
      vector = random_vector(size)
      identity = Matrix.identity(size)

      {name, fn ->
        Matrix.multiply(matrix, identity)
        Matrix.multiply_vector(matrix, vector)
        Matrix.transpose(matrix)
        Matrix.trace(matrix)
      end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Matrix Basic Operations by Size",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_basic_ops.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark matrix multiplication scaling" do
    Benchee.run(
      %{
        "2x2 multiply" => fn ->
          a = random_matrix(2, 2)
          b = random_matrix(2, 2)
          Matrix.multiply(a, b)
        end,
        "5x5 multiply" => fn ->
          a = random_matrix(5, 5)
          b = random_matrix(5, 5)
          Matrix.multiply(a, b)
        end,
        "10x10 multiply" => fn ->
          a = random_matrix(10, 10)
          b = random_matrix(10, 10)
          Matrix.multiply(a, b)
        end,
        "20x20 multiply" => fn ->
          a = random_matrix(20, 20)
          b = random_matrix(20, 20)
          Matrix.multiply(a, b)
        end,
        "30x30 multiply" => fn ->
          a = random_matrix(30, 30)
          b = random_matrix(30, 30)
          Matrix.multiply(a, b)
        end
      },
      title: "Matrix Multiplication Scaling (O(n³) expected)",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_multiply_scaling.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark eigenvalue computation" do
    Benchee.run(
      %{
        "2x2 eigenvalues" => fn ->
          matrix = random_matrix(2, 2)
          Matrix.eigenvalues(matrix)
        end,
        "3x3 eigenvalues" => fn ->
          matrix = random_matrix(3, 3)
          Matrix.eigenvalues(matrix)
        end,
        "4x4 eigenvalues" => fn ->
          matrix = random_matrix(4, 4)
          Matrix.eigenvalues(matrix)
        end,
        "5x5 eigenvalues" => fn ->
          matrix = random_matrix(5, 5)
          Matrix.eigenvalues(matrix)
        end,
        "2x2 diagonal (fast)" => fn ->
          matrix = diagonal_matrix(2)
          Matrix.eigenvalues(matrix)
        end,
        "5x5 diagonal (fast)" => fn ->
          matrix = diagonal_matrix(5)
          Matrix.eigenvalues(matrix)
        end,
        "3x3 symmetric" => fn ->
          matrix = symmetric_matrix(3)
          Matrix.eigenvalues(matrix)
        end,
        "5x5 symmetric" => fn ->
          matrix = symmetric_matrix(5)
          Matrix.eigenvalues(matrix)
        end
      },
      title: "Eigenvalue Computation Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_eigenvalues.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark QR decomposition" do
    Benchee.run(
      %{
        "2x2 QR" => fn ->
          matrix = random_matrix(2, 2)
          Matrix.qr_decomposition(matrix)
        end,
        "3x3 QR" => fn ->
          matrix = random_matrix(3, 3)
          Matrix.qr_decomposition(matrix)
        end,
        "5x5 QR" => fn ->
          matrix = random_matrix(5, 5)
          Matrix.qr_decomposition(matrix)
        end,
        "8x8 QR" => fn ->
          matrix = random_matrix(8, 8)
          Matrix.qr_decomposition(matrix)
        end,
        "10x10 QR" => fn ->
          matrix = random_matrix(10, 10)
          Matrix.qr_decomposition(matrix)
        end
      },
      title: "QR Decomposition Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_qr_decomposition.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark vector operations" do
    Benchee.run(
      %{
        "10-dim dot product" => fn ->
          v1 = random_vector(10)
          v2 = random_vector(10)
          Matrix.dot_product(v1, v2)
        end,
        "100-dim dot product" => fn ->
          v1 = random_vector(100)
          v2 = random_vector(100)
          Matrix.dot_product(v1, v2)
        end,
        "1000-dim dot product" => fn ->
          v1 = random_vector(1000)
          v2 = random_vector(1000)
          Matrix.dot_product(v1, v2)
        end,
        "10-dim norm" => fn ->
          Matrix.norm(random_vector(10))
        end,
        "100-dim norm" => fn ->
          Matrix.norm(random_vector(100))
        end,
        "1000-dim norm" => fn ->
          Matrix.norm(random_vector(1000))
        end,
        "100-dim normalize" => fn ->
          Matrix.normalize(random_vector(100))
        end,
        "1000-dim normalize" => fn ->
          Matrix.normalize(random_vector(1000))
        end
      },
      title: "Vector Operations Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_vector_ops.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark matrix construction" do
    Benchee.run(
      %{
        "5x5 identity" => fn ->
          Matrix.identity(5)
        end,
        "10x10 identity" => fn ->
          Matrix.identity(10)
        end,
        "50x50 identity" => fn ->
          Matrix.identity(50)
        end,
        "100x100 identity" => fn ->
          Matrix.identity(100)
        end,
        "5x5 zeros" => fn ->
          Matrix.zeros(5, 5)
        end,
        "50x50 zeros" => fn ->
          Matrix.zeros(50, 50)
        end,
        "100x100 zeros" => fn ->
          Matrix.zeros(100, 100)
        end
      },
      title: "Matrix Construction Performance",
      time: 3,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_construction.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark transpose scaling" do
    Benchee.run(
      %{
        "5x5 transpose" => fn ->
          Matrix.transpose(random_matrix(5, 5))
        end,
        "10x10 transpose" => fn ->
          Matrix.transpose(random_matrix(10, 10))
        end,
        "50x50 transpose" => fn ->
          Matrix.transpose(random_matrix(50, 50))
        end,
        "100x100 transpose" => fn ->
          Matrix.transpose(random_matrix(100, 100))
        end,
        "10x100 rectangular" => fn ->
          Matrix.transpose(random_matrix(10, 100))
        end,
        "100x10 rectangular" => fn ->
          Matrix.transpose(random_matrix(100, 10))
        end
      },
      title: "Matrix Transpose Scaling",
      time: 3,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_transpose.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark matrix arithmetic" do
    sizes = [{5, 5}, {10, 10}, {25, 25}, {50, 50}]

    benchmark_data = Enum.flat_map(sizes, fn {m, n} ->
      a = random_matrix(m, n)
      b = random_matrix(m, n)

      [
        {"#{m}x#{n} add", fn -> Matrix.add(a, b) end},
        {"#{m}x#{n} subtract", fn -> Matrix.subtract(a, b) end},
        {"#{m}x#{n} scale(2.5)", fn -> Matrix.scale(a, 2.5) end}
      ]
    end)

    Benchee.run(
      Map.new(benchmark_data),
      title: "Matrix Arithmetic Operations",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_arithmetic.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark Frobenius norm and trace" do
    Benchee.run(
      %{
        "5x5 Frobenius" => fn ->
          Matrix.frobenius_norm(random_matrix(5, 5))
        end,
        "25x25 Frobenius" => fn ->
          Matrix.frobenius_norm(random_matrix(25, 25))
        end,
        "50x50 Frobenius" => fn ->
          Matrix.frobenius_norm(random_matrix(50, 50))
        end,
        "100x100 Frobenius" => fn ->
          Matrix.frobenius_norm(random_matrix(100, 100))
        end,
        "5x5 trace" => fn ->
          Matrix.trace(random_matrix(5, 5))
        end,
        "25x25 trace" => fn ->
          Matrix.trace(random_matrix(25, 25))
        end,
        "50x50 trace" => fn ->
          Matrix.trace(random_matrix(50, 50))
        end,
        "100x100 trace" => fn ->
          Matrix.trace(random_matrix(100, 100))
        end
      },
      title: "Matrix Norm and Trace Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_norm_trace.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases" do
    Benchee.run(
      %{
        "1x1 multiply" => fn ->
          Matrix.multiply([[5.0]], [[3.0]])
        end,
        "1x1 eigenvalues" => fn ->
          Matrix.eigenvalues([[5.0]])
        end,
        "1x1 QR" => fn ->
          Matrix.qr_decomposition([[5.0]])
        end,
        "Empty dimensions" => fn ->
          Matrix.dimensions([])
        end,
        "Empty transpose" => fn ->
          Matrix.transpose([])
        end,
        "Single element norm" => fn ->
          Matrix.norm([42.0])
        end,
        "Zero vector normalize" => fn ->
          Matrix.normalize([0.0, 0.0, 0.0])
        end
      },
      title: "Matrix Edge Case Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark combined bifurcation analysis workflow" do
    # Simulate typical bifurcation analysis workflow
    Benchee.run(
      %{
        "3x3 full analysis" => fn ->
          matrix = random_matrix(3, 3)
          Matrix.trace(matrix)
          Matrix.eigenvalues(matrix)
          Matrix.frobenius_norm(matrix)
        end,
        "5x5 full analysis" => fn ->
          matrix = random_matrix(5, 5)
          Matrix.trace(matrix)
          Matrix.eigenvalues(matrix)
          Matrix.frobenius_norm(matrix)
        end,
        "Jacobian analysis (3x3)" => fn ->
          jacobian = random_matrix(3, 3)
          {:ok, eigenvalues} = Matrix.eigenvalues(jacobian)
          # Check stability: all eigenvalues have negative real part
          Enum.all?(eigenvalues, fn %{real: r} -> r < 0 end)
        end,
        "Jacobian analysis (5x5)" => fn ->
          jacobian = random_matrix(5, 5)
          {:ok, eigenvalues} = Matrix.eigenvalues(jacobian)
          Enum.all?(eigenvalues, fn %{real: r} -> r < 0 end)
        end,
        "QR-based eigenvalue (4x4)" => fn ->
          matrix = random_matrix(4, 4)
          {q, r} = Matrix.qr_decomposition(matrix)
          Matrix.multiply(r, q)
        end
      },
      title: "Bifurcation Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/matrix_bifurcation_workflow.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end
