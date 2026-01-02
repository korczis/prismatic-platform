defmodule PrismaticMonteCarlo.Core.Behaviours.Convergence do
  @moduledoc """
  Behaviour for convergence detection in Monte Carlo simulations.

  This behaviour defines a contract for monitoring simulation convergence,
  enabling early stopping when estimates have stabilized to sufficient precision.

  ## Design Principles

  - **Online Detection**: Process samples incrementally
  - **Stateful Tracking**: Maintain convergence state across updates
  - **Configurable Criteria**: Multiple convergence criteria supported
  - **Confidence Estimation**: Track certainty of convergence

  ## Convergence Methods

  1. **Relative Standard Error**: std_error / |mean| < threshold
  2. **Absolute Standard Error**: std_error < threshold
  3. **Geweke Test**: Compare early and late chain segments
  4. **Gelman-Rubin (R-hat)**: Multi-chain convergence diagnostic
  5. **Effective Sample Size**: ESS > threshold
  6. **Running Mean Stability**: Mean change < threshold
  7. **Variance Stability**: Variance change < threshold

  ## Callbacks

  - `init/1` - Initialize convergence detector state
  - `check/2` - Check convergence with new value
  - `confidence/1` - Current confidence in convergence
  - `reset/1` - Reset detector state (optional)
  - `diagnostics/1` - Get diagnostic information (optional)

  ## Implementation Example

  ```elixir
  defmodule RelativeStandardErrorConvergence do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Convergence

    defstruct [:threshold, :min_samples, :count, :mean, :m2]

    @impl true
    def init(opts) do
      %__MODULE__{
        threshold: Keyword.get(opts, :threshold, 0.01),
        min_samples: Keyword.get(opts, :min_samples, 100),
        count: 0,
        mean: 0.0,
        m2: 0.0
      }
    end

    @impl true
    def check(state, value) do
      # Welford's online update
      n = state.count + 1
      delta = value - state.mean
      new_mean = state.mean + delta / n
      delta2 = value - new_mean
      new_m2 = state.m2 + delta * delta2

      new_state = %{state | count: n, mean: new_mean, m2: new_m2}

      converged = if n >= state.min_samples and abs(new_mean) > 1.0e-10 do
        variance = new_m2 / (n - 1)
        std_error = :math.sqrt(variance / n)
        relative_error = std_error / abs(new_mean)
        relative_error < state.threshold
      else
        false
      end

      {converged, new_state}
    end

    @impl true
    def confidence(%__MODULE__{count: n, mean: mean, m2: m2, threshold: threshold}) do
      if n < 2 or abs(mean) < 1.0e-10 do
        0.0
      else
        variance = m2 / (n - 1)
        std_error = :math.sqrt(variance / n)
        relative_error = std_error / abs(mean)

        # Confidence based on how close we are to threshold
        # 1.0 means exactly at threshold, >1 means converged
        ratio = threshold / max(relative_error, 1.0e-10)
        min(ratio, 1.0)
      end
    end
  end
  ```

  ## Usage Pattern

  ```elixir
  # Initialize detector
  detector = MyConvergence.init(threshold: 0.01)

  # Process samples
  {converged, detector} =
    Enum.reduce_while(samples, {false, detector}, fn sample, {_, state} ->
      {converged, new_state} = MyConvergence.check(state, sample)

      if converged do
        {:halt, {true, new_state}}
      else
        {:cont, {false, new_state}}
      end
    end)

  # Check confidence
  confidence = MyConvergence.confidence(detector)
  ```

  ## Multiple Criteria

  Can combine multiple convergence criteria:

  ```elixir
  detectors = [
    RelativeStdError.init(threshold: 0.01),
    RunningMeanStability.init(window: 1000, threshold: 0.001)
  ]

  # All must agree for convergence
  all_converged = Enum.all?(detectors, fn d ->
    elem(MyDetector.check(d, value), 0)
  end)
  ```
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Convergence detector state"
  @type state :: any()

  @typedoc "Observed value"
  @type value :: number()

  @typedoc "Initialization options"
  @type opts :: keyword()

  @typedoc "Confidence level (0.0 to 1.0)"
  @type confidence_level :: float()

  @typedoc "Check result: converged? and new state"
  @type check_result :: {converged :: boolean(), state()}

  @typedoc "Diagnostic information"
  @type diagnostics :: map()

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Initialize the convergence detector state.

  Creates initial state with configured thresholds and criteria.

  ## Parameters

  - `opts` - Configuration options

  ## Common Options

  - `:threshold` - Convergence threshold (interpretation depends on method)
  - `:min_samples` - Minimum samples before checking (default: 100)
  - `:window_size` - Window for moving averages (if applicable)

  ## Returns

  Initial detector state.

  ## Example

      iex> state = MyConvergence.init(threshold: 0.01, min_samples: 1000)
      %MyConvergence{threshold: 0.01, min_samples: 1000, ...}
  """
  @callback init(opts()) :: state()

  @doc """
  Check convergence with a new value.

  Updates internal statistics and determines if convergence
  criteria have been met.

  ## Parameters

  - `state` - Current detector state
  - `value` - New observation

  ## Returns

  A tuple `{converged?, new_state}` where:
  - `converged?` is `true` if convergence criteria are met
  - `new_state` is the updated detector state

  ## Example

      iex> {converged, state2} = MyConvergence.check(state, 3.14159)
      {false, %MyConvergence{count: 101, ...}}

      iex> {converged, state_final} = Enum.reduce(more_samples, state2, ...)
      {true, %MyConvergence{count: 5000, ...}}
  """
  @callback check(state(), value()) :: check_result()

  @doc """
  Get current confidence in convergence.

  Returns a value between 0 and 1 indicating how confident
  the detector is that convergence has been achieved or is near.

  ## Parameters

  - `state` - Current detector state

  ## Returns

  Confidence level from 0.0 (no confidence) to 1.0 (fully converged).

  ## Interpretation

  - 0.0 - 0.3: Far from convergence
  - 0.3 - 0.7: Approaching convergence
  - 0.7 - 0.9: Near convergence
  - 0.9 - 1.0: Effectively converged

  ## Example

      iex> MyConvergence.confidence(state)
      0.85
  """
  @callback confidence(state()) :: confidence_level()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Reset the detector to initial state.

  Clears accumulated statistics while keeping configuration.

  ## Parameters

  - `state` - Current state

  ## Returns

  Reset state.
  """
  @callback reset(state()) :: state()

  @doc """
  Get diagnostic information.

  Returns detailed statistics about the convergence check.

  ## Parameters

  - `state` - Current state

  ## Returns

  Map with diagnostic information such as:
  - `:count` - Number of samples processed
  - `:mean` - Current mean estimate
  - `:std_error` - Current standard error
  - `:relative_error` - Current relative error
  - `:threshold` - Convergence threshold
  """
  @callback diagnostics(state()) :: diagnostics()

  @doc """
  Check convergence with a batch of values.

  More efficient than checking one at a time.

  ## Parameters

  - `state` - Current state
  - `values` - List of new values

  ## Returns

  `{converged?, new_state}` tuple.
  """
  @callback check_batch(state(), [value()]) :: check_result()

  @doc """
  Estimate remaining iterations to convergence.

  Uses current convergence rate to predict when
  threshold will be reached.

  ## Parameters

  - `state` - Current state

  ## Returns

  Estimated iterations remaining, or `:unknown` if cannot estimate.
  """
  @callback estimate_remaining(state()) :: non_neg_integer() | :unknown

  @optional_callbacks [reset: 1, diagnostics: 1, check_batch: 2, estimate_remaining: 1]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides defaults for:
  - `reset/1` - re-calls init with original options
  - `check_batch/2` - iterative check calls
  - `estimate_remaining/1` - returns :unknown
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.Convergence

      @doc """
      Reset detector.
      Default: re-initializes
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Convergence
      def reset(state) do
        # Try to preserve threshold and min_samples if they exist
        opts = []

        opts =
          if Map.has_key?(state, :threshold), do: [threshold: state.threshold] ++ opts, else: opts

        opts =
          if Map.has_key?(state, :min_samples),
            do: [min_samples: state.min_samples] ++ opts,
            else: opts

        init(opts)
      end

      @doc """
      Check batch of values.
      Default: iterative check
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Convergence
      def check_batch(state, values) do
        Enum.reduce_while(values, {false, state}, fn value, {_, current_state} ->
          {converged, new_state} = check(current_state, value)

          if converged do
            {:halt, {true, new_state}}
          else
            {:cont, {false, new_state}}
          end
        end)
      end

      @doc """
      Estimate remaining iterations.
      Default: unknown
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Convergence
      def estimate_remaining(_state), do: :unknown

      defoverridable reset: 1, check_batch: 2, estimate_remaining: 1
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Process samples through a convergence detector.

  Returns convergence status and final state.

  ## Parameters

  - `module` - Convergence detector module
  - `samples` - Enumerable of samples
  - `opts` - Init options for detector

  ## Returns

  Map with `:converged`, `:samples_processed`, `:confidence`, `:state`.
  """
  @spec process(module(), Enumerable.t(), opts()) :: map()
  @doc """
  Executes process.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.process(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.process(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.process(arg_3, arg_3, arg_3)
    result
  """
  def process(module, samples, opts \\ []) do
    initial_state = module.init(opts)

    {converged, final_state, count} =
      Enum.reduce_while(samples, {false, initial_state, 0}, fn sample, {_, state, n} ->
        {converged, new_state} = module.check(state, sample)

        if converged do
          {:halt, {true, new_state, n + 1}}
        else
          {:cont, {false, new_state, n + 1}}
        end
      end)

    %{
      converged: converged,
      samples_processed: count,
      confidence: module.confidence(final_state),
      state: final_state
    }
  end

  @doc """
  Create a convergence-checking stream wrapper.

  Wraps a sample stream to stop when converged.

  ## Parameters

  - `module` - Convergence detector module
  - `sample_stream` - Stream of samples
  - `opts` - Init options

  ## Returns

  Stream that stops when converged.
  """
  @spec converging_stream(module(), Enumerable.t(), opts()) :: Enumerable.t()
  @doc """
  Executes converging stream.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.converging_stream(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.converging_stream(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.converging_stream(arg_3, arg_3, arg_3)
    result
  """
  def converging_stream(module, sample_stream, opts \\ []) do
    initial_state = module.init(opts)

    sample_stream
    |> Stream.transform(initial_state, fn sample, state ->
      {converged, new_state} = module.check(state, sample)

      if converged do
        {:halt, new_state}
      else
        {[sample], new_state}
      end
    end)
  end

  @doc """
  Combine multiple convergence detectors.

  All detectors must agree for convergence.

  ## Parameters

  - `detectors` - List of `{module, state}` tuples

  ## Returns

  Combined check function and initial states.
  """
  @spec combine([{module(), state()}]) :: {(value() -> check_result()), [state()]}
  @doc """
  Executes combine.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.combine(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.combine(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.combine(arg_3)
    result
  """
  def combine(detectors) do
    states = Enum.map(detectors, fn {_module, state} -> state end)
    modules = Enum.map(detectors, fn {module, _state} -> module end)

    check_fn = fn value, current_states ->
      {results, new_states} =
        Enum.zip(modules, current_states)
        |> Enum.map(fn {module, state} -> module.check(state, value) end)
        |> Enum.unzip()

      all_converged = Enum.all?(results)
      {all_converged, new_states}
    end

    {check_fn, states}
  end

  @doc """
  Create a convergence detector that requires N consecutive converged checks.

  Reduces false positives from transient convergence.

  ## Parameters

  - `module` - Base convergence module
  - `opts` - Options including `:required_consecutive` (default: 5)

  ## Returns

  Wrapped detector functions.
  """
  @spec with_consecutive_requirement(module(), opts()) :: map()
  @doc """
  Returns with consecutive requirement given module.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.with_consecutive_requirement(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.with_consecutive_requirement(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.with_consecutive_requirement(arg_3, arg_3)
    result
  """
  def with_consecutive_requirement(module, opts \\ []) do
    required = Keyword.get(opts, :required_consecutive, 5)
    base_opts = Keyword.delete(opts, :required_consecutive)

    %{
      init: fn ->
        %{
          base_state: module.init(base_opts),
          consecutive_count: 0,
          required: required,
          module: module
        }
      end,
      check: fn state, value ->
        {base_converged, new_base_state} = module.check(state.base_state, value)

        new_consecutive =
          if base_converged do
            state.consecutive_count + 1
          else
            0
          end

        new_state = %{state | base_state: new_base_state, consecutive_count: new_consecutive}

        {new_consecutive >= required, new_state}
      end,
      confidence: fn state ->
        base_confidence = module.confidence(state.base_state)
        consecutive_ratio = state.consecutive_count / state.required
        # Blend base confidence with consecutive progress
        base_confidence * 0.7 + min(consecutive_ratio, 1.0) * 0.3
      end
    }
  end

  @doc """
  Compute effective sample size (ESS) from autocorrelated samples.

  Uses the initial sequence estimator.

  ## Parameters

  - `samples` - List of samples
  - `max_lag` - Maximum lag to consider (default: length / 2)

  ## Returns

  Effective sample size estimate.
  """
  @spec effective_sample_size([number()], keyword()) :: float()
  @doc """
  Executes effective sample size.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.effective_sample_size(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.effective_sample_size(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.effective_sample_size(arg_3, arg_3)
    result
  """
  def effective_sample_size(samples, opts \\ []) do
    n = length(samples)
    max_lag = Keyword.get(opts, :max_lag, div(n, 2))

    mean = Enum.sum(samples) / n
    centered = Enum.map(samples, &(&1 - mean))

    # Compute variance
    var = Enum.reduce(centered, 0.0, fn x, acc -> acc + x * x end) / n

    if var < 1.0e-10 do
      # No variance, all samples identical
      1.0
    else
      # Compute autocorrelations up to max_lag
      autocorr_sum =
        1..max_lag
        |> Enum.reduce_while(0.0, fn lag, acc ->
          acf = autocorrelation(centered, lag, var)

          if acf < 0 do
            # Stop at first negative autocorrelation (initial sequence estimator)
            {:halt, acc}
          else
            {:cont, acc + 2 * acf}
          end
        end)

      n / (1 + autocorr_sum)
    end
  end

  # Compute autocorrelation at given lag
  defp autocorrelation(centered, lag, var) do
    n = length(centered)

    sum =
      Enum.zip(Enum.take(centered, n - lag), Enum.drop(centered, lag))
      |> Enum.reduce(0.0, fn {x, y}, acc -> acc + x * y end)

    sum / (n * var)
  end

  @doc """
  Compute the Geweke diagnostic for MCMC convergence.

  Compares means of first and last portions of the chain.

  ## Parameters

  - `samples` - List of samples (should be from single chain)
  - `opts` - Options

  ## Options

  - `:first_fraction` - Fraction of chain for first segment (default: 0.1)
  - `:last_fraction` - Fraction of chain for last segment (default: 0.5)

  ## Returns

  Map with `:z_score` and `:converged` (|z| < 2 suggests convergence).
  """
  @spec geweke_diagnostic([number()], opts()) :: map()
  @doc """
  Executes geweke diagnostic.

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.geweke_diagnostic(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.geweke_diagnostic(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Convergence.geweke_diagnostic(arg_3, arg_3)
    result
  """
  def geweke_diagnostic(samples, opts \\ []) do
    first_frac = Keyword.get(opts, :first_fraction, 0.1)
    last_frac = Keyword.get(opts, :last_fraction, 0.5)

    n = length(samples)
    first_n = trunc(n * first_frac)
    last_n = trunc(n * last_frac)

    first_samples = Enum.take(samples, first_n)
    last_samples = Enum.take(samples, -last_n)

    first_mean = Enum.sum(first_samples) / first_n
    last_mean = Enum.sum(last_samples) / last_n

    first_var = variance(first_samples, first_mean)
    last_var = variance(last_samples, last_mean)

    # Spectral density at frequency zero (simplified)
    first_se = :math.sqrt(first_var / first_n)
    last_se = :math.sqrt(last_var / last_n)

    z_score = (first_mean - last_mean) / :math.sqrt(first_se * first_se + last_se * last_se)

    %{
      z_score: z_score,
      converged: abs(z_score) < 2.0,
      first_mean: first_mean,
      last_mean: last_mean
    }
  end

  defp variance(samples, mean) do
    n = length(samples)

    Enum.reduce(samples, 0.0, fn x, acc ->
      diff = x - mean
      acc + diff * diff
    end) / max(n - 1, 1)
  end
end
