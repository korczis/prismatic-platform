defmodule PrismaticCore.MonteCarlo.DSL.Simulation do
  @moduledoc """
  # Simulation Workflow DSL

  Provides an elegant domain-specific language for defining and executing
  complex Monte Carlo simulation workflows with built-in analysis capabilities.

  ## Usage

  ```elixir
  import PrismaticCore.MonteCarlo.DSL.Simulation

  # Define a complete simulation workflow
  result = simulation "portfolio_risk" do
    parameters initial: 1_000_000, annual_return: 0.08, volatility: 0.2

    setup do
      # Initialize any required state
      %{trading_days: 252}
    end

    run fn iteration, params ->
      # Simulation logic
      daily_return = sample normal(mean: params.annual_return / 252, std: params.volatility / :math.sqrt(252))
      params.initial * (1 + daily_return)
    end

    analyze do
      statistics [:mean, :std, :var, :percentiles]
      risk_metrics [:var_95, :var_99, :cvar_95, :cvar_99]
      bootstrap iterations: 1000, confidence: 0.95
      convergence_check threshold: 0.01
    end

    on_complete fn result ->
      Logger.info("Simulation completed: mean = \#{result.statistics.mean}")
    end
  end

  # Scenario analysis
  results = scenarios "market_conditions" do
    base_params initial: 1_000_000, return: 0.08, vol: 0.2

    scenario :bull, return: 0.12, vol: 0.15
    scenario :bear, return: -0.05, vol: 0.35
    scenario :neutral, return: 0.04, vol: 0.20

    simulate fn _iter, params ->
      sample normal(mean: params.return, std: params.vol) * params.initial
    end

    compare :mean, :var_95
  end

  # Sensitivity analysis
  sensitivity_result = sensitivity "volatility_impact" do
    base_params initial: 1_000_000, return: 0.08, vol: 0.2
    vary :vol, from: 0.1, to: 0.4, steps: 10

    simulate fn _iter, params ->
      sample normal(mean: params.return, std: params.vol) * params.initial
    end

    plot :mean, :var_95
  end
  ```

  ## Components

  - **simulation/2** - Complete simulation workflow
  - **scenarios/2** - Multiple scenario comparison
  - **sensitivity/2** - Sensitivity analysis workflow
  - **ensemble/2** - Ensemble simulation with aggregation
  """

  alias PrismaticCore.MonteCarlo
  alias PrismaticCore.MonteCarlo.DSL.Sampling

  # ===========================================================================
  # Types
  # ===========================================================================

  @type simulation_config :: %{
          name: String.t(),
          parameters: map(),
          setup_fn: (map() -> map()) | nil,
          run_fn: (non_neg_integer(), map() -> term()),
          analyze_config: map(),
          on_complete_fn: (map() -> any()) | nil,
          options: keyword()
        }

  @type simulation_result :: %{
          name: String.t(),
          parameters: map(),
          iterations: non_neg_integer(),
          samples: [term()],
          statistics: MonteCarlo.statistics(),
          risk_metrics: map() | nil,
          bootstrap_ci: map() | nil,
          converged: boolean(),
          execution_time_ms: non_neg_integer(),
          metadata: map()
        }

  # ===========================================================================
  # DSL Macros
  # ===========================================================================

  @doc """
  Defines and executes a complete Monte Carlo simulation workflow.

  ## Block Components

  - `parameters` - Simulation parameters as keyword list
  - `setup` - Optional setup function returning initial state
  - `run` - Simulation function (iteration, params) -> result
  - `analyze` - Analysis configuration block
  - `on_complete` - Optional completion callback

  ## Options

  - `:iterations` - Number of simulation iterations (default: 10_000)
  - `:parallel` - Run in parallel (default: true)
  - `:seed` - Random seed for reproducibility

  ## Examples

      result = simulation "monte_carlo_demo" do
        parameters mean: 100, std: 15

        run fn _i, params ->
          sample normal(mean: params.mean, std: params.std)
        end

        analyze do
          statistics [:mean, :std, :percentiles]
        end
      end
  """
  defmacro simulation(name, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_simulation_block__(unquote(name), unquote(block))
      unquote(__MODULE__).execute_simulation(config)
    end
  end

  @doc """
  Defines and executes a multi-scenario comparison.

  ## Block Components

  - `base_params` - Base parameters shared across scenarios
  - `scenario` - Named scenario with parameter overrides
  - `simulate` - Simulation function
  - `compare` - Metrics to compare across scenarios

  ## Examples

      results = scenarios "market_outlook" do
        base_params initial: 100_000, return: 0.08

        scenario :optimistic, return: 0.15, vol: 0.12
        scenario :pessimistic, return: -0.02, vol: 0.30

        simulate fn _i, params ->
          params.initial * (1 + sample normal(mean: params.return, std: params.vol))
        end

        compare :mean, :var_95
      end
  """
  defmacro scenarios(name, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_scenarios_block__(unquote(name), unquote(block))
      unquote(__MODULE__).execute_scenarios(config)
    end
  end

  @doc """
  Defines and executes a sensitivity analysis workflow.

  ## Block Components

  - `base_params` - Base parameters
  - `vary` - Parameter to vary with range
  - `simulate` - Simulation function
  - `plot` - Metrics to track across variations

  ## Examples

      result = sensitivity "vol_sensitivity" do
        base_params initial: 100_000, return: 0.08, vol: 0.2

        vary :vol, from: 0.1, to: 0.4, steps: 10

        simulate fn _i, params ->
          params.initial * (1 + sample normal(mean: params.return, std: params.vol))
        end

        plot :mean, :std
      end
  """
  defmacro sensitivity(name, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_sensitivity_block__(unquote(name), unquote(block))
      unquote(__MODULE__).execute_sensitivity(config)
    end
  end

  @doc """
  Defines and executes an ensemble simulation.

  ## Block Components

  - `parameters` - Simulation parameters
  - `ensemble_size` - Number of independent runs
  - `simulate` - Simulation function
  - `aggregate` - Aggregation method for ensemble results

  ## Examples

      result = ensemble "robust_estimate" do
        parameters mean: 100, std: 15
        ensemble_size 10

        simulate fn _i, params ->
          sample normal(mean: params.mean, std: params.std)
        end

        aggregate :median_of_means
      end
  """
  defmacro ensemble(name, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_ensemble_block__(unquote(name), unquote(block))
      unquote(__MODULE__).execute_ensemble(config)
    end
  end

  # ===========================================================================
  # Block Parsers
  # ===========================================================================

  @doc false
  def __parse_simulation_block__(name, block) do
    initial_config = %{
      name: name,
      parameters: %{},
      setup_fn: nil,
      run_fn: nil,
      analyze_config: %{statistics: [:mean, :std], risk_metrics: [], bootstrap: nil},
      on_complete_fn: nil,
      options: [iterations: 10_000, parallel: true]
    }

    parse_block(block, initial_config)
  end

  @doc false
  def __parse_scenarios_block__(name, block) do
    initial_config = %{
      name: name,
      base_params: %{},
      scenarios: [],
      simulate_fn: nil,
      compare: [],
      options: [iterations: 10_000]
    }

    parse_scenarios_block(block, initial_config)
  end

  @doc false
  def __parse_sensitivity_block__(name, block) do
    initial_config = %{
      name: name,
      base_params: %{},
      vary: nil,
      simulate_fn: nil,
      plot: [],
      options: [iterations: 5_000]
    }

    parse_sensitivity_block(block, initial_config)
  end

  @doc false
  def __parse_ensemble_block__(name, block) do
    initial_config = %{
      name: name,
      parameters: %{},
      ensemble_size: 10,
      simulate_fn: nil,
      aggregate: :mean_of_means,
      options: [iterations: 10_000]
    }

    parse_ensemble_block(block, initial_config)
  end

  defp parse_block({:__block__, _, statements}, config) do
    Enum.reduce(statements, config, &parse_statement/2)
  end

  defp parse_block(single_statement, config) do
    parse_statement(single_statement, config)
  end

  defp parse_statement({:parameters, _, [params]}, config) do
    %{config | parameters: Enum.into(params, %{})}
  end

  defp parse_statement({:setup, _, [[do: body]]}, config) do
    setup_fn = fn _params -> body end
    %{config | setup_fn: setup_fn}
  end

  defp parse_statement({:run, _, [func]}, config) do
    %{config | run_fn: func}
  end

  defp parse_statement({:analyze, _, [[do: analyze_block]]}, config) do
    analyze_config = parse_analyze_block(analyze_block, config.analyze_config)
    %{config | analyze_config: analyze_config}
  end

  defp parse_statement({:on_complete, _, [func]}, config) do
    %{config | on_complete_fn: func}
  end

  defp parse_statement({:options, _, [opts]}, config) do
    %{config | options: Keyword.merge(config.options, opts)}
  end

  defp parse_statement(_, config), do: config

  defp parse_analyze_block({:__block__, _, statements}, config) do
    Enum.reduce(statements, config, &parse_analyze_statement/2)
  end

  defp parse_analyze_block(single_statement, config) do
    parse_analyze_statement(single_statement, config)
  end

  defp parse_analyze_statement({:statistics, _, [stats]}, config) do
    Map.put(config, :statistics, stats)
  end

  defp parse_analyze_statement({:risk_metrics, _, [metrics]}, config) do
    Map.put(config, :risk_metrics, metrics)
  end

  defp parse_analyze_statement({:bootstrap, _, [opts]}, config) do
    Map.put(config, :bootstrap, Enum.into(opts, %{}))
  end

  defp parse_analyze_statement({:convergence_check, _, [opts]}, config) do
    Map.put(config, :convergence, Enum.into(opts, %{}))
  end

  defp parse_analyze_statement(_, config), do: config

  defp parse_scenarios_block({:__block__, _, statements}, config) do
    Enum.reduce(statements, config, &parse_scenario_statement/2)
  end

  defp parse_scenarios_block(single_statement, config) do
    parse_scenario_statement(single_statement, config)
  end

  defp parse_scenario_statement({:base_params, _, [params]}, config) do
    %{config | base_params: Enum.into(params, %{})}
  end

  defp parse_scenario_statement({:scenario, _, [name | params]}, config) do
    scenario = {name, Enum.into(List.flatten(params), %{})}
    %{config | scenarios: config.scenarios ++ [scenario]}
  end

  defp parse_scenario_statement({:simulate, _, [func]}, config) do
    %{config | simulate_fn: func}
  end

  defp parse_scenario_statement({:compare, _, metrics}, config) do
    %{config | compare: metrics}
  end

  defp parse_scenario_statement({:options, _, [opts]}, config) do
    %{config | options: Keyword.merge(config.options, opts)}
  end

  defp parse_scenario_statement(_, config), do: config

  defp parse_sensitivity_block({:__block__, _, statements}, config) do
    Enum.reduce(statements, config, &parse_sensitivity_statement/2)
  end

  defp parse_sensitivity_block(single_statement, config) do
    parse_sensitivity_statement(single_statement, config)
  end

  defp parse_sensitivity_statement({:base_params, _, [params]}, config) do
    %{config | base_params: Enum.into(params, %{})}
  end

  defp parse_sensitivity_statement({:vary, _, [param, opts]}, config) do
    vary_config = %{
      parameter: param,
      from: Keyword.fetch!(opts, :from),
      to: Keyword.fetch!(opts, :to),
      steps: Keyword.get(opts, :steps, 10)
    }

    %{config | vary: vary_config}
  end

  defp parse_sensitivity_statement({:simulate, _, [func]}, config) do
    %{config | simulate_fn: func}
  end

  defp parse_sensitivity_statement({:plot, _, metrics}, config) do
    %{config | plot: metrics}
  end

  defp parse_sensitivity_statement({:options, _, [opts]}, config) do
    %{config | options: Keyword.merge(config.options, opts)}
  end

  defp parse_sensitivity_statement(_, config), do: config

  defp parse_ensemble_block({:__block__, _, statements}, config) do
    Enum.reduce(statements, config, &parse_ensemble_statement/2)
  end

  defp parse_ensemble_block(single_statement, config) do
    parse_ensemble_statement(single_statement, config)
  end

  defp parse_ensemble_statement({:parameters, _, [params]}, config) do
    %{config | parameters: Enum.into(params, %{})}
  end

  defp parse_ensemble_statement({:ensemble_size, _, [size]}, config) do
    %{config | ensemble_size: size}
  end

  defp parse_ensemble_statement({:simulate, _, [func]}, config) do
    %{config | simulate_fn: func}
  end

  defp parse_ensemble_statement({:aggregate, _, [method]}, config) do
    %{config | aggregate: method}
  end

  defp parse_ensemble_statement({:options, _, [opts]}, config) do
    %{config | options: Keyword.merge(config.options, opts)}
  end

  defp parse_ensemble_statement(_, config), do: config

  # ===========================================================================
  # Execution Functions
  # ===========================================================================

  @doc """
  Executes a parsed simulation configuration.
  """
  @spec execute_simulation(simulation_config()) :: simulation_result()
  @doc """
  Executes simulation given config.

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_simulation(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_simulation(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_simulation(%{})
    result
  """
  def execute_simulation(config) do
    %{
      name: name,
      parameters: params,
      setup_fn: setup_fn,
      run_fn: run_fn,
      analyze_config: analyze_config,
      on_complete_fn: on_complete_fn,
      options: opts
    } = config

    iterations = Keyword.get(opts, :iterations, 10_000)
    parallel = Keyword.get(opts, :parallel, true)
    seed = Keyword.get(opts, :seed)

    # Run setup if provided
    params =
      if setup_fn do
        Map.merge(params, setup_fn.(params))
      else
        params
      end

    # Execute simulation
    {:ok, raw_result} =
      MonteCarlo.simulate(
        run_fn,
        params,
        iterations: iterations,
        parallel: parallel,
        seed: seed
      )

    # Compute requested statistics
    statistics = compute_requested_statistics(raw_result.samples, analyze_config.statistics)

    # Compute risk metrics if requested
    risk_metrics = compute_risk_metrics(raw_result.samples, analyze_config.risk_metrics)

    # Compute bootstrap confidence intervals if requested
    bootstrap_ci =
      if Map.get(analyze_config, :bootstrap) do
        compute_bootstrap_ci(raw_result.samples, analyze_config.bootstrap)
      else
        nil
      end

    # Check convergence if requested
    converged =
      if Map.get(analyze_config, :convergence) do
        check_convergence(raw_result.samples, analyze_config.convergence)
      else
        false
      end

    result = %{
      name: name,
      parameters: params,
      iterations: iterations,
      samples: raw_result.samples,
      statistics: statistics,
      risk_metrics: risk_metrics,
      bootstrap_ci: bootstrap_ci,
      converged: converged,
      execution_time_ms: raw_result.execution_time_ms,
      metadata: %{
        seed: seed,
        parallel: parallel,
        analyze_config: analyze_config
      }
    }

    # Call completion callback if provided
    if on_complete_fn do
      on_complete_fn.(result)
    end

    result
  end

  @doc """
  Executes a multi-scenario comparison.
  """
  @spec execute_scenarios(map()) :: map()
  @doc """
  Executes scenarios given config.

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_scenarios(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_scenarios(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_scenarios(%{})
    result
  """
  def execute_scenarios(config) do
    %{
      name: name,
      base_params: base_params,
      scenarios: scenarios,
      simulate_fn: simulate_fn,
      compare: compare_metrics,
      options: opts
    } = config

    iterations = Keyword.get(opts, :iterations, 10_000)

    # Run each scenario
    scenario_results =
      Enum.map(scenarios, fn {scenario_name, overrides} ->
        params = Map.merge(base_params, overrides)

        {:ok, result} =
          MonteCarlo.simulate(
            simulate_fn,
            params,
            iterations: iterations
          )

        statistics = MonteCarlo.compute_statistics(result.samples)
        risk_metrics = compute_risk_metrics(result.samples, [:var_95, :var_99, :cvar_95])

        {scenario_name,
         %{
           parameters: params,
           statistics: statistics,
           risk_metrics: risk_metrics,
           samples: result.samples
         }}
      end)
      |> Map.new()

    # Compute comparison metrics
    comparison =
      Enum.map(compare_metrics, fn metric ->
        values =
          Enum.map(scenario_results, fn {scenario_name, result} ->
            value = get_metric_value(result, metric)
            {scenario_name, value}
          end)

        {metric, Map.new(values)}
      end)
      |> Map.new()

    %{
      name: name,
      base_params: base_params,
      scenarios: scenario_results,
      comparison: comparison
    }
  end

  @doc """
  Executes a sensitivity analysis workflow.
  """
  @spec execute_sensitivity(map()) :: map()
  @doc """
  Executes sensitivity given config.

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_sensitivity(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_sensitivity(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_sensitivity(%{})
    result
  """
  def execute_sensitivity(config) do
    %{
      name: name,
      base_params: base_params,
      vary: vary_config,
      simulate_fn: simulate_fn,
      plot: plot_metrics,
      options: opts
    } = config

    iterations = Keyword.get(opts, :iterations, 5_000)

    # Generate parameter values
    %{parameter: param, from: from_val, to: to_val, steps: steps} = vary_config
    step_size = (to_val - from_val) / (steps - 1)
    param_values = for i <- 0..(steps - 1), do: from_val + i * step_size

    # Run simulation for each parameter value
    results =
      Enum.map(param_values, fn value ->
        params = Map.put(base_params, param, value)

        {:ok, result} =
          MonteCarlo.simulate(
            simulate_fn,
            params,
            iterations: iterations
          )

        statistics = MonteCarlo.compute_statistics(result.samples)

        %{
          parameter_value: value,
          statistics: statistics,
          samples: result.samples
        }
      end)

    # Extract plot data
    plot_data =
      Enum.map(plot_metrics, fn metric ->
        series =
          Enum.map(results, fn r ->
            {r.parameter_value, Map.get(r.statistics, metric)}
          end)

        {metric, series}
      end)
      |> Map.new()

    %{
      name: name,
      parameter: param,
      values: param_values,
      results: results,
      plot_data: plot_data
    }
  end

  @doc """
  Executes an ensemble simulation.
  """
  @spec execute_ensemble(map()) :: map()
  @doc """
  Executes ensemble given config.

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_ensemble(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_ensemble(%{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Simulation.execute_ensemble(%{})
    result
  """
  def execute_ensemble(config) do
    %{
      name: name,
      parameters: params,
      ensemble_size: ensemble_size,
      simulate_fn: simulate_fn,
      aggregate: aggregate_method,
      options: opts
    } = config

    iterations = Keyword.get(opts, :iterations, 10_000)

    # Run multiple independent simulations
    ensemble_results =
      for i <- 1..ensemble_size do
        seed = :rand.uniform(1_000_000_000) + i

        {:ok, result} =
          MonteCarlo.simulate(
            simulate_fn,
            params,
            iterations: iterations,
            seed: seed
          )

        statistics = MonteCarlo.compute_statistics(result.samples)

        %{
          run: i,
          seed: seed,
          statistics: statistics
        }
      end

    # Aggregate results
    aggregated = aggregate_ensemble(ensemble_results, aggregate_method)

    %{
      name: name,
      parameters: params,
      ensemble_size: ensemble_size,
      individual_results: ensemble_results,
      aggregated: aggregated,
      aggregate_method: aggregate_method
    }
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Inline sample function for use in simulation blocks.
  Delegates to DSL.Sampling.sample/2.
  """
  defdelegate sample(distribution, opts \\ []), to: Sampling

  defp compute_requested_statistics(samples, requested) do
    all_stats = MonteCarlo.compute_statistics(samples)

    requested
    |> Enum.map(fn stat ->
      value =
        case stat do
          :mean -> all_stats.mean
          :std -> all_stats.std_dev
          :var -> all_stats.variance
          :min -> all_stats.min
          :max -> all_stats.max
          :median -> all_stats.median
          :skewness -> all_stats.skewness
          :kurtosis -> all_stats.kurtosis
          :percentiles -> all_stats.percentiles
          :ci_95 -> all_stats.confidence_interval_95
          :ci_99 -> all_stats.confidence_interval_99
          _ -> nil
        end

      {stat, value}
    end)
    |> Map.new()
    |> Map.merge(%{full: all_stats})
  end

  defp compute_risk_metrics(samples, metrics) when is_list(metrics) do
    Enum.map(metrics, fn metric ->
      value =
        case metric do
          :var_95 -> MonteCarlo.value_at_risk(samples, 0.95)
          :var_99 -> MonteCarlo.value_at_risk(samples, 0.99)
          :var_90 -> MonteCarlo.value_at_risk(samples, 0.90)
          :cvar_95 -> MonteCarlo.expected_shortfall(samples, 0.95)
          :cvar_99 -> MonteCarlo.expected_shortfall(samples, 0.99)
          :cvar_90 -> MonteCarlo.expected_shortfall(samples, 0.90)
          :max_drawdown -> compute_max_drawdown(samples)
          _ -> nil
        end

      {metric, value}
    end)
    |> Map.new()
  end

  defp compute_risk_metrics(_, _), do: %{}

  defp compute_max_drawdown(samples) do
    {_, max_dd, _} =
      Enum.reduce(samples, {0, 0, 0}, fn value, {peak, max_dd_acc, _} ->
        new_peak = max(peak, value)
        dd = (new_peak - value) / new_peak
        new_max_dd = max(max_dd_acc, dd)
        {new_peak, new_max_dd, value}
      end)

    max_dd
  end

  defp compute_bootstrap_ci(samples, config) do
    iterations = Map.get(config, :iterations, 1000)
    confidence = Map.get(config, :confidence, 0.95)
    n = length(samples)

    # Bootstrap resampling
    bootstrap_means =
      for _ <- 1..iterations do
        resample = for _ <- 1..n, do: Enum.random(samples)
        Enum.sum(resample) / n
      end
      |> Enum.sort()

    alpha = (1 - confidence) / 2
    lower_idx = trunc(alpha * iterations)
    upper_idx = trunc((1 - alpha) * iterations)

    %{
      lower: Enum.at(bootstrap_means, lower_idx),
      upper: Enum.at(bootstrap_means, upper_idx),
      confidence: confidence,
      iterations: iterations
    }
  end

  defp check_convergence(samples, config) do
    threshold = Map.get(config, :threshold, 0.01)
    window = Map.get(config, :window, 1000)

    n = length(samples)

    if n < window * 2 do
      false
    else
      recent = Enum.take(samples, -window)
      earlier = samples |> Enum.drop(n - window * 2) |> Enum.take(window)

      recent_mean = Enum.sum(recent) / window
      earlier_mean = Enum.sum(earlier) / window

      if earlier_mean == 0 do
        false
      else
        change = abs(recent_mean - earlier_mean) / abs(earlier_mean)
        change < threshold
      end
    end
  end

  defp get_metric_value(result, metric) do
    case metric do
      m when m in [:mean, :std, :variance, :min, :max, :median] ->
        Map.get(result.statistics, m)

      m when m in [:var_95, :var_99, :cvar_95, :cvar_99] ->
        Map.get(result.risk_metrics, m)

      _ ->
        nil
    end
  end

  defp aggregate_ensemble(results, :mean_of_means) do
    means = Enum.map(results, & &1.statistics.mean)

    %{
      mean: Enum.sum(means) / length(means),
      std: standard_deviation(means),
      values: means
    }
  end

  defp aggregate_ensemble(results, :median_of_means) do
    means = Enum.map(results, & &1.statistics.mean) |> Enum.sort()
    n = length(means)
    median = if rem(n, 2) == 0 do
      (Enum.at(means, div(n, 2) - 1) + Enum.at(means, div(n, 2))) / 2
    else
      Enum.at(means, div(n, 2))
    end

    %{
      median: median,
      iqr: {Enum.at(means, div(n, 4)), Enum.at(means, div(3 * n, 4))},
      values: means
    }
  end

  defp aggregate_ensemble(results, :consensus) do
    # Weighted by inverse variance
    weights_and_means =
      Enum.map(results, fn r ->
        weight = if r.statistics.variance > 0, do: 1 / r.statistics.variance, else: 1
        {weight, r.statistics.mean}
      end)

    total_weight = Enum.sum(Enum.map(weights_and_means, &elem(&1, 0)))

    weighted_mean =
      Enum.reduce(weights_and_means, 0, fn {w, m}, acc -> acc + w * m end) / total_weight

    %{
      weighted_mean: weighted_mean,
      total_weight: total_weight
    }
  end

  defp standard_deviation(values) do
    n = length(values)

    if n < 2 do
      0.0
    else
      mean = Enum.sum(values) / n
      variance = Enum.sum(Enum.map(values, fn x -> (x - mean) * (x - mean) end)) / (n - 1)
      :math.sqrt(variance)
    end
  end
end
