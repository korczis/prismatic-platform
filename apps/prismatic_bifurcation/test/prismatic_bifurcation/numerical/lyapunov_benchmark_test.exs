defmodule PrismaticBifurcation.Numerical.LyapunovBenchmarkTest do
  @moduledoc """
  ARCHER SUPREME Benchee performance tests for Lyapunov exponent module.

  Measures performance characteristics across different signal types,
  embedding parameters, and spectrum computation to establish baselines
  for chaos detection in bifurcation analysis.

  ## Benchmark Categories

  1. **Signal Length Scaling**: O(n) to O(n^2) complexity analysis
  2. **Chaotic System Types**: Logistic, Henon, Tent, Lorenz comparison
  3. **Spectrum Computation**: Dimensionality impact on performance
  4. **Phase Space Embedding**: Delay/dimension parameter effects
  5. **Noise Robustness**: Performance under noisy conditions

  ## HTML Output

  All benchmarks produce HTML reports at:
  `test/benchmarks/numerical/lyapunov_*.html`

  Quality Gate: ARCHER SUPREME DELTA Squad
  """
  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Numerical.Lyapunov

  @benchmark_output_dir "test/benchmarks/numerical"

  # Signal generators for chaotic systems

  defp logistic_map(length, r, x0 \\ 0.1) do
    Enum.reduce(1..(length - 1), [x0], fn _, [x | _] = acc ->
      [r * x * (1 - x) | acc]
    end)
    |> Enum.reverse()
  end

  defp henon_map(length, a \\ 1.4, b \\ 0.3, x0 \\ 0.0, y0 \\ 0.0) do
    Enum.reduce(1..(length - 1), [{x0, y0}], fn _, [{x, y} | _] = acc ->
      x_new = 1 - a * x * x + y
      y_new = b * x
      [{x_new, y_new} | acc]
    end)
    |> Enum.reverse()
    |> Enum.map(fn {x, _} -> x end)
  end

  defp tent_map(length, r \\ 2.0, x0 \\ 0.1) do
    Enum.reduce(1..(length - 1), [x0], fn _, [x | _] = acc ->
      x_new = if x < 0.5, do: r * x, else: r * (1 - x)
      [x_new | acc]
    end)
    |> Enum.reverse()
  end

  defp sinusoid_signal(length, frequency \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * frequency * i)
    end
  end

  defp lorenz_x_component(length, dt \\ 0.01) do
    # Simplified Lorenz system (x component only)
    sigma = 10.0
    rho = 28.0
    beta = 8.0 / 3.0

    Enum.reduce(1..(length - 1), [{1.0, 1.0, 1.0}], fn _, [{x, y, z} | _] = acc ->
      dx = sigma * (y - x)
      dy = x * (rho - z) - y
      dz = x * y - beta * z

      x_new = x + dx * dt
      y_new = y + dy * dt
      z_new = z + dz * dt

      [{x_new, y_new, z_new} | acc]
    end)
    |> Enum.reverse()
    |> Enum.map(fn {x, _, _} -> x end)
  end

  defp random_walk(length) do
    Enum.reduce(1..(length - 1), [0.0], fn _, [x | _] = acc ->
      step = :rand.uniform() * 2 - 1
      [x + step * 0.1 | acc]
    end)
    |> Enum.reverse()
  end

  defp noisy_logistic(length, r, noise_level) do
    logistic_map(length, r)
    |> Enum.map(fn x -> x + (:rand.uniform() - 0.5) * noise_level end)
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark Lyapunov estimation by signal length" do
    Benchee.run(
      %{
        "Lyapunov 200 samples" => fn ->
          Lyapunov.estimate(logistic_map(200, 3.9))
        end,
        "Lyapunov 500 samples" => fn ->
          Lyapunov.estimate(logistic_map(500, 3.9))
        end,
        "Lyapunov 1000 samples" => fn ->
          Lyapunov.estimate(logistic_map(1000, 3.9))
        end,
        "Lyapunov 2000 samples" => fn ->
          Lyapunov.estimate(logistic_map(2000, 3.9))
        end
      },
      title: "Lyapunov Exponent Estimation by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark Lyapunov estimation by chaotic system" do
    length = 500

    Benchee.run(
      %{
        "Logistic r=3.9" => fn ->
          Lyapunov.estimate(logistic_map(length, 3.9))
        end,
        "Logistic r=3.7" => fn ->
          Lyapunov.estimate(logistic_map(length, 3.7))
        end,
        "Henon map" => fn ->
          Lyapunov.estimate(henon_map(length))
        end,
        "Tent map" => fn ->
          Lyapunov.estimate(tent_map(length))
        end,
        "Lorenz system" => fn ->
          Lyapunov.estimate(lorenz_x_component(length))
        end
      },
      title: "Lyapunov Estimation by Chaotic System Type",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark Lyapunov spectrum computation" do
    signal = logistic_map(500, 3.9)

    Benchee.run(
      %{
        "Spectrum dim=2" => fn ->
          Lyapunov.spectrum(signal, 2)
        end,
        "Spectrum dim=3" => fn ->
          Lyapunov.spectrum(signal, 3)
        end,
        "Spectrum dim=4" => fn ->
          Lyapunov.spectrum(signal, 4)
        end,
        "Spectrum dim=5" => fn ->
          Lyapunov.spectrum(signal, 5)
        end
      },
      title: "Lyapunov Spectrum Computation by Dimension",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark time delay embedding" do
    signal = logistic_map(1000, 3.9)

    Benchee.run(
      %{
        "Embed dim=2, delay=1" => fn ->
          Lyapunov.time_delay_embedding(signal, 2, 1)
        end,
        "Embed dim=3, delay=1" => fn ->
          Lyapunov.time_delay_embedding(signal, 3, 1)
        end,
        "Embed dim=3, delay=5" => fn ->
          Lyapunov.time_delay_embedding(signal, 3, 5)
        end,
        "Embed dim=5, delay=3" => fn ->
          Lyapunov.time_delay_embedding(signal, 5, 3)
        end,
        "Embed dim=10, delay=1" => fn ->
          Lyapunov.time_delay_embedding(signal, 10, 1)
        end
      },
      title: "Time Delay Embedding Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark delay estimation" do
    Benchee.run(
      %{
        "Delay est 200 samples" => fn ->
          Lyapunov.estimate_delay(logistic_map(200, 3.9))
        end,
        "Delay est 500 samples" => fn ->
          Lyapunov.estimate_delay(logistic_map(500, 3.9))
        end,
        "Delay est 1000 samples" => fn ->
          Lyapunov.estimate_delay(logistic_map(1000, 3.9))
        end,
        "Delay est sinusoid" => fn ->
          Lyapunov.estimate_delay(sinusoid_signal(500))
        end,
        "Delay est Lorenz" => fn ->
          Lyapunov.estimate_delay(lorenz_x_component(500))
        end
      },
      title: "Delay Estimation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark embedding dimension estimation" do
    Benchee.run(
      %{
        "Dim est 200 samples" => fn ->
          Lyapunov.estimate_embedding_dimension(logistic_map(200, 3.9))
        end,
        "Dim est 500 samples" => fn ->
          Lyapunov.estimate_embedding_dimension(logistic_map(500, 3.9))
        end,
        "Dim est sinusoid" => fn ->
          Lyapunov.estimate_embedding_dimension(sinusoid_signal(300))
        end,
        "Dim est Henon" => fn ->
          Lyapunov.estimate_embedding_dimension(henon_map(300))
        end
      },
      title: "Embedding Dimension Estimation Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark noisy signal estimation" do
    Benchee.run(
      %{
        "Clean logistic" => fn ->
          Lyapunov.estimate(logistic_map(500, 3.9))
        end,
        "Noise 0.01" => fn ->
          Lyapunov.estimate(noisy_logistic(500, 3.9, 0.01))
        end,
        "Noise 0.05" => fn ->
          Lyapunov.estimate(noisy_logistic(500, 3.9, 0.05))
        end,
        "Noise 0.1" => fn ->
          Lyapunov.estimate(noisy_logistic(500, 3.9, 0.1))
        end
      },
      title: "Lyapunov Estimation with Noise",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark chaos vs stability comparison" do
    length = 500

    Benchee.run(
      %{
        "Chaotic logistic r=3.9" => fn ->
          Lyapunov.estimate(logistic_map(length, 3.9))
        end,
        "Edge of chaos r=3.57" => fn ->
          Lyapunov.estimate(logistic_map(length, 3.57))
        end,
        "Periodic r=3.2" => fn ->
          Lyapunov.estimate(logistic_map(length, 3.2))
        end,
        "Stable sinusoid" => fn ->
          Lyapunov.estimate(sinusoid_signal(length))
        end,
        "Random walk" => fn ->
          Lyapunov.estimate(random_walk(length))
        end
      },
      title: "Lyapunov: Chaos vs Stability Comparison",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark complete bifurcation chaos analysis workflow" do
    Benchee.run(
      %{
        "Full workflow 500 samples" => fn ->
          signal = logistic_map(500, 3.9)
          _delay = Lyapunov.estimate_delay(signal)
          _dim = Lyapunov.estimate_embedding_dimension(signal)
          {:ok, _lambda} = Lyapunov.estimate(signal)
        end,
        "Full workflow 1000 samples" => fn ->
          signal = logistic_map(1000, 3.9)
          _delay = Lyapunov.estimate_delay(signal)
          _dim = Lyapunov.estimate_embedding_dimension(signal)
          {:ok, _lambda} = Lyapunov.estimate(signal)
        end,
        "Spectrum workflow dim=3" => fn ->
          signal = logistic_map(500, 3.9)
          {:ok, _exponents} = Lyapunov.spectrum(signal, 3)
        end,
        "Multi-system comparison" => fn ->
          logistic = logistic_map(300, 3.9)
          henon = henon_map(300)

          {:ok, _l1} = Lyapunov.estimate(logistic)
          {:ok, _l2} = Lyapunov.estimate(henon)
        end
      },
      title: "Bifurcation Chaos Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark custom options" do
    signal = logistic_map(500, 3.9)

    Benchee.run(
      %{
        "Default options" => fn ->
          Lyapunov.estimate(signal)
        end,
        "Custom dim=3" => fn ->
          Lyapunov.estimate(signal, embedding_dim: 3)
        end,
        "Custom delay=5" => fn ->
          Lyapunov.estimate(signal, delay: 5)
        end,
        "Custom evolution=20" => fn ->
          Lyapunov.estimate(signal, evolution_time: 20)
        end,
        "All custom" => fn ->
          Lyapunov.estimate(signal, embedding_dim: 3, delay: 3, evolution_time: 15)
        end
      },
      title: "Lyapunov Estimation with Custom Options",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases" do
    Benchee.run(
      %{
        "Constant signal" => fn ->
          Lyapunov.estimate(List.duplicate(1.0, 200))
        end,
        "Linear signal" => fn ->
          Lyapunov.estimate(Enum.map(1..200, &(&1 * 1.0)))
        end,
        "Very short signal" => fn ->
          Lyapunov.estimate(logistic_map(50, 3.9))
        end,
        "Embed empty" => fn ->
          Lyapunov.time_delay_embedding([], 3, 1)
        end,
        "Delay very short" => fn ->
          Lyapunov.estimate_delay([1.0, 2.0, 3.0])
        end
      },
      title: "Lyapunov Edge Case Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_benchmark.html"},
        Benchee.Formatters.Console
      ],
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark Matrix integration for Lyapunov computation" do
    # Test the Matrix module operations used in Lyapunov spectrum computation
    alias PrismaticBifurcation.Numerical.Matrix

    Benchee.run(
      %{
        "QR decomposition 3x3" => fn ->
          matrix = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 10.0]]
          Matrix.qr_decomposition(matrix)
        end,
        "QR decomposition 5x5" => fn ->
          matrix = for i <- 1..5, do: (for j <- 1..5, do: i * j * 1.0)
          Matrix.qr_decomposition(matrix)
        end,
        "Eigenvalues 2x2" => fn ->
          Matrix.eigenvalues([[4.0, 1.0], [2.0, 3.0]])
        end,
        "Eigenvalues 3x3" => fn ->
          Matrix.eigenvalues([[1.0, 2.0, 3.0], [0.0, 4.0, 5.0], [0.0, 0.0, 6.0]])
        end,
        "Matrix multiply 3x3" => fn ->
          a = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]]
          Matrix.multiply(a, a)
        end
      },
      title: "Matrix Operations for Lyapunov Computation",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_matrix_benchmark.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark scaling analysis" do
    # Analyze computational complexity scaling
    Benchee.run(
      %{
        "n=100" => fn ->
          Lyapunov.estimate(logistic_map(100, 3.9))
        end,
        "n=200" => fn ->
          Lyapunov.estimate(logistic_map(200, 3.9))
        end,
        "n=400" => fn ->
          Lyapunov.estimate(logistic_map(400, 3.9))
        end,
        "n=800" => fn ->
          Lyapunov.estimate(logistic_map(800, 3.9))
        end,
        "n=1600" => fn ->
          Lyapunov.estimate(logistic_map(1600, 3.9))
        end
      },
      title: "Lyapunov Estimation Scaling Analysis",
      time: 8,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_scaling_benchmark.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark spectrum scaling by dimension" do
    signal = logistic_map(600, 3.9)

    Benchee.run(
      %{
        "Spectrum dim=2" => fn ->
          Lyapunov.spectrum(signal, 2)
        end,
        "Spectrum dim=3" => fn ->
          Lyapunov.spectrum(signal, 3)
        end,
        "Spectrum dim=4" => fn ->
          Lyapunov.spectrum(signal, 4)
        end,
        "Spectrum dim=5" => fn ->
          Lyapunov.spectrum(signal, 5)
        end,
        "Spectrum dim=6" => fn ->
          Lyapunov.spectrum(signal, 6)
        end
      },
      title: "Lyapunov Spectrum Dimension Scaling",
      time: 6,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/numerical/lyapunov_spectrum_scaling.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks/numerical")
    :ok
  end
end
