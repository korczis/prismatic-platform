defmodule Mix.Tasks.MonteCarlo do
  @shortdoc "Run Monte Carlo simulations"
  @moduledoc """
  Run Monte Carlo simulations from the command line.

  ## Usage

      mix monte_carlo [mode] [options]

  ## Modes

  - `simulate` - Run basic Monte Carlo simulation (default)
  - `risk` - Calculate risk metrics (VaR, CVaR)
  - `sensitivity` - Run sensitivity analysis
  - `benchmark` - Run performance benchmarks

  ## Options

  ### Common Options

  - `--iterations`, `-n` - Number of iterations (default: 10000)
  - `--parallel`, `-p` - Enable parallel execution (default: true)
  - `--output`, `-o` - Output format: summary, json, full (default: summary)

  ### Distribution Options (simulate mode)

  - `--distribution`, `-d` - Distribution type: uniform, normal, beta, exponential, poisson, bernoulli
  - `--mean`, `-m` - Mean for normal distribution (default: 0)
  - `--std`, `-s` - Standard deviation for normal distribution (default: 1)
  - `--min` - Minimum for uniform distribution (default: 0)
  - `--max` - Maximum for uniform distribution (default: 1)
  - `--alpha` - Alpha parameter for beta distribution
  - `--beta` - Beta parameter for beta distribution
  - `--lambda` - Lambda parameter for exponential/poisson
  - `--prob` - Probability for bernoulli distribution

  ### Risk Options (risk mode)

  - `--var` - VaR confidence level (default: 0.95)
  - `--cvar` - CVaR confidence level (default: 0.95)

  ### Sensitivity Options (sensitivity mode)

  - `--param` - Parameter to vary
  - `--values` - Comma-separated values to test
  - `--range` - Range in start:end:step format

  ## Examples

      # Basic normal distribution simulation
      mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

      # Risk analysis
      mix monte_carlo risk --var 0.99 --iterations 50000

      # Sensitivity analysis
      mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

      # Run benchmarks
      mix monte_carlo benchmark

  """
  use Mix.Task

  alias PrismaticMonteCarlo, as: MonteCarlo

  @default_iterations 10_000

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.MonteCarlo.run(arg_1)
    result

    iex> Mix.Tasks.MonteCarlo.run(arg_2)
    result

    iex> Mix.Tasks.MonteCarlo.run(arg_3)
    result
  """
  def run(args) do
    # Start applications
    Mix.Task.run("app.start")

    {opts, args, _} =
      OptionParser.parse(args,
        aliases: [
          n: :iterations,
          p: :parallel,
          o: :output,
          d: :distribution,
          m: :mean,
          s: :std
        ],
        strict: [
          iterations: :integer,
          parallel: :boolean,
          output: :string,
          distribution: :string,
          mean: :float,
          std: :float,
          min: :float,
          max: :float,
          alpha: :float,
          beta: :float,
          lambda: :float,
          prob: :float,
          var: :float,
          cvar: :float,
          param: :string,
          values: :string,
          range: :string
        ]
      )

    mode = List.first(args) || "simulate"

    case mode do
      "simulate" -> run_simulate(opts)
      "risk" -> run_risk(opts)
      "sensitivity" -> run_sensitivity(opts)
      "benchmark" -> run_benchmark()
      _ -> Mix.shell().error("Unknown mode: #{mode}. Use: simulate, risk, sensitivity, benchmark")
    end
  end

  defp run_simulate(opts) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    parallel = Keyword.get(opts, :parallel, true)
    output = Keyword.get(opts, :output, "summary")
    distribution = Keyword.get(opts, :distribution, "normal") |> safe_to_atom()

    dist_opts = build_distribution_opts(distribution, opts)

    print_header("MONTE CARLO SIMULATION")
    Mix.shell().info("Distribution: #{distribution}")
    Mix.shell().info("Parameters: #{inspect(dist_opts)}")
    Mix.shell().info("Iterations: #{format_number(iterations)}")
    Mix.shell().info("Parallel: #{parallel}")
    Mix.shell().info("")

    simulation_fn = fn _i, _params ->
      MonteCarlo.sample(distribution, dist_opts)
    end

    start_time = System.monotonic_time(:millisecond)

    {:ok, result} =
      MonteCarlo.simulate(simulation_fn, %{}, iterations: iterations, parallel: parallel)

    duration = System.monotonic_time(:millisecond) - start_time

    output_results(result, duration, output)
  end

  defp run_risk(opts) do
    iterations = Keyword.get(opts, :iterations, 50_000)
    var_level = Keyword.get(opts, :var, 0.95)
    cvar_level = Keyword.get(opts, :cvar, 0.95)
    output = Keyword.get(opts, :output, "summary")

    print_header("RISK ANALYSIS")
    Mix.shell().info("Iterations: #{format_number(iterations)}")
    Mix.shell().info("VaR Level: #{var_level * 100}%")
    Mix.shell().info("CVaR Level: #{cvar_level * 100}%")
    Mix.shell().info("")

    # Portfolio simulation with multiple correlated returns
    portfolio_sim = fn _i, _params ->
      stock_return = MonteCarlo.sample(:normal, mean: 0.08, std: 0.20)
      bond_return = MonteCarlo.sample(:normal, mean: 0.04, std: 0.05)
      real_estate = MonteCarlo.sample(:normal, mean: 0.06, std: 0.12)

      # Balanced portfolio weights
      0.5 * stock_return + 0.3 * bond_return + 0.2 * real_estate
    end

    start_time = System.monotonic_time(:millisecond)

    {:ok, result} =
      MonteCarlo.simulate(portfolio_sim, %{}, iterations: iterations, parallel: true)

    var = MonteCarlo.value_at_risk(result.samples, var_level)
    cvar = MonteCarlo.expected_shortfall(result.samples, cvar_level)

    duration = System.monotonic_time(:millisecond) - start_time

    case output do
      "json" ->
        json_output = %{
          iterations: iterations,
          duration_ms: duration,
          statistics: result.statistics,
          risk_metrics: %{
            var: %{level: var_level, value: var},
            cvar: %{level: cvar_level, value: cvar}
          }
        }

        Mix.shell().info(json_encode!(json_output))

      _ ->
        stats = result.statistics
        print_divider()
        Mix.shell().info("RESULTS")
        print_divider()
        Mix.shell().info("Duration: #{duration}ms")
        Mix.shell().info("")
        Mix.shell().info("STATISTICS")
        Mix.shell().info("  Mean Return: #{format_percent(Map.get(stats, :mean))}")
        Mix.shell().info("  Volatility:  #{format_percent(Map.get(stats, :std_dev))}")
        Mix.shell().info("")
        Mix.shell().info("RISK METRICS")
        Mix.shell().info("  #{round(var_level * 100)}% VaR:  #{format_percent(var)}")
        Mix.shell().info("  #{round(cvar_level * 100)}% CVaR: #{format_percent(cvar)}")
        print_divider()
    end
  end

  defp run_sensitivity(opts) do
    iterations = Keyword.get(opts, :iterations, 5_000)
    param = Keyword.get(opts, :param, "volatility")
    output = Keyword.get(opts, :output, "summary")

    values =
      cond do
        Keyword.has_key?(opts, :values) ->
          Map.get(opts, :values)
          |> String.split(",")
          |> Enum.map(&String.to_float/1)

        Keyword.has_key?(opts, :range) ->
          [start_str, end_str, step_str] = String.split(Map.get(opts, :range), ":")
          start_val = String.to_float(start_str)
          end_val = String.to_float(end_str)
          step = String.to_float(step_str)

          Stream.iterate(start_val, &(&1 + step))
          |> Enum.take_while(&(&1 <= end_val))

        true ->
          [0.1, 0.15, 0.2, 0.25, 0.3]
      end

    print_header("SENSITIVITY ANALYSIS")
    Mix.shell().info("Parameter: #{param}")
    Mix.shell().info("Values: #{inspect(values)}")
    Mix.shell().info("Iterations per value: #{format_number(iterations)}")
    Mix.shell().info("")

    simulation_fn = fn _i, params ->
      MonteCarlo.sample(:normal, mean: 0.08, std: params.volatility)
    end

    start_time = System.monotonic_time(:millisecond)

    {:ok, results} =
      MonteCarlo.sensitivity_analysis(
        simulation_fn,
        %{volatility: 0.2},
        :volatility,
        values,
        iterations: iterations
      )

    duration = System.monotonic_time(:millisecond) - start_time

    case output do
      "json" ->
        json_output = %{
          parameter: param,
          values: values,
          iterations_per_value: iterations,
          duration_ms: duration,
          results:
            Enum.map(results, fn r ->
              percentiles = Map.get(r.statistics, :percentiles, %{})

              %{
                value: r.param_value,
                mean: Map.get(r.statistics, :mean),
                std_dev: Map.get(r.statistics, :std_dev),
                var_95: Map.get(percentiles, 5)
              }
            end)
        }

        Mix.shell().info(json_encode!(json_output))

      _ ->
        print_divider()
        Mix.shell().info("RESULTS (Duration: #{duration}ms)")
        print_divider()

        header =
          String.pad_trailing(param, 12) <>
            " │ " <>
            String.pad_trailing("Mean", 10) <>
            " │ " <>
            String.pad_trailing("Std Dev", 10) <>
            " │ " <>
            "VaR 95%"

        Mix.shell().info(header)

        Mix.shell().info(String.duplicate("─", 60))

        Enum.each(results, fn r ->
          stats = r.statistics
          percentiles = Map.get(stats, :percentiles, %{})

          row =
            String.pad_trailing("#{r.param_value}", 12) <>
              " │ " <>
              String.pad_trailing(format_percent(Map.get(stats, :mean)), 10) <>
              " │ " <>
              String.pad_trailing(format_percent(Map.get(stats, :std_dev)), 10) <>
              " │ " <>
              format_percent(Map.get(percentiles, 5))

          Mix.shell().info(row)
        end)

        print_divider()
    end
  end

  defp run_benchmark do
    print_header("MONTE CARLO BENCHMARKS")
    Mix.shell().info("Running performance benchmarks...")
    Mix.shell().info("")

    # Distribution sampling benchmark
    Mix.shell().info("1. Distribution Sampling (100,000 samples each)")
    distributions = [:uniform, :normal, :beta, :exponential, :poisson, :bernoulli]

    Enum.each(distributions, fn dist ->
      opts = distribution_defaults(dist)
      start_time = System.monotonic_time(:microsecond)

      for _ <- 1..100_000 do
        MonteCarlo.sample(dist, opts)
      end

      duration = System.monotonic_time(:microsecond) - start_time
      avg = duration / 100_000

      Mix.shell().info(
        "   #{String.pad_trailing(to_string(dist), 12)}: #{Float.round(avg, 2)}μs/sample"
      )
    end)

    Mix.shell().info("")

    # Batch sampling benchmark
    Mix.shell().info("2. Batch Sampling")
    batch_sizes = [100, 1_000, 10_000, 100_000]

    Enum.each(batch_sizes, fn size ->
      start_time = System.monotonic_time(:millisecond)
      MonteCarlo.sample_n(:normal, size, mean: 0, std: 1)
      duration = System.monotonic_time(:millisecond) - start_time
      Mix.shell().info("   #{String.pad_leading(format_number(size), 8)} samples: #{duration}ms")
    end)

    Mix.shell().info("")

    # Simulation benchmark
    Mix.shell().info("3. Simulation (10,000 iterations)")
    simulation_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 15) end

    start_seq = System.monotonic_time(:millisecond)
    MonteCarlo.simulate(simulation_fn, %{}, iterations: 10_000, parallel: false)
    seq_time = System.monotonic_time(:millisecond) - start_seq

    start_par = System.monotonic_time(:millisecond)
    MonteCarlo.simulate(simulation_fn, %{}, iterations: 10_000, parallel: true)
    par_time = System.monotonic_time(:millisecond) - start_par

    speedup = if par_time > 0, do: seq_time / par_time, else: 1.0

    Mix.shell().info("   Sequential: #{seq_time}ms")
    Mix.shell().info("   Parallel:   #{par_time}ms (#{Float.round(speedup, 1)}x speedup)")

    Mix.shell().info("")

    # Statistics benchmark
    Mix.shell().info("4. Statistics Computation")
    samples_10k = MonteCarlo.sample_n(:normal, 10_000, mean: 100, std: 15)

    start_stats = System.monotonic_time(:millisecond)
    MonteCarlo.compute_statistics(samples_10k)
    stats_time = System.monotonic_time(:millisecond) - start_stats

    start_var = System.monotonic_time(:millisecond)
    MonteCarlo.value_at_risk(samples_10k, 0.95)
    var_time = System.monotonic_time(:millisecond) - start_var

    start_cvar = System.monotonic_time(:millisecond)
    MonteCarlo.expected_shortfall(samples_10k, 0.95)
    cvar_time = System.monotonic_time(:millisecond) - start_cvar

    Mix.shell().info("   Statistics (10K): #{stats_time}ms")
    Mix.shell().info("   VaR (10K):        #{var_time}ms")
    Mix.shell().info("   CVaR (10K):       #{cvar_time}ms")

    print_divider()
    Mix.shell().info("Benchmark complete!")
  end

  # Helper functions

  defp build_distribution_opts(:uniform, opts) do
    [min: Keyword.get(opts, :min, 0.0), max: Keyword.get(opts, :max, 1.0)]
  end

  defp build_distribution_opts(:normal, opts) do
    [mean: Keyword.get(opts, :mean, 0.0), std: Keyword.get(opts, :std, 1.0)]
  end

  defp build_distribution_opts(:beta, opts) do
    [alpha: Keyword.get(opts, :alpha, 2.0), beta: Keyword.get(opts, :beta, 5.0)]
  end

  defp build_distribution_opts(:exponential, opts) do
    [lambda: Keyword.get(opts, :lambda, 1.0)]
  end

  defp build_distribution_opts(:poisson, opts) do
    [lambda: Keyword.get(opts, :lambda, 5.0)]
  end

  defp build_distribution_opts(:bernoulli, opts) do
    [p: Keyword.get(opts, :prob, 0.5)]
  end

  defp build_distribution_opts(_, _), do: []

  defp distribution_defaults(:uniform), do: [min: 0, max: 1]
  defp distribution_defaults(:normal), do: [mean: 0, std: 1]
  defp distribution_defaults(:beta), do: [alpha: 2, beta: 5]
  defp distribution_defaults(:exponential), do: [lambda: 1]
  defp distribution_defaults(:poisson), do: [lambda: 5]
  defp distribution_defaults(:bernoulli), do: [p: 0.5]

  defp output_results(result, duration, "json") do
    json_output = %{
      iterations: result.iterations,
      duration_ms: duration,
      statistics: result.statistics
    }

    Mix.shell().info(json_encode!(json_output))
  end

  defp output_results(result, duration, _) do
    stats = result.statistics
    percentiles = Map.get(stats, :percentiles, %{})

    print_divider()
    Mix.shell().info("RESULTS")
    print_divider()
    Mix.shell().info("Duration: #{duration}ms")
    Mix.shell().info("")
    Mix.shell().info("STATISTICS")
    Mix.shell().info("  Mean:     #{format_stat(Map.get(stats, :mean))}")
    Mix.shell().info("  Std Dev:  #{format_stat(Map.get(stats, :std_dev))}")
    Mix.shell().info("  Min:      #{format_stat(Map.get(stats, :min))}")
    Mix.shell().info("  Max:      #{format_stat(Map.get(stats, :max))}")
    Mix.shell().info("  Median:   #{format_stat(Map.get(stats, :median))}")
    Mix.shell().info("  Skewness: #{format_stat(Map.get(stats, :skewness))}")
    Mix.shell().info("  Kurtosis: #{format_stat(Map.get(stats, :kurtosis))}")
    Mix.shell().info("")
    Mix.shell().info("PERCENTILES")
    Mix.shell().info("  5th:  #{format_stat(Map.get(percentiles, 5))}")
    Mix.shell().info("  25th: #{format_stat(Map.get(percentiles, 25))}")
    Mix.shell().info("  75th: #{format_stat(Map.get(percentiles, 75))}")
    Mix.shell().info("  95th: #{format_stat(Map.get(percentiles, 95))}")
    print_divider()
  end

  defp format_stat(nil), do: "N/A"
  defp format_stat(n) when is_float(n), do: Float.round(n, 4) |> to_string()
  defp format_stat(n), do: to_string(n)

  defp print_header(title) do
    width = 60
    border = String.duplicate("═", width)
    padding = div(width - String.length(title), 2)
    padded_title = String.duplicate(" ", padding) <> title

    Mix.shell().info("╔#{border}╗")
    Mix.shell().info("║#{String.pad_trailing(padded_title, width)}║")
    Mix.shell().info("╚#{border}╝")
    Mix.shell().info("")
  end

  defp print_divider do
    Mix.shell().info(String.duplicate("─", 60))
  end

  defp format_number(n) when n >= 1_000_000 do
    "#{Float.round(n / 1_000_000, 1)}M"
  end

  defp format_number(n) when n >= 1_000 do
    "#{Float.round(n / 1_000, 1)}K"
  end

  defp format_number(n), do: to_string(n)

  defp format_percent(n) when is_float(n) do
    "#{Float.round(n * 100, 2)}%"
  end

  defp format_percent(_), do: "N/A"

  # Use apply/3 to avoid compile-time warning about Jason not being loaded
  defp json_encode!(data) do
    apply(Jason, :encode!, [data, [pretty: true]])
  end

  # Memory Safety: Use whitelist instead of String.to_atom to prevent atom exhaustion
  @valid_distributions ~w(uniform normal beta exponential poisson bernoulli gamma weibull triangular log_normal)
  defp safe_to_atom(distribution) when distribution in @valid_distributions do
    String.to_existing_atom(distribution)
  end

  defp safe_to_atom(distribution) do
    Mix.shell().error(
      "Unknown distribution: #{distribution}. Valid: #{Enum.join(@valid_distributions, ", ")}"
    )

    :normal
  end
end
