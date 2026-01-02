defmodule PrismaticMonteCarlo.Core.Behaviours.RiskMetric do
  @moduledoc """
  Behaviour for risk metrics used in Monte Carlo simulations.

  This behaviour defines a contract for computing risk measures from
  simulation samples. All standard risk metrics (VaR, CVaR, Sharpe, etc.)
  implement this behaviour.

  ## Design Principles

  - **Atomic Computation**: Each metric computes one specific measure
  - **Self-Documenting**: Metrics describe themselves
  - **Configurable**: Options for different calculation methods
  - **Composable**: Multiple metrics can be combined

  ## Standard Risk Metrics

  1. **Value at Risk (VaR)**: Maximum loss at confidence level
  2. **Conditional VaR (CVaR/ES)**: Expected loss beyond VaR
  3. **Sharpe Ratio**: Risk-adjusted return
  4. **Sortino Ratio**: Downside risk-adjusted return
  5. **Maximum Drawdown**: Largest peak-to-trough decline
  6. **Standard Deviation**: Volatility measure
  7. **Semi-Deviation**: Downside volatility
  8. **Tail Risk**: Probability of extreme losses

  ## Callbacks

  - `compute/2` - Calculate the metric from samples
  - `name/0` - Human-readable metric name
  - `description/0` - Detailed description
  - `category/0` - Metric category (optional)
  - `higher_is_better?/0` - Interpretation direction (optional)

  ## Implementation Example

  ```elixir
  defmodule ValueAtRisk do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.RiskMetric

    @impl true
    def compute(samples, opts) do
      confidence = Keyword.get(opts, :confidence, 0.95)
      sorted = Enum.sort(samples)
      n = length(sorted)
      index = trunc(n * (1 - confidence))

      Enum.at(sorted, max(index, 0))
    end

    @impl true
    def name, do: "Value at Risk (VaR)"

    @impl true
    def description do
      \"\"\"
      Value at Risk represents the maximum expected loss over a given time
      period at a specified confidence level. For example, a 95% VaR of
      $1 million means there's a 5% chance of losing more than $1 million.
      \"\"\"
    end

    @impl true
    def category, do: :tail_risk

    @impl true
    def higher_is_better?, do: false
  end
  ```

  ## Usage Pattern

  ```elixir
  # Single metric
  var = ValueAtRisk.compute(samples, confidence: 0.99)

  # Multiple metrics
  metrics = [ValueAtRisk, ConditionalVaR, SharpeRatio]
  results = RiskMetric.compute_all(samples, metrics, confidence: 0.95)
  # => %{
  #   value_at_risk: -0.15,
  #   conditional_var: -0.22,
  #   sharpe_ratio: 1.35
  # }
  ```

  ## Financial Interpretation

  | Metric | What it Measures | Use Case |
  |--------|-----------------|----------|
  | VaR | Worst case (at confidence) | Regulatory capital |
  | CVaR | Average beyond worst case | Tail risk management |
  | Sharpe | Return per unit of risk | Performance comparison |
  | Sortino | Return per unit of downside risk | Asymmetric strategies |
  | MaxDD | Largest historical decline | Strategy capacity |
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Sample data (typically returns or P&L)"
  @type samples :: [number()]

  @typedoc "Computation options"
  @type opts :: keyword()

  @typedoc "Metric result value"
  @type metric_value :: float()

  @typedoc "Metric category"
  @type category :: :tail_risk | :volatility | :performance | :drawdown | :other

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Compute the risk metric from sample data.

  ## Parameters

  - `samples` - List of numeric samples (returns, P&L, prices)
  - `opts` - Calculation options (metric-specific)

  ## Common Options

  - `:confidence` - Confidence level for VaR/CVaR (default: 0.95)
  - `:risk_free_rate` - Risk-free rate for Sharpe (default: 0.0)
  - `:annualization_factor` - For annualized metrics (default: 252)
  - `:method` - Calculation method (e.g., :historical, :parametric)

  ## Returns

  The computed metric value.

  ## Example

      iex> samples = [0.01, -0.02, 0.03, -0.01, 0.02]
      iex> VaR.compute(samples, confidence: 0.95)
      -0.018
  """
  @callback compute(samples(), opts()) :: metric_value()

  @doc """
  Human-readable name of the metric.

  ## Returns

  String name for display/reporting.

  ## Example

      iex> VaR.name()
      "Value at Risk (VaR)"
  """
  @callback name() :: String.t()

  @doc """
  Detailed description of the metric.

  Explains what the metric measures, how to interpret it,
  and common use cases.

  ## Returns

  Multi-line description string.

  ## Example

      iex> VaR.description()
      "Value at Risk represents the maximum expected loss..."
  """
  @callback description() :: String.t()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Category of the risk metric.

  ## Returns

  One of:
  - `:tail_risk` - Measures extreme events (VaR, CVaR)
  - `:volatility` - Measures dispersion (StdDev, Semi-deviation)
  - `:performance` - Risk-adjusted returns (Sharpe, Sortino)
  - `:drawdown` - Peak-to-trough measures
  - `:other` - Miscellaneous metrics
  """
  @callback category() :: category()

  @doc """
  Whether higher values are better.

  Used for proper comparison and ranking.

  ## Returns

  - `true` - Higher is better (e.g., Sharpe ratio)
  - `false` - Lower is better (e.g., VaR, volatility)
  """
  @callback higher_is_better?() :: boolean()

  @doc """
  Unique identifier for the metric.

  Used as key in result maps.

  ## Returns

  Atom identifier (e.g., `:value_at_risk`, `:sharpe_ratio`)
  """
  @callback id() :: atom()

  @doc """
  Validate input samples.

  Check that samples meet metric requirements.

  ## Parameters

  - `samples` - Samples to validate

  ## Returns

  - `:ok` if valid
  - `{:error, reason}` if invalid
  """
  @callback validate(samples()) :: :ok | {:error, term()}

  @doc """
  Compute metric with confidence interval.

  Uses bootstrapping or other methods to estimate uncertainty.

  ## Parameters

  - `samples` - Input samples
  - `opts` - Options including `:bootstrap_samples`, `:confidence_level`

  ## Returns

  Map with `:value`, `:lower`, `:upper` bounds.
  """
  @callback compute_with_confidence(samples(), opts()) :: %{
              value: metric_value(),
              lower: metric_value(),
              upper: metric_value()
            }

  @optional_callbacks [
    category: 0,
    higher_is_better?: 0,
    id: 0,
    validate: 1,
    compute_with_confidence: 2
  ]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides defaults for:
  - `id/0` - derives from module name
  - `category/0` - returns `:other`
  - `higher_is_better?/0` - returns `false`
  - `validate/1` - checks for non-empty numeric list
  - `compute_with_confidence/2` - bootstrap estimation
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.RiskMetric

      @doc """
      Metric identifier.
      Default: derived from module name
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.RiskMetric
      def id do
        __MODULE__
        |> Module.split()
        |> List.last()
        |> Macro.underscore()
        |> String.to_atom()
      end

      @doc """
      Metric category.
      Default: :other
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.RiskMetric
      def category, do: :other

      @doc """
      Higher is better?
      Default: false (most risk metrics, lower is better)
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.RiskMetric
      def higher_is_better?, do: false

      @doc """
      Validate samples.
      Default: non-empty numeric list
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.RiskMetric
      def validate(samples) do
        PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(samples)
      end

      @doc """
      Compute with confidence interval.
      Default: bootstrap estimation
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.RiskMetric
      def compute_with_confidence(samples, opts) do
        PrismaticMonteCarlo.Core.Behaviours.RiskMetric.bootstrap_confidence(
          __MODULE__,
          samples,
          opts
        )
      end

      defoverridable id: 0,
                     category: 0,
                     higher_is_better?: 0,
                     validate: 1,
                     compute_with_confidence: 2
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Default validation for samples.

  Checks for non-empty list of numbers.
  """
  @spec default_validate(samples()) :: :ok | {:error, term()}
  @doc """
  Executes default validate.

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(arg_3)
    result
  """
  def default_validate([]), do: {:error, :empty_samples}

  def default_validate(samples) do
    if Enum.all?(samples, &is_number/1) do
      :ok
    else
      {:error, :non_numeric_samples}
    end
  end

  @doc """
  Bootstrap confidence interval estimation.

  Uses percentile bootstrap method.

  ## Parameters

  - `module` - The metric module
  - `samples` - Input samples
  - `opts` - Options

  ## Options

  - `:bootstrap_samples` - Number of bootstrap replications (default: 1000)
  - `:confidence_level` - Confidence level (default: 0.95)
  """
  @spec bootstrap_confidence(module(), samples(), opts()) :: %{
          value: metric_value(),
          lower: metric_value(),
          upper: metric_value()
        }
  def bootstrap_confidence(module, samples, opts) do
    n_bootstrap = Keyword.get(opts, :bootstrap_samples, 1000)
    conf_level = Keyword.get(opts, :confidence_level, 0.95)

    point_estimate = module.compute(samples, opts)
    n = length(samples)

    # Generate bootstrap samples
    bootstrap_values =
      for _ <- 1..n_bootstrap do
        resampled = for _ <- 1..n, do: Enum.random(samples)
        module.compute(resampled, opts)
      end
      |> Enum.sort()

    # Percentile method
    alpha = 1 - conf_level
    lower_idx = trunc(n_bootstrap * alpha / 2)
    upper_idx = trunc(n_bootstrap * (1 - alpha / 2))

    %{
      value: point_estimate,
      lower: Enum.at(bootstrap_values, max(lower_idx, 0)),
      upper: Enum.at(bootstrap_values, min(upper_idx, n_bootstrap - 1))
    }
  end

  @doc """
  Compute multiple metrics at once.

  ## Parameters

  - `samples` - Input samples
  - `metrics` - List of metric modules
  - `opts` - Shared options

  ## Returns

  Map of metric IDs to values.

  ## Example

      iex> metrics = [VaR, CVaR, SharpeRatio]
      iex> RiskMetric.compute_all(samples, metrics, confidence: 0.95)
      %{var: -0.15, cvar: -0.22, sharpe_ratio: 1.35}
  """
  @spec compute_all(samples(), [module()], opts()) :: map()
  def compute_all(samples, metrics, opts \\ []) do
    Map.new(metrics, fn module ->
      id =
        if function_exported?(module, :id, 0) do
          module.id()
        else
          module |> Module.split() |> List.last() |> Macro.underscore() |> String.to_atom()
        end

      {id, module.compute(samples, opts)}
    end)
  end

  @doc """
  Compute all metrics with confidence intervals.

  ## Parameters

  - `samples` - Input samples
  - `metrics` - List of metric modules
  - `opts` - Shared options

  ## Returns

  Map of metric IDs to `%{value, lower, upper}` maps.
  """
  @spec compute_all_with_confidence(samples(), [module()], opts()) :: map()
  @doc """
  Computes all with confidence given samples and given metrics.

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compute_all_with_confidence(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compute_all_with_confidence(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compute_all_with_confidence(arg_3, arg_3, arg_3)
    result
  """
  def compute_all_with_confidence(samples, metrics, opts \\ []) do
    Map.new(metrics, fn module ->
      id =
        if function_exported?(module, :id, 0) do
          module.id()
        else
          module |> Module.split() |> List.last() |> Macro.underscore() |> String.to_atom()
        end

      result =
        if function_exported?(module, :compute_with_confidence, 2) do
          module.compute_with_confidence(samples, opts)
        else
          bootstrap_confidence(module, samples, opts)
        end

      {id, result}
    end)
  end

  @doc """
  Generate a risk report from samples.

  Computes multiple metrics and formats as a report.

  ## Parameters

  - `samples` - Input samples
  - `metrics` - List of metric modules
  - `opts` - Options including `:include_confidence`

  ## Returns

  Formatted report map.
  """
  @spec risk_report(samples(), [module()], opts()) :: map()
  @doc """
  Executes risk report.

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.risk_report(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.risk_report(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.risk_report(arg_3, arg_3, arg_3)
    result
  """
  def risk_report(samples, metrics, opts \\ []) do
    include_confidence = Keyword.get(opts, :include_confidence, false)

    results =
      if include_confidence do
        compute_all_with_confidence(samples, metrics, opts)
      else
        compute_all(samples, metrics, opts)
      end

    metric_info =
      Map.new(metrics, fn module ->
        id =
          if function_exported?(module, :id, 0) do
            module.id()
          else
            module |> Module.split() |> List.last() |> Macro.underscore() |> String.to_atom()
          end

        info = %{
          name: module.name(),
          description: module.description()
        }

        info =
          if function_exported?(module, :category, 0) do
            Map.put(info, :category, module.category())
          else
            info
          end

        info =
          if function_exported?(module, :higher_is_better?, 0) do
            Map.put(info, :higher_is_better, module.higher_is_better?())
          else
            info
          end

        {id, info}
      end)

    %{
      sample_count: length(samples),
      computed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      metrics: results,
      metric_info: metric_info
    }
  end

  @doc """
  Compare metrics across multiple sample sets.

  ## Parameters

  - `sample_sets` - Map of names to sample lists
  - `metrics` - List of metric modules
  - `opts` - Computation options

  ## Returns

  Nested map of set names to metric results.

  ## Example

      iex> sets = %{strategy_a: returns_a, strategy_b: returns_b}
      iex> RiskMetric.compare(sets, [VaR, SharpeRatio], confidence: 0.95)
      %{
        strategy_a: %{var: -0.12, sharpe_ratio: 1.5},
        strategy_b: %{var: -0.15, sharpe_ratio: 1.2}
      }
  """
  @spec compare(%{atom() => samples()}, [module()], opts()) :: map()
  def compare(sample_sets, metrics, opts \\ []) do
    Map.new(sample_sets, fn {name, samples} ->
      {name, compute_all(samples, metrics, opts)}
    end)
  end

  @doc """
  Rank sample sets by a specific metric.

  ## Parameters

  - `sample_sets` - Map of names to sample lists
  - `metric` - Metric module to use for ranking
  - `opts` - Computation options

  ## Returns

  List of `{name, value}` tuples sorted by metric value.
  """
  @spec rank(%{atom() => samples()}, module(), opts()) :: [{atom(), metric_value()}]
  @doc """
  Executes rank.

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.rank(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.rank(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.RiskMetric.rank(arg_3, arg_3, arg_3)
    result
  """
  def rank(sample_sets, metric, opts \\ []) do
    higher_is_better =
      if function_exported?(metric, :higher_is_better?, 0) do
        metric.higher_is_better?()
      else
        false
      end

    sample_sets
    |> Enum.map(fn {name, samples} ->
      {name, metric.compute(samples, opts)}
    end)
    |> Enum.sort_by(fn {_name, value} -> value end, if(higher_is_better, do: :desc, else: :asc))
  end
end
