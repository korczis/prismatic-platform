# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Benchee Nx integration tests — synthetic test data.
# credo:disable-for-this-file Credo.Check.Readability.SpaceAroundOperators
# Why: Nx benchmark test — math notation operator spacing reflects tensor algebra.
defmodule PrismaticBifurcation.Mathematical.NxIntegrationBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Nx tensor library integration.

  Measures performance characteristics across:
  - Different matrix sizes (2D to high-dimensional)
  - Batch processing scalability
  - Backend comparison (binary vs EXLA)
  - Numerical precision trade-offs
  - Parameter grid resolution scaling
  """
  use ExUnit.Case, async: true  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Mathematical.NxIntegration

  # Skip benchmarks if Nx not available
  @moduletag :benchmark
  @moduletag :nx_required

  setup_all do
    unless NxIntegration.available?() do
      raise "Nx not available - skipping benchmarks"
    end
    File.mkdir_p!("test/benchmarks")
    :ok
  end

  # Matrix generators
  defp generate_symmetric_matrix(n) do
    base = for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        :rand.uniform() - 0.5
      end
    end

    # Make symmetric
    for i <- 0..(n-1) do
      for j <- 0..(n-1) do
        if i <= j do
          Enum.at(Enum.at(base, i), j)
        else
          Enum.at(Enum.at(base, j), i)
        end
      end
    end
  end

  defp generate_stable_matrix(n) do
    # Create diagonally dominant negative matrix (stable)
    for i <- 0..(n-1) do
      for j <- 0..(n-1) do
        if i == j do
          -(n + :rand.uniform())  # Strong negative diagonal
        else
          :rand.uniform() * 0.1   # Small off-diagonal
        end
      end
    end
  end

  defp generate_batch(batch_size, n) do
    for _ <- 1..batch_size, do: generate_symmetric_matrix(n)
  end

  @tag timeout: 90_000
  test "benchmark eigenvalue computation by matrix size" do
    matrix_sizes = [
      {"2x2 matrix", 2},
      {"5x5 matrix", 5},
      {"10x10 matrix", 10},
      {"20x20 matrix", 20},
      {"50x50 matrix", 50}
    ]

    benchmark_data = for {name, n} <- matrix_sizes do
      matrix = generate_symmetric_matrix(n)
      {name, fn -> NxIntegration.compute_eigenvalues_batch([matrix]) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Eigenvalue Computation by Matrix Size",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_eigenvalue_by_size.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark batch eigenvalue computation scaling" do
    batch_configs = [
      {"Batch 1", 1},
      {"Batch 5", 5},
      {"Batch 10", 10},
      {"Batch 25", 25},
      {"Batch 50", 50},
      {"Batch 100", 100}
    ]

    benchmark_data = for {name, batch_size} <- batch_configs do
      batch = generate_batch(batch_size, 5)  # 5x5 matrices
      {name, fn -> NxIntegration.compute_eigenvalues_batch(batch) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Batch Eigenvalue Computation Scaling",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_batch_scaling.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark precision comparison" do
    matrix = generate_symmetric_matrix(10)

    Benchee.run(
      %{
        "f32 precision" => fn ->
          NxIntegration.compute_eigenvalues_batch([matrix], precision: :f32)
        end,
        "f64 precision" => fn ->
          NxIntegration.compute_eigenvalues_batch([matrix], precision: :f64)
        end
      },
      title: "Numerical Precision Comparison",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_precision_comparison.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 120_000
  test "benchmark parallel stability analysis by grid resolution" do
    system_fn = fn params ->
      mu = params[:mu]
      beta = params[:beta]
      [[mu, -beta], [beta, mu]]
    end

    resolution_configs = [
      {"5x5 grid (25 pts)", %{mu: {-1.0, 1.0, 5}, beta: {0.0, 2.0, 5}}},
      {"10x10 grid (100 pts)", %{mu: {-1.0, 1.0, 10}, beta: {0.0, 2.0, 10}}},
      {"20x20 grid (400 pts)", %{mu: {-1.0, 1.0, 20}, beta: {0.0, 2.0, 20}}},
      {"50x50 grid (2500 pts)", %{mu: {-1.0, 1.0, 50}, beta: {0.0, 2.0, 50}}}
    ]

    benchmark_data = for {name, grid} <- resolution_configs do
      {name, fn -> NxIntegration.parallel_stability_analysis(grid, system_fn) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Parallel Stability Analysis by Grid Resolution",
      time: 6,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_stability_grid_scaling.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark stability analysis chunk sizes" do
    system_fn = fn params ->
      mu = params[:mu]
      beta = params[:beta]
      [[mu, -beta], [beta, mu]]
    end

    grid = %{mu: {-1.0, 1.0, 20}, beta: {0.0, 2.0, 20}}

    Benchee.run(
      %{
        "Chunk size 10" => fn ->
          NxIntegration.parallel_stability_analysis(grid, system_fn, chunk_size: 10)
        end,
        "Chunk size 50" => fn ->
          NxIntegration.parallel_stability_analysis(grid, system_fn, chunk_size: 50)
        end,
        "Chunk size 100" => fn ->
          NxIntegration.parallel_stability_analysis(grid, system_fn, chunk_size: 100)
        end,
        "Chunk size 400" => fn ->
          NxIntegration.parallel_stability_analysis(grid, system_fn, chunk_size: 400)
        end
      },
      title: "Stability Analysis Chunk Size Comparison",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_chunk_size_comparison.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 120_000
  test "benchmark high-dimensional analysis methods" do
    sizes_and_methods = [
      {"20D power iteration", 20, :power_iteration},
      {"20D lanczos", 20, :lanczos},
      {"50D power iteration", 50, :power_iteration},
      {"50D lanczos", 50, :lanczos}
    ]

    benchmark_data = for {name, n, method} <- sizes_and_methods do
      matrix = generate_stable_matrix(n)
      {name, fn ->
        NxIntegration.analyze_high_dimensional(matrix, max_eigenvalues: 5, method: method)
      end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "High-Dimensional Analysis Methods Comparison",
      time: 6,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_high_dimensional_methods.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark Jacobian computation by system size" do
    system_2d = fn point, _params ->
      [x, y] = point
      [x * x - y, y * y + x]
    end

    system_3d = fn point, _params ->
      [x, y, z] = point
      [x * x - y, y * y + z, z * z - x]
    end

    system_5d = fn point, _params ->
      [a, b, c, d, e] = point
      [a * b - c, b * c - d, c * d - e, d * e - a, e * a - b]
    end

    Benchee.run(
      %{
        "2D system" => fn ->
          NxIntegration.compute_jacobian_tensor(system_2d, [1.0, 1.0], %{})
        end,
        "3D system" => fn ->
          NxIntegration.compute_jacobian_tensor(system_3d, [1.0, 1.0, 1.0], %{})
        end,
        "5D system" => fn ->
          NxIntegration.compute_jacobian_tensor(system_5d, [1.0, 1.0, 1.0, 1.0, 1.0], %{})
        end
      },
      title: "Jacobian Computation by System Size",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_jacobian_by_size.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark stability diagram resolution scaling" do
    system_fn = fn params ->
      mu = params[:mu]
      beta = params[:beta]
      [[mu, -beta], [beta, mu]]
    end

    resolutions = [
      {"Resolution 10", 10},
      {"Resolution 25", 25},
      {"Resolution 50", 50}
    ]

    benchmark_data = for {name, res} <- resolutions do
      {name, fn ->
        NxIntegration.create_stability_diagram(
          system_fn,
          %{mu: {-1.0, 1.0}, beta: {0.0, 2.0}},
          resolution: res
        )
      end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Stability Diagram Resolution Scaling",
      time: 6,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_diagram_resolution.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "memory usage for large batch operations" do
    large_batches = [
      {"100 matrices (5x5)", generate_batch(100, 5)},
      {"500 matrices (3x3)", generate_batch(500, 3)},
      {"1000 matrices (2x2)", generate_batch(1000, 2)}
    ]

    benchmark_data = for {name, batch} <- large_batches do
      {name, fn -> NxIntegration.compute_eigenvalues_batch(batch) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Memory Usage for Large Batch Operations",
      time: 5,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_memory_large_batch.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 60_000
  test "benchmark availability and backend checks" do
    Benchee.run(
      %{
        "available?/0" => fn ->
          NxIntegration.available?()
        end,
        "gpu_available?/0" => fn ->
          NxIntegration.gpu_available?()
        end,
        "optimal_backend/0" => fn ->
          NxIntegration.optimal_backend()
        end
      },
      title: "Backend Check Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_backend_checks.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark eigenvalue sorting options" do
    batch = generate_batch(50, 5)

    Benchee.run(
      %{
        "With sorting (default)" => fn ->
          NxIntegration.compute_eigenvalues_batch(batch, sort: true)
        end,
        "Without sorting" => fn ->
          NxIntegration.compute_eigenvalues_batch(batch, sort: false)
        end
      },
      title: "Eigenvalue Sorting Impact",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_sorting_impact.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag timeout: 90_000
  test "benchmark matrix characteristics impact" do
    n = 10
    identity = for i <- 0..(n - 1), do: for(j <- 0..(n - 1), do: if(i == j, do: 1.0, else: 0.0))
    diagonal = for i <- 0..(n - 1), do: for(j <- 0..(n - 1), do: if(i == j, do: :rand.uniform() * 10, else: 0.0))
    sparse = for i <- 0..(n - 1), do: for(j <- 0..(n - 1), do: if(:rand.uniform() < 0.2, do: :rand.uniform(), else: 0.0))
    dense = generate_symmetric_matrix(n)

    Benchee.run(
      %{
        "Identity matrix" => fn ->
          NxIntegration.compute_eigenvalues_batch([identity])
        end,
        "Diagonal matrix" => fn ->
          NxIntegration.compute_eigenvalues_batch([diagonal])
        end,
        "Sparse matrix" => fn ->
          NxIntegration.compute_eigenvalues_batch([sparse])
        end,
        "Dense symmetric" => fn ->
          NxIntegration.compute_eigenvalues_batch([dense])
        end
      },
      title: "Matrix Characteristics Impact on Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/nx_matrix_characteristics.html"},
        Benchee.Formatters.Console
      ]
    )
  end
end
