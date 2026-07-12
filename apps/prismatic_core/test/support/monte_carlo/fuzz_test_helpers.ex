defmodule PrismaticCore.MonteCarlo.FuzzTestHelpers do
  @moduledoc """
  Fuzz testing helpers for Monte Carlo parameter validation.

  Provides comprehensive fuzz testing capabilities to discover edge cases,
  validate input handling, and ensure robustness across all Monte Carlo functions.

  ## Usage

  ```elixir
  import PrismaticCore.MonteCarlo.FuzzTestHelpers

  test "sample handles invalid parameters gracefully" do
    results = fuzz_distribution_params(:normal, 1000)
    assert all_valid?(results) or all_errors_handled?(results)
  end
  ```
  """

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @type fuzz_result :: {:ok, term()} | {:error, term()} | {:exception, term()}
  @type fuzz_report :: %{
          total_runs: non_neg_integer(),
          successful: non_neg_integer(),
          errors: non_neg_integer(),
          exceptions: non_neg_integer(),
          error_types: %{atom() => non_neg_integer()},
          problematic_inputs: [map()]
        }

  # ===========================================================================
  # Distribution Parameter Fuzzing
  # ===========================================================================

  @doc """
  Fuzzes distribution sampling with random/edge-case parameters.

  Returns a report of results including any failures or exceptions.
  """
  @spec fuzz_distribution_params(atom(), non_neg_integer(), keyword()) :: fuzz_report()
  def fuzz_distribution_params(distribution, iterations \\ 1000, opts \\ []) do
    seed = Keyword.get(opts, :seed, :rand.uniform(1_000_000_000))
    :rand.seed(:exsplus, {seed, seed, seed})

    results =
      for _ <- 1..iterations do
        params = generate_fuzz_params(distribution)
        try_sample(distribution, params)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes all distributions with edge cases and random values.
  """
  @spec fuzz_all_distributions(non_neg_integer()) :: %{atom() => fuzz_report()}
  def fuzz_all_distributions(iterations_per_dist \\ 500) do
    distributions = [:uniform, :normal, :beta, :exponential, :poisson, :bernoulli]

    for dist <- distributions, into: %{} do
      {dist, fuzz_distribution_params(dist, iterations_per_dist)}
    end
  end

  # ===========================================================================
  # Simulation Fuzzing
  # ===========================================================================

  @doc """
  Fuzzes simulation function with various parameter combinations.
  """
  @spec fuzz_simulation(non_neg_integer(), keyword()) :: fuzz_report()
  def fuzz_simulation(iterations \\ 100, _opts \\ []) do
    results =
      for _ <- 1..iterations do
        sim_params = generate_fuzz_simulation_params()
        try_simulate(sim_params)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes convergence simulation with edge case parameters.
  """
  @spec fuzz_convergence_simulation(non_neg_integer()) :: fuzz_report()
  def fuzz_convergence_simulation(iterations \\ 50) do
    results =
      for _ <- 1..iterations do
        params = generate_fuzz_convergence_params()
        try_convergence_simulate(params)
      end

    compile_fuzz_report(results)
  end

  # ===========================================================================
  # Statistics Fuzzing
  # ===========================================================================

  @doc """
  Fuzzes statistics computation with edge case sample sets.
  """
  @spec fuzz_statistics(non_neg_integer()) :: fuzz_report()
  def fuzz_statistics(iterations \\ 500) do
    results =
      for _ <- 1..iterations do
        samples = generate_fuzz_samples()
        try_compute_statistics(samples)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes histogram computation with edge cases.
  """
  @spec fuzz_histogram(non_neg_integer()) :: fuzz_report()
  def fuzz_histogram(iterations \\ 200) do
    results =
      for _ <- 1..iterations do
        samples = generate_fuzz_samples()
        bins = generate_fuzz_bins()
        try_histogram(samples, bins)
      end

    compile_fuzz_report(results)
  end

  # ===========================================================================
  # Risk Metrics Fuzzing
  # ===========================================================================

  @doc """
  Fuzzes VaR computation with edge cases.
  """
  @spec fuzz_var(non_neg_integer()) :: fuzz_report()
  def fuzz_var(iterations \\ 200) do
    results =
      for _ <- 1..iterations do
        samples = generate_fuzz_samples()
        confidence = generate_fuzz_confidence()
        try_var(samples, confidence)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes Expected Shortfall computation with edge cases.
  """
  @spec fuzz_expected_shortfall(non_neg_integer()) :: fuzz_report()
  def fuzz_expected_shortfall(iterations \\ 200) do
    results =
      for _ <- 1..iterations do
        samples = generate_fuzz_samples()
        confidence = generate_fuzz_confidence()
        try_expected_shortfall(samples, confidence)
      end

    compile_fuzz_report(results)
  end

  # ===========================================================================
  # Integration Module Fuzzing
  # ===========================================================================

  @doc """
  Fuzzes MENDEL evolution with edge case parameters.
  """
  @spec fuzz_mendel_evolution(non_neg_integer()) :: fuzz_report()
  def fuzz_mendel_evolution(iterations \\ 20) do
    results =
      for _ <- 1..iterations do
        params = generate_fuzz_mendel_params()
        try_mendel_evolution(params)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes Mycelial ensemble with edge cases.
  """
  @spec fuzz_mycelial_ensemble(non_neg_integer()) :: fuzz_report()
  def fuzz_mycelial_ensemble(iterations \\ 20) do
    results =
      for _ <- 1..iterations do
        params = generate_fuzz_mycelial_params()
        try_mycelial_ensemble(params)
      end

    compile_fuzz_report(results)
  end

  @doc """
  Fuzzes Societies voting with edge cases.
  """
  @spec fuzz_societies_voting(non_neg_integer()) :: fuzz_report()
  def fuzz_societies_voting(iterations \\ 20) do
    results =
      for _ <- 1..iterations do
        params = generate_fuzz_societies_params()
        try_societies_simulate(params)
      end

    compile_fuzz_report(results)
  end

  # ===========================================================================
  # Parameter Generators
  # ===========================================================================

  defp generate_fuzz_params(:uniform) do
    case :rand.uniform(10) do
      # Degenerate
      1 -> [min: 0, max: 0]
      # Inverted
      2 -> [min: 1.0e10, max: -1.0e10]
      # Extreme
      3 -> [min: -1.0e308, max: 1.0e308]
      # Empty
      4 -> []
      # Invalid type
      5 -> [min: :infinity, max: 1]
      _ -> [min: :rand.uniform() * 100 - 50, max: :rand.uniform() * 100]
    end
  end

  defp generate_fuzz_params(:normal) do
    case :rand.uniform(10) do
      # Zero std
      1 -> [mean: 0, std: 0]
      # Negative std
      2 -> [mean: 0, std: -1]
      # Extreme
      3 -> [mean: 1.0e308, std: 1.0e308]
      # Missing mean
      4 -> [std: 1]
      # Invalid type
      5 -> [mean: :nan, std: 1]
      _ -> [mean: :rand.uniform() * 200 - 100, std: :rand.uniform() * 50]
    end
  end

  defp generate_fuzz_params(:beta) do
    case :rand.uniform(10) do
      # Zero params
      1 -> [alpha: 0, beta: 0]
      # Negative alpha
      2 -> [alpha: -1, beta: 1]
      # Negative beta
      3 -> [alpha: 1, beta: -1]
      # Extreme
      4 -> [alpha: 1.0e10, beta: 1.0e10]
      # Very small
      5 -> [alpha: 0.0001, beta: 0.0001]
      _ -> [alpha: :rand.uniform() * 10, beta: :rand.uniform() * 10]
    end
  end

  defp generate_fuzz_params(:exponential) do
    case :rand.uniform(10) do
      # Zero lambda
      1 -> [lambda: 0]
      # Negative lambda
      2 -> [lambda: -1]
      # Extreme
      3 -> [lambda: 1.0e308]
      # Missing lambda
      4 -> []
      # Very small
      5 -> [lambda: 0.0000001]
      _ -> [lambda: :rand.uniform() * 10]
    end
  end

  defp generate_fuzz_params(:poisson) do
    case :rand.uniform(10) do
      # Zero lambda
      1 -> [lambda: 0]
      # Negative lambda
      2 -> [lambda: -1]
      # Extreme (normal approx)
      3 -> [lambda: 1.0e10]
      # Missing lambda
      4 -> []
      # Very small
      5 -> [lambda: 0.0001]
      _ -> [lambda: :rand.uniform() * 50]
    end
  end

  defp generate_fuzz_params(:bernoulli) do
    case :rand.uniform(10) do
      # Negative
      1 -> [p: -0.1]
      # > 1
      2 -> [p: 1.1]
      # Edge
      3 -> [p: 0]
      # Edge
      4 -> [p: 1]
      # Missing p
      5 -> []
      _ -> [p: :rand.uniform()]
    end
  end

  defp generate_fuzz_simulation_params do
    %{
      iterations:
        case :rand.uniform(10) do
          1 -> 0
          2 -> -1
          3 -> 1_000_000_000
          _ -> :rand.uniform(10_000)
        end,
      seed:
        case :rand.uniform(5) do
          1 -> nil
          2 -> -1
          3 -> 1.0e20
          _ -> :rand.uniform(1_000_000)
        end,
      parallel: :rand.uniform(2) == 1,
      collect_samples: :rand.uniform(2) == 1
    }
  end

  defp generate_fuzz_convergence_params do
    %{
      threshold:
        case :rand.uniform(5) do
          1 -> 0
          2 -> -0.01
          3 -> 10
          _ -> :rand.uniform() * 0.1
        end,
      min_iterations:
        case :rand.uniform(5) do
          1 -> 0
          2 -> -100
          _ -> :rand.uniform(1000)
        end,
      max_iterations:
        case :rand.uniform(5) do
          1 -> 0
          # Less than min
          2 -> 10
          _ -> :rand.uniform(10_000) + 1000
        end,
      batch_size:
        case :rand.uniform(5) do
          1 -> 0
          2 -> -10
          _ -> :rand.uniform(500) + 1
        end
    }
  end

  defp generate_fuzz_samples do
    case :rand.uniform(15) do
      # Empty
      1 -> []
      # Single
      2 -> [0.0]
      # Identical
      3 -> List.duplicate(42.0, 100)
      # Extreme range
      4 -> [-1.0e308, 1.0e308]
      # Very few samples
      5 -> Enum.to_list(1..3)
      # All zeros
      6 -> for(_ <- 1..1000, do: 0.0)
      # Binary
      7 -> Enum.flat_map(1..500, fn _ -> [0, 1] end)
      # Centered
      8 -> for(_ <- 1..100, do: :rand.uniform() - 0.5)
      # Large values
      9 -> for(_ <- 1..100, do: :rand.uniform() * 1.0e10)
      # Tiny values
      10 -> for(_ <- 1..100, do: :rand.uniform() * 1.0e-10)
      _ -> for(_ <- 1..:rand.uniform(1000), do: :rand.uniform() * 200 - 100)
    end
  end

  defp generate_fuzz_bins do
    case :rand.uniform(10) do
      # Invalid
      1 -> 0
      # Negative
      2 -> -1
      # Single bin
      3 -> 1
      # Many bins
      4 -> 1000
      # Two bins
      5 -> 2
      _ -> :rand.uniform(50)
    end
  end

  defp generate_fuzz_confidence do
    case :rand.uniform(10) do
      # Edge
      1 -> 0
      # Edge
      2 -> 1
      # Invalid
      3 -> -0.1
      # Invalid
      4 -> 1.1
      # Middle
      5 -> 0.5
      # Typical range
      _ -> 0.9 + :rand.uniform() * 0.09
    end
  end

  defp generate_fuzz_mendel_params do
    %{
      generations:
        case :rand.uniform(5) do
          1 -> 0
          2 -> -1
          _ -> :rand.uniform(10) + 1
        end,
      population_size:
        case :rand.uniform(5) do
          1 -> 0
          2 -> 1
          _ -> :rand.uniform(20) + 2
        end,
      mutation_rate:
        case :rand.uniform(5) do
          1 -> -0.1
          2 -> 1.5
          _ -> :rand.uniform() * 0.3
        end,
      mc_iterations:
        case :rand.uniform(5) do
          1 -> 0
          _ -> :rand.uniform(100) + 10
        end
    }
  end

  defp generate_fuzz_mycelial_params do
    %{
      nodes:
        case :rand.uniform(5) do
          1 -> 0
          2 -> 1
          _ -> :rand.uniform(5) + 2
        end,
      iterations_per_node:
        case :rand.uniform(5) do
          1 -> 0
          _ -> :rand.uniform(500) + 50
        end,
      aggregation:
        case :rand.uniform(5) do
          1 -> :invalid_aggregation
          _ -> Enum.random([:weighted_mean, :median, :consensus])
        end
    }
  end

  defp generate_fuzz_societies_params do
    %{
      agents:
        case :rand.uniform(5) do
          1 -> 0
          2 -> 1
          _ -> :rand.uniform(5) + 2
        end,
      voting:
        case :rand.uniform(5) do
          1 -> :invalid_voting
          _ -> Enum.random([:weighted, :democratic, :unanimous])
        end,
      quorum:
        case :rand.uniform(5) do
          1 -> -0.1
          2 -> 1.5
          _ -> :rand.uniform() * 0.5 + 0.4
        end,
      iterations:
        case :rand.uniform(5) do
          1 -> 0
          _ -> :rand.uniform(200) + 50
        end
    }
  end

  # ===========================================================================
  # Try Functions (Safe Execution)
  # ===========================================================================

  defp try_sample(distribution, params) do
    result = MonteCarlo.sample(distribution, params)
    {:ok, %{distribution: distribution, params: params, result: result}}
    # ZERO:BARE_RESCUE_OK - fuzz harness by design: generate_fuzz_params/1
    # deliberately feeds type-invalid values (e.g. `min: :infinity`,
    # `mean: :nan`, negative/zero std/alpha/beta/lambda) into
    # MonteCarlo.sample/2, which has no input-validation layer (see
    # monte_carlo.ex — no `raise` calls in the sampling functions), so the
    # runtime error surfaced depends on which arithmetic/pattern-match
    # operation trips first (ArithmeticError, FunctionClauseError,
    # CaseClauseError, MatchError, ...). Discovering exactly which error
    # each malformed input triggers is the explicit purpose of this fuzz
    # helper, so the exception set cannot be pre-enumerated here.
  rescue
    e -> {:exception, %{distribution: distribution, params: params, error: Exception.message(e)}}
  end

  defp try_simulate(params) do
    sim_fn = fn _i, _p -> :rand.uniform() end

    try do
      result =
        MonteCarlo.simulate(sim_fn, %{},
          iterations: params.iterations,
          seed: params.seed,
          parallel: params.parallel,
          collect_samples: params.collect_samples
        )

      {:ok, %{params: params, result: result}}
      # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_simulation_params/0
      # deliberately produces invalid iteration/seed values (0, negative,
      # 1_000_000_000, nil, 1.0e20) with no upstream validation in
      # MonteCarlo.simulate/3, so the concrete runtime error depends on
      # which internal check trips (see try_sample/2 above for the same
      # reasoning); discovering that is this helper's purpose.
    rescue
      e -> {:exception, %{params: params, error: Exception.message(e)}}
    end
  end

  defp try_convergence_simulate(params) do
    sim_fn = fn _i, _p -> :rand.uniform() * 100 end

    try do
      result =
        MonteCarlo.simulate_until_converged(sim_fn, %{},
          convergence_threshold: params.threshold,
          min_iterations: params.min_iterations,
          max_iterations: params.max_iterations,
          batch_size: params.batch_size
        )

      {:ok, %{params: params, result: result}}
      # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_convergence_params/0
      # deliberately produces degenerate thresholds and inverted
      # min/max_iterations (max < min) with no upstream validation in
      # MonteCarlo.simulate_until_converged/3; same reasoning as
      # try_sample/2 above — the exact runtime error is what this helper
      # exists to discover.
    rescue
      e -> {:exception, %{params: params, error: Exception.message(e)}}
    end
  end

  defp try_compute_statistics(samples) do
    result = MonteCarlo.compute_statistics(samples)
    {:ok, %{samples: samples, result: result}}
    # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_samples/0 produces
    # empty lists, single-element lists, extreme-magnitude floats, and
    # all-identical samples with no upstream validation in
    # MonteCarlo.compute_statistics/1; same reasoning as try_sample/2 above.
  rescue
    e -> {:exception, %{samples: samples, error: Exception.message(e)}}
  end

  defp try_histogram(samples, bins) do
    result = MonteCarlo.histogram(samples, bins)
    {:ok, %{samples: samples, bins: bins, result: result}}
    # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_bins/0 deliberately
    # includes 0/negative bin counts combined with generate_fuzz_samples/0
    # edge-case sample sets, with no upstream validation in
    # MonteCarlo.histogram/2; same reasoning as try_sample/2 above.
  rescue
    e -> {:exception, %{samples: samples, bins: bins, error: Exception.message(e)}}
  end

  defp try_var(samples, confidence) do
    result = MonteCarlo.value_at_risk(samples, confidence)
    {:ok, %{samples: samples, confidence: confidence, result: result}}
    # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_confidence/0
    # deliberately includes out-of-range confidence levels (0, 1, negative,
    # >1) combined with edge-case sample sets, with no upstream validation
    # in MonteCarlo.value_at_risk/2; same reasoning as try_sample/2 above.
  rescue
    e -> {:exception, %{samples: samples, confidence: confidence, error: Exception.message(e)}}
  end

  defp try_expected_shortfall(samples, confidence) do
    result = MonteCarlo.expected_shortfall(samples, confidence)
    {:ok, %{samples: samples, confidence: confidence, result: result}}
    # ZERO:BARE_RESCUE_OK - fuzz harness: same generate_fuzz_confidence/0 +
    # generate_fuzz_samples/0 edge cases as try_var/2 above, feeding
    # MonteCarlo.expected_shortfall/2 which has no upstream validation.
  rescue
    e -> {:exception, %{samples: samples, confidence: confidence, error: Exception.message(e)}}
  end

  defp try_mendel_evolution(params) do
    alias PrismaticCore.MonteCarlo.MendelIntegration

    sim_fn = fn _i, _p -> :rand.uniform() * 100 end
    fitness_fn = fn _params, result -> result.statistics.mean end

    try do
      result =
        MendelIntegration.evolve_simulation_params(
          %{x: 50},
          fitness_fn,
          generations: params.generations,
          population_size: params.population_size,
          mutation_rate: params.mutation_rate,
          simulation_fn: sim_fn,
          mc_iterations: params.mc_iterations,
          param_bounds: %{x: {0, 100}}
        )

      {:ok, %{params: params, result: result}}
      # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_mendel_params/0
      # deliberately produces 0/negative generations & population sizes and
      # out-of-range mutation rates, fed into MendelIntegration's genetic
      # loop which has no upstream validation of these values; same
      # reasoning as try_sample/2 above.
    rescue
      e -> {:exception, %{params: params, error: Exception.message(e)}}
    end
  end

  defp try_mycelial_ensemble(params) do
    alias PrismaticCore.MonteCarlo.MycelialIntegration

    sim_fn = fn _i, _p -> :rand.uniform() * 100 end

    try do
      result =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: params.nodes,
          iterations_per_node: params.iterations_per_node,
          aggregation: params.aggregation
        )

      {:ok, %{params: params, result: result}}
      # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_mycelial_params/0
      # deliberately produces 0/1-node topologies and an invalid
      # `:invalid_aggregation` atom, fed into MycelialIntegration which has
      # no upstream validation of these values; same reasoning as
      # try_sample/2 above.
    rescue
      e -> {:exception, %{params: params, error: Exception.message(e)}}
    end
  end

  defp try_societies_simulate(params) do
    alias PrismaticCore.MonteCarlo.SocietiesIntegration

    sim_fn = fn _i, _p -> :rand.uniform() * 100 end

    try do
      result =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "fuzz-test-society",
          agents: params.agents,
          voting: params.voting,
          quorum: params.quorum,
          iterations: params.iterations
        )

      {:ok, %{params: params, result: result}}
      # ZERO:BARE_RESCUE_OK - fuzz harness: generate_fuzz_societies_params/0
      # deliberately produces 0/1-agent societies, an invalid
      # `:invalid_voting` atom, and out-of-range quorum values, fed into
      # SocietiesIntegration which has no upstream validation of these
      # values; same reasoning as try_sample/2 above.
    rescue
      e -> {:exception, %{params: params, error: Exception.message(e)}}
    end
  end

  # ===========================================================================
  # Report Compilation
  # ===========================================================================

  defp compile_fuzz_report(results) do
    successful = Enum.count(results, fn {status, _} -> status == :ok end)
    errors = Enum.count(results, fn {status, _} -> status == :error end)
    exceptions = Enum.count(results, fn {status, _} -> status == :exception end)

    error_types =
      results
      |> Enum.filter(fn {status, _} -> status in [:error, :exception] end)
      |> Enum.map(fn
        {:error, %{reason: reason}} -> reason
        {:exception, %{error: error}} -> String.slice(error, 0, 50)
      end)
      |> Enum.frequencies()

    problematic_inputs =
      results
      |> Enum.filter(fn {status, _} -> status in [:error, :exception] end)
      |> Enum.take(10)
      |> Enum.map(fn {_, data} -> data end)

    %{
      total_runs: length(results),
      successful: successful,
      errors: errors,
      exceptions: exceptions,
      error_types: error_types,
      problematic_inputs: problematic_inputs,
      success_rate: successful / max(length(results), 1)
    }
  end

  # ===========================================================================
  # Assertion Helpers
  # ===========================================================================

  @doc "Checks if all fuzz results are valid"
  def all_valid?(report) do
    report.errors == 0 and report.exceptions == 0
  end

  @doc "Checks if all errors were handled gracefully (no exceptions)"
  def all_errors_handled?(report) do
    report.exceptions == 0
  end

  @doc "Checks if success rate exceeds threshold"
  def success_rate_above?(report, threshold) do
    report.success_rate >= threshold
  end

  @doc "Gets summary of problematic inputs"
  def problematic_summary(report) do
    Enum.map(report.problematic_inputs, fn input ->
      case input do
        %{params: params} -> inspect(params, limit: 5)
        %{samples: samples} -> "samples(#{length(samples)})"
        other -> inspect(other, limit: 5)
      end
    end)
  end
end
