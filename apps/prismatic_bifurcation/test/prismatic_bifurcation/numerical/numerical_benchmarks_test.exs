defmodule PrismaticBifurcation.Numerical.NumericalBenchmarksTest do
  @moduledoc """
  Comprehensive benchmarks for numerical modules in prismatic_bifurcation.

  Tests performance and regression thresholds for:
  - Matrix operations (eigenvalues, QR decomposition, SVD)
  - Hilbert transform
  - Takens embedding with FNN algorithm
  - Poincare section computation

  ARCHER SUPREME: Performance benchmarks with tactical precision.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Numerical.{
    Matrix,
    Hilbert,
    TakensEmbedding,
    Poincare
  }

  @moduletag :benchmark
  @moduletag timeout: 120_000

  # Performance thresholds in microseconds
  @thresholds %{
    matrix_eigenvalues_5x5: 5_000,
    matrix_eigenvalues_10x10: 20_000,
    matrix_qr_5x5: 2_000,
    matrix_qr_10x10: 10_000,
    matrix_qr_20x20: 50_000,
    hilbert_256: 10_000,
    hilbert_1024: 50_000,
    hilbert_4096: 200_000,
    takens_embedding_256: 5_000,
    takens_embedding_1024: 20_000,
    takens_fnn_256: 30_000,
    takens_fnn_1024: 150_000,
    poincare_section_256: 10_000,
    poincare_section_1024: 50_000,
    poincare_fixed_points: 20_000,
    poincare_bifurcation_diagram: 100_000
  }

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp generate_random_matrix(n) do
    for _ <- 1..n do
      for _ <- 1..n, do: :rand.uniform() * 2 - 1
    end
  end

  defp generate_symmetric_matrix(n) do
    base = generate_random_matrix(n)

    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        (Enum.at(Enum.at(base, i), j) + Enum.at(Enum.at(base, j), i)) / 2
      end
    end
  end

  defp generate_sinusoidal_signal(length, frequency \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * frequency * i) +
        0.1 * :math.sin(2 * :math.pi() * 3 * frequency * i)
    end
  end

  defp generate_lorenz_trajectory(length, dt \\ 0.01) do
    # Lorenz system parameters
    sigma = 10.0
    rho = 28.0
    beta = 8.0 / 3.0

    initial = [1.0, 1.0, 1.0]

    Enum.reduce(1..(length - 1), [initial], fn _, [[x, y, z] | _] = acc ->
      dx = sigma * (y - x)
      dy = x * (rho - z) - y
      dz = x * y - beta * z

      new_state = [x + dx * dt, y + dy * dt, z + dz * dt]
      [new_state | acc]
    end)
    |> Enum.reverse()
  end

  defp measure_time(fun) do
    {time_us, result} = :timer.tc(fun)
    {time_us, result}
  end

  defp benchmark(name, fun, iterations \\ 10) do
    # Warmup
    for _ <- 1..3, do: fun.()

    # Measure
    times =
      for _ <- 1..iterations do
        {time, _} = measure_time(fun)
        time
      end

    mean = Enum.sum(times) / length(times)
    min_time = Enum.min(times)
    max_time = Enum.max(times)

    variance =
      times
      |> Enum.map(fn t -> :math.pow(t - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(times))

    std = :math.sqrt(variance)

    %{
      name: name,
      mean_us: round(mean),
      min_us: min_time,
      max_us: max_time,
      std_us: round(std),
      iterations: iterations
    }
  end

  # ============================================================================
  # Matrix Operations Benchmarks
  # ============================================================================

  describe "Matrix Eigenvalue Benchmarks" do
    @tag :benchmark
    test "5x5 matrix eigenvalue computation meets threshold" do
      matrix = generate_symmetric_matrix(5)

      result =
        benchmark("matrix_eigenvalues_5x5", fn ->
          Matrix.eigenvalues(matrix)
        end)

      threshold = @thresholds.matrix_eigenvalues_5x5

      IO.puts(
        "\n5x5 Eigenvalues: #{result.mean_us}us (threshold: #{threshold}us, std: #{result.std_us}us)"
      )

      assert result.mean_us < threshold,
             "5x5 eigenvalue computation took #{result.mean_us}us, threshold is #{threshold}us"
    end

    @tag :benchmark
    test "10x10 matrix eigenvalue computation meets threshold" do
      matrix = generate_symmetric_matrix(10)

      result =
        benchmark("matrix_eigenvalues_10x10", fn ->
          Matrix.eigenvalues(matrix)
        end)

      threshold = @thresholds.matrix_eigenvalues_10x10

      IO.puts(
        "\n10x10 Eigenvalues: #{result.mean_us}us (threshold: #{threshold}us, std: #{result.std_us}us)"
      )

      assert result.mean_us < threshold,
             "10x10 eigenvalue computation took #{result.mean_us}us, threshold is #{threshold}us"
    end

    @tag :benchmark
    test "eigenvalue computation scales reasonably" do
      sizes = [3, 5, 8, 10]

      times =
        for n <- sizes do
          matrix = generate_symmetric_matrix(n)

          result =
            benchmark("eigenvalues_#{n}x#{n}", fn ->
              Matrix.eigenvalues(matrix)
            end)

          {n, result.mean_us}
        end

      IO.puts("\nEigenvalue scaling:")

      for {n, time} <- times do
        IO.puts("  #{n}x#{n}: #{time}us")
      end

      # Check O(n^3) scaling approximately
      [{n1, t1}, {n2, t2} | _] = times
      ratio = t2 / max(t1, 1)
      expected_ratio = :math.pow(n2 / n1, 3)
      # Allow 5x tolerance
      assert ratio < expected_ratio * 5
    end
  end

  describe "Matrix QR Decomposition Benchmarks" do
    @tag :benchmark
    test "5x5 QR decomposition meets threshold" do
      matrix = generate_random_matrix(5)

      result =
        benchmark("matrix_qr_5x5", fn ->
          Matrix.qr_decomposition(matrix)
        end)

      threshold = @thresholds.matrix_qr_5x5
      IO.puts("\n5x5 QR: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "10x10 QR decomposition meets threshold" do
      matrix = generate_random_matrix(10)

      result =
        benchmark("matrix_qr_10x10", fn ->
          Matrix.qr_decomposition(matrix)
        end)

      threshold = @thresholds.matrix_qr_10x10
      IO.puts("\n10x10 QR: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "20x20 QR decomposition meets threshold" do
      matrix = generate_random_matrix(20)

      result =
        benchmark("matrix_qr_20x20", fn ->
          Matrix.qr_decomposition(matrix)
        end)

      threshold = @thresholds.matrix_qr_20x20
      IO.puts("\n20x20 QR: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "QR reconstruction accuracy" do
      matrix = generate_random_matrix(5)

      {:ok, %{q: q, r: r}} = Matrix.qr_decomposition(matrix)

      # Reconstruct A = QR
      reconstructed = Matrix.multiply(q, r)

      # Check Frobenius norm of difference
      diff = Matrix.subtract(matrix, reconstructed)
      {:ok, frobenius} = Matrix.frobenius_norm(diff)

      IO.puts("\nQR reconstruction error (Frobenius norm): #{frobenius}")
      assert frobenius < 1.0e-10, "QR reconstruction error too large: #{frobenius}"
    end
  end

  describe "Matrix SVD Approximation Benchmarks" do
    @tag :benchmark
    test "truncated SVD for top-k singular values" do
      matrix = generate_random_matrix(20)

      result =
        benchmark("svd_truncated_20x20_k5", fn ->
          Matrix.truncated_svd(matrix, 5)
        end)

      IO.puts("\n20x20 Truncated SVD (k=5): #{result.mean_us}us")
      # Should be faster than full SVD
      assert result.mean_us < 100_000
    end
  end

  # ============================================================================
  # Hilbert Transform Benchmarks
  # ============================================================================

  describe "Hilbert Transform Benchmarks" do
    @tag :benchmark
    test "256-sample Hilbert transform meets threshold" do
      signal = generate_sinusoidal_signal(256)

      result =
        benchmark("hilbert_256", fn ->
          Hilbert.transform(signal)
        end)

      threshold = @thresholds.hilbert_256
      IO.puts("\n256-sample Hilbert: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "1024-sample Hilbert transform meets threshold" do
      signal = generate_sinusoidal_signal(1024)

      result =
        benchmark("hilbert_1024", fn ->
          Hilbert.transform(signal)
        end)

      threshold = @thresholds.hilbert_1024
      IO.puts("\n1024-sample Hilbert: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "4096-sample Hilbert transform meets threshold" do
      signal = generate_sinusoidal_signal(4096)

      result =
        benchmark("hilbert_4096", fn ->
          Hilbert.transform(signal)
        end)

      threshold = @thresholds.hilbert_4096
      IO.puts("\n4096-sample Hilbert: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "Hilbert transform scaling is O(n log n)" do
      sizes = [128, 256, 512, 1024, 2048]

      times =
        for n <- sizes do
          signal = generate_sinusoidal_signal(n)

          result =
            benchmark("hilbert_#{n}", fn ->
              Hilbert.transform(signal)
            end)

          {n, result.mean_us}
        end

      IO.puts("\nHilbert transform scaling:")

      for {n, time} <- times do
        IO.puts("  #{n} samples: #{time}us")
      end

      # Verify O(n log n) scaling
      [{n1, t1}, {n2, t2} | _] = times
      ratio = t2 / max(t1, 1)
      # n log n ratio
      expected_ratio = n2 * :math.log2(n2) / (n1 * :math.log2(n1))
      # Allow 3x tolerance
      assert ratio < expected_ratio * 3
    end

    @tag :benchmark
    test "instantaneous phase extraction" do
      signal = generate_sinusoidal_signal(1024)

      result =
        benchmark("hilbert_phase_1024", fn ->
          case Hilbert.transform(signal) do
            {:ok, analytic} ->
              Hilbert.instantaneous_phase(analytic)

            _ ->
              {:error, :transform_failed}
          end
        end)

      IO.puts("\n1024-sample phase extraction: #{result.mean_us}us")
      assert result.mean_us < 60_000
    end
  end

  # ============================================================================
  # Takens Embedding Benchmarks
  # ============================================================================

  describe "Takens Embedding Benchmarks" do
    @tag :benchmark
    test "256-sample embedding meets threshold" do
      signal = generate_sinusoidal_signal(256)

      result =
        benchmark("takens_embedding_256", fn ->
          TakensEmbedding.embed(signal, embedding_dim: 3, delay: 10)
        end)

      threshold = @thresholds.takens_embedding_256
      IO.puts("\n256-sample Takens embedding: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "1024-sample embedding meets threshold" do
      signal = generate_sinusoidal_signal(1024)

      result =
        benchmark("takens_embedding_1024", fn ->
          TakensEmbedding.embed(signal, embedding_dim: 3, delay: 10)
        end)

      threshold = @thresholds.takens_embedding_1024
      IO.puts("\n1024-sample Takens embedding: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "FNN algorithm for 256 samples meets threshold" do
      signal = generate_sinusoidal_signal(256)

      result =
        benchmark("takens_fnn_256", fn ->
          TakensEmbedding.estimate_embedding_dimension(signal, method: :fnn)
        end)

      threshold = @thresholds.takens_fnn_256
      IO.puts("\n256-sample FNN: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "FNN algorithm for 1024 samples meets threshold" do
      signal = generate_sinusoidal_signal(1024)

      result =
        benchmark("takens_fnn_1024", fn ->
          TakensEmbedding.estimate_embedding_dimension(signal, method: :fnn)
        end)

      threshold = @thresholds.takens_fnn_1024
      IO.puts("\n1024-sample FNN: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "delay estimation via mutual information" do
      signal = generate_sinusoidal_signal(512)

      result =
        benchmark("takens_delay_mi_512", fn ->
          TakensEmbedding.estimate_delay(signal, method: :mutual_information)
        end)

      IO.puts("\n512-sample delay estimation (MI): #{result.mean_us}us")
      assert result.mean_us < 50_000
    end

    @tag :benchmark
    test "embedding dimension estimation via correlation dimension" do
      signal = generate_sinusoidal_signal(512)

      result =
        benchmark("takens_corr_dim_512", fn ->
          TakensEmbedding.estimate_embedding_dimension(signal, method: :correlation_dimension)
        end)

      IO.puts("\n512-sample correlation dimension: #{result.mean_us}us")
      assert result.mean_us < 100_000
    end
  end

  # ============================================================================
  # Poincare Section Benchmarks
  # ============================================================================

  describe "Poincare Section Benchmarks" do
    @tag :benchmark
    test "256-point trajectory section computation meets threshold" do
      trajectory = generate_lorenz_trajectory(256)
      section = Poincare.define_section(:coordinate, %{index: 2, value: 25.0})

      result =
        benchmark("poincare_section_256", fn ->
          Poincare.find_intersections(trajectory, section)
        end)

      threshold = @thresholds.poincare_section_256
      IO.puts("\n256-point Poincare section: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "1024-point trajectory section computation meets threshold" do
      trajectory = generate_lorenz_trajectory(1024)
      section = Poincare.define_section(:coordinate, %{index: 2, value: 25.0})

      result =
        benchmark("poincare_section_1024", fn ->
          Poincare.find_intersections(trajectory, section)
        end)

      threshold = @thresholds.poincare_section_1024
      IO.puts("\n1024-point Poincare section: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "fixed point analysis meets threshold" do
      # Periodic trajectory for fixed point analysis
      trajectory =
        for i <- 0..499 do
          [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      result =
        benchmark("poincare_fixed_points", fn ->
          Poincare.find_fixed_points(trajectory, section)
        end)

      threshold = @thresholds.poincare_fixed_points
      IO.puts("\nPoincare fixed points: #{result.mean_us}us (threshold: #{threshold}us)")

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "bifurcation diagram computation meets threshold" do
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      generator = fn r ->
        Enum.reduce(1..199, [[0.1]], fn _, [[x | _] = acc] ->
          [[r * x * (1 - x) | acc]]
        end)
        |> hd()
        |> Enum.reverse()
        |> Enum.map(&[&1])
      end

      result =
        benchmark("poincare_bifurcation_diagram", fn ->
          Poincare.bifurcation_diagram(generator, section, {2.5, 4.0, 20})
        end)

      threshold = @thresholds.poincare_bifurcation_diagram

      IO.puts(
        "\nPoincare bifurcation diagram: #{result.mean_us}us (threshold: #{threshold}us)"
      )

      assert result.mean_us < threshold
    end

    @tag :benchmark
    test "return time statistics computation" do
      trajectory =
        for i <- 0..999 do
          [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      result =
        benchmark("poincare_return_times", fn ->
          Poincare.return_time_statistics(trajectory, section)
        end)

      IO.puts("\nPoincare return time statistics: #{result.mean_us}us")
      assert result.mean_us < 30_000
    end

    @tag :benchmark
    test "winding number computation" do
      trajectory =
        for i <- 0..999 do
          [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      result =
        benchmark("poincare_winding_number", fn ->
          Poincare.winding_number(trajectory, section)
        end)

      IO.puts("\nPoincare winding number: #{result.mean_us}us")
      assert result.mean_us < 30_000
    end
  end

  # ============================================================================
  # Regression Test Suite
  # ============================================================================

  describe "Performance Regression Tests" do
    @tag :benchmark
    test "all critical operations within 2x of threshold" do
      results = []

      # Matrix eigenvalues
      matrix_5x5 = generate_symmetric_matrix(5)

      result =
        benchmark("regression_eigenvalues", fn ->
          Matrix.eigenvalues(matrix_5x5)
        end)

      results = [{:eigenvalues_5x5, result.mean_us, @thresholds.matrix_eigenvalues_5x5} | results]

      # Hilbert transform
      signal_1024 = generate_sinusoidal_signal(1024)

      result =
        benchmark("regression_hilbert", fn ->
          Hilbert.transform(signal_1024)
        end)

      results = [{:hilbert_1024, result.mean_us, @thresholds.hilbert_1024} | results]

      # Takens embedding
      result =
        benchmark("regression_takens", fn ->
          TakensEmbedding.embed(signal_1024, embedding_dim: 3, delay: 10)
        end)

      results = [{:takens_1024, result.mean_us, @thresholds.takens_embedding_1024} | results]

      # Report all results
      IO.puts("\n=== REGRESSION TEST SUMMARY ===")

      for {name, actual, threshold} <- Enum.reverse(results) do
        ratio = actual / threshold
        status = if ratio <= 2.0, do: "PASS", else: "FAIL"
        IO.puts("#{status} #{name}: #{actual}us / #{threshold}us = #{Float.round(ratio, 2)}x")
      end

      # Assert all within 2x threshold
      for {name, actual, threshold} <- results do
        assert actual <= threshold * 2,
               "#{name} regression: #{actual}us > 2x threshold (#{threshold * 2}us)"
      end
    end
  end

  # ============================================================================
  # Memory Usage Tests
  # ============================================================================

  describe "Memory Usage Tests" do
    @tag :benchmark
    test "large matrix operations do not leak memory" do
      initial_memory = :erlang.memory(:total)

      # Perform many operations
      for _ <- 1..100 do
        matrix = generate_random_matrix(20)
        Matrix.eigenvalues(matrix)
        Matrix.qr_decomposition(matrix)
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase = final_memory - initial_memory
      # Allow max 10MB increase
      max_allowed = 10 * 1024 * 1024

      IO.puts("\nMemory usage after 100 matrix operations: #{div(memory_increase, 1024)}KB")
      assert memory_increase < max_allowed
    end

    @tag :benchmark
    test "large signal processing does not leak memory" do
      initial_memory = :erlang.memory(:total)

      for _ <- 1..50 do
        signal = generate_sinusoidal_signal(4096)
        Hilbert.transform(signal)
        TakensEmbedding.embed(signal, embedding_dim: 3, delay: 10)
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase = final_memory - initial_memory
      max_allowed = 20 * 1024 * 1024

      IO.puts("\nMemory usage after 50 signal operations: #{div(memory_increase, 1024)}KB")
      assert memory_increase < max_allowed
    end
  end
end
