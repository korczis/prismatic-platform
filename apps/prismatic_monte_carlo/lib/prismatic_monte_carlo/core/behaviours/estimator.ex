defmodule PrismaticMonteCarlo.Core.Behaviours.Estimator do
  @moduledoc """
  Behaviour for statistical estimators with online/streaming computation support.

  This behaviour defines a contract for estimators that can process data
  incrementally, enabling real-time statistics computation in Monte Carlo
  simulations without storing all samples.

  ## Design Principles

  - **Online Computation**: Update statistics with each new sample
  - **Numerically Stable**: Use algorithms that avoid catastrophic cancellation
  - **Mergeable**: Combine partial results from parallel computations
  - **Memory Efficient**: Constant memory regardless of sample count

  ## Callbacks

  - `init/0` or `init/1` - Initialize estimator state
  - `update/2` - Incorporate a new value
  - `finalize/1` - Extract final estimate
  - `merge/2` - Combine two estimator states

  ## Common Estimators

  1. **Mean**: Running average
  2. **Variance**: Welford's online algorithm
  3. **Quantile**: t-digest or similar
  4. **Histogram**: Binned counts
  5. **Covariance**: Online covariance matrix

  ## Implementation Example (Welford's Algorithm)

  ```elixir
  defmodule MeanVarianceEstimator do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Estimator

    # State: {count, mean, M2} where M2 = sum of squared differences
    defstruct [:count, :mean, :m2]

    @impl true
    def init, do: %__MODULE__{count: 0, mean: 0.0, m2: 0.0}

    @impl true
    def update(%__MODULE__{count: n, mean: mean, m2: m2}, value) do
      n1 = n + 1
      delta = value - mean
      new_mean = mean + delta / n1
      delta2 = value - new_mean
      new_m2 = m2 + delta * delta2

      %__MODULE__{count: n1, mean: new_mean, m2: new_m2}
    end

    @impl true
    def finalize(%__MODULE__{count: 0}), do: %{mean: nil, variance: nil, count: 0}
    def finalize(%__MODULE__{count: 1, mean: mean}), do: %{mean: mean, variance: nil, count: 1}
    def finalize(%__MODULE__{count: n, mean: mean, m2: m2}) do
      %{
        mean: mean,
        variance: m2 / (n - 1),  # Bessel's correction
        count: n
      }
    end

    @impl true
    def merge(state1, state2) do
      # Chan's parallel algorithm
      n1, n2 = state1.count, state2.count
      n = n1 + n2

      if n == 0 do
        init()
      else
        delta = state2.mean - state1.mean
        mean = (n1 * state1.mean + n2 * state2.mean) / n
        m2 = state1.m2 + state2.m2 + delta * delta * n1 * n2 / n

        %__MODULE__{count: n, mean: mean, m2: m2}
      end
    end
  end
  ```

  ## Parallel Processing

  The `merge/2` callback enables parallel estimation:

  ```elixir
  # Split data into chunks
  chunks = Enum.chunk_every(samples, 1000)

  # Process chunks in parallel
  partial_states = Task.async_stream(chunks, fn chunk ->
    Enum.reduce(chunk, MyEstimator.init(), &MyEstimator.update(&2, &1))
  end)
  |> Enum.map(fn {:ok, state} -> state end)

  # Merge all partial states
  final_state = Enum.reduce(partial_states, MyEstimator.init(), &MyEstimator.merge/2)

  # Get final estimate
  result = MyEstimator.finalize(final_state)
  ```

  ## Property Testing

  Estimators should satisfy:

  1. **Consistency**: Estimate converges to true value as n -> infinity
  2. **Merge Associativity**: merge(a, merge(b, c)) == merge(merge(a, b), c)
  3. **Merge Commutativity**: merge(a, b) == merge(b, a) (for most estimators)
  4. **Update/Merge Equivalence**: Sequential updates == merged batches
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Estimator state (implementation-specific)"
  @type state :: any()

  @typedoc "Input value to incorporate"
  @type value :: number()

  @typedoc "Final estimated result"
  @type result :: any()

  @typedoc "Initialization options"
  @type opts :: keyword()

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Initialize the estimator state.

  Creates the initial state for accumulating statistics.
  Called once before processing begins.

  ## Returns

  The initial estimator state (typically a struct with zero counts).

  ## Example

      iex> state = MeanEstimator.init()
      %MeanEstimator{count: 0, sum: 0.0}
  """
  @callback init() :: state()

  @doc """
  Update the estimator with a new value.

  Incorporates a single observation into the running estimate.
  Must be numerically stable for large numbers of updates.

  ## Parameters

  - `state` - Current estimator state
  - `value` - New observation to incorporate

  ## Returns

  Updated estimator state.

  ## Example

      iex> state = MeanEstimator.init()
      iex> state = MeanEstimator.update(state, 5.0)
      iex> state = MeanEstimator.update(state, 3.0)
      %MeanEstimator{count: 2, sum: 8.0}

  ## Implementation Notes

  - Use numerically stable algorithms (e.g., Welford's for variance)
  - Avoid catastrophic cancellation
  - Consider overflow for very large counts
  """
  @callback update(state(), value()) :: state()

  @doc """
  Extract the final estimate from the accumulated state.

  Computes and returns the final statistical estimate(s).

  ## Parameters

  - `state` - Final estimator state

  ## Returns

  The estimated value(s), typically a number or map of statistics.

  ## Example

      iex> state = MeanEstimator.init()
      iex> state = MeanEstimator.update(state, 5.0)
      iex> state = MeanEstimator.update(state, 3.0)
      iex> MeanEstimator.finalize(state)
      4.0

  ## Implementation Notes

  - Handle edge cases (e.g., count == 0)
  - Apply corrections if needed (e.g., Bessel's correction for variance)
  """
  @callback finalize(state()) :: result()

  @doc """
  Merge two estimator states.

  Combines partial states from parallel computations into a single state.
  Essential for distributed/parallel Monte Carlo.

  ## Parameters

  - `state1` - First estimator state
  - `state2` - Second estimator state

  ## Returns

  Combined estimator state.

  ## Properties

  - Should be associative: merge(a, merge(b, c)) == merge(merge(a, b), c)
  - Usually commutative: merge(a, b) == merge(b, a)
  - Identity: merge(state, init()) == state

  ## Example

      iex> state1 = MeanEstimator.init() |> MeanEstimator.update(2.0)
      iex> state2 = MeanEstimator.init() |> MeanEstimator.update(4.0)
      iex> merged = MeanEstimator.merge(state1, state2)
      iex> MeanEstimator.finalize(merged)
      3.0
  """
  @callback merge(state(), state()) :: state()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Initialize the estimator with options.

  Alternative to `init/0` that accepts configuration options.

  ## Parameters

  - `opts` - Keyword list of options

  ## Returns

  Configured initial state.
  """
  @callback init(opts()) :: state()

  @doc """
  Update with multiple values at once.

  Batch update for efficiency.

  ## Parameters

  - `state` - Current estimator state
  - `values` - List of values to incorporate

  ## Returns

  Updated estimator state.
  """
  @callback update_batch(state(), [value()]) :: state()

  @doc """
  Get current estimate without finalizing.

  Peek at the running estimate.

  ## Parameters

  - `state` - Current estimator state

  ## Returns

  Current estimate (may be partial/approximate).
  """
  @callback peek(state()) :: result()

  @doc """
  Get the count of observations.

  ## Parameters

  - `state` - Current estimator state

  ## Returns

  Number of observations incorporated.
  """
  @callback count(state()) :: non_neg_integer()

  @optional_callbacks [init: 1, update_batch: 2, peek: 1, count: 1]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides defaults for:
  - `init/1` - calls `init/0`
  - `update_batch/2` - iteratively calls `update/2`
  - `peek/1` - calls `finalize/1`

  ## Example

      defmodule MyEstimator do
        use PrismaticMonteCarlo.Core.Behaviours.Estimator

        defstruct [:count, :sum]

        @impl true
        def init, do: %__MODULE__{count: 0, sum: 0.0}

        @impl true
        def update(%__MODULE__{count: n, sum: s}, value) do
          %__MODULE__{count: n + 1, sum: s + value}
        end

        @impl true
        def finalize(%__MODULE__{count: 0}), do: nil
        def finalize(%__MODULE__{count: n, sum: s}), do: s / n

        @impl true
        def merge(s1, s2) do
          %__MODULE__{count: s1.count + s2.count, sum: s1.sum + s2.sum}
        end
      end
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.Estimator

      @doc """
      Initialize with options.
      Default: ignores opts and calls `init/0`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Estimator
      def init(_opts), do: init()

      @doc """
      Batch update.
      Default: iteratively calls `update/2`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Estimator
      def update_batch(state, values) do
        Enum.reduce(values, state, &update(&2, &1))
      end

      @doc """
      Peek at current estimate.
      Default: calls `finalize/1`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Estimator
      def peek(state), do: finalize(state)

      defoverridable init: 1, update_batch: 2, peek: 1
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Process a list of values through an estimator.

  ## Parameters

  - `module` - The estimator module
  - `values` - List of values to process

  ## Returns

  The final result.

  ## Example

      iex> Estimator.estimate(MeanEstimator, [1, 2, 3, 4, 5])
      3.0
  """
  @spec estimate(module(), [value()]) :: result()
  def estimate(module, values) do
    values
    |> Enum.reduce(module.init(), &module.update(&2, &1))
    |> module.finalize()
  end

  @doc """
  Process values in parallel chunks and merge results.

  ## Parameters

  - `module` - The estimator module
  - `values` - List of values to process
  - `opts` - Options (`:chunk_size`, `:max_concurrency`)

  ## Returns

  The final result.

  ## Example

      iex> Estimator.parallel_estimate(MeanEstimator, samples, chunk_size: 10_000)
      3.14159
  """
  @spec parallel_estimate(module(), [value()], keyword()) :: result()
  def parallel_estimate(module, values, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, 10_000)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())

    values
    |> Enum.chunk_every(chunk_size)
    |> Task.async_stream(
      fn chunk ->
        Enum.reduce(chunk, module.init(), &module.update(&2, &1))
      end,
      max_concurrency: max_concurrency
    )
    |> Enum.map(fn {:ok, state} -> state end)
    |> Enum.reduce(module.init(), &module.merge/2)
    |> module.finalize()
  end

  @doc """
  Create a stream processor for an estimator.

  Returns a function that processes a stream of values.

  ## Parameters

  - `module` - The estimator module

  ## Returns

  A function `(Enumerable.t()) -> result()`
  """
  @spec stream_processor(module()) :: (Enumerable.t() -> result())
  @doc """
  Executes stream processor.

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.stream_processor(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.stream_processor(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.stream_processor(arg_3)
    result
  """
  def stream_processor(module) do
    fn stream ->
      stream
      |> Enum.reduce(module.init(), &module.update(&2, &1))
      |> module.finalize()
    end
  end

  @doc """
  Create a stateful estimator process.

  Returns a GenServer-like interface for accumulating estimates.

  ## Parameters

  - `module` - The estimator module
  - `opts` - Options for `init/1`

  ## Returns

  `{:ok, pid}` of the estimator process.
  """
  @spec start_accumulator(module(), keyword()) :: {:ok, pid()}
  @doc """
  Starts accumulator given module.

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.start_accumulator(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.start_accumulator(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.start_accumulator(arg_3, arg_3)
    result
  """
  def start_accumulator(module, opts \\ []) do
    initial_state =
      if function_exported?(module, :init, 1) do
        module.init(opts)
      else
        module.init()
      end

    Agent.start_link(fn -> {module, initial_state} end)
  end

  @doc """
  Update an accumulator process with a value.

  ## Parameters

  - `accumulator` - PID of the accumulator
  - `value` - Value to incorporate
  """
  @spec accumulator_update(pid(), value()) :: :ok
  @doc """
  Executes accumulator update.

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_update([], arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_update([], arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_update([], arg_3)
    result
  """
  def accumulator_update(accumulator, value) do
    Agent.update(accumulator, fn {module, state} ->
      {module, module.update(state, value)}
    end)
  end

  @doc """
  Get the current estimate from an accumulator.

  ## Parameters

  - `accumulator` - PID of the accumulator

  ## Returns

  The current estimate.
  """
  @spec accumulator_get(pid()) :: result()
  @doc """
  Executes accumulator get.

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_get([])
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_get([])
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Estimator.accumulator_get([])
    result
  """
  def accumulator_get(accumulator) do
    Agent.get(accumulator, fn {module, state} ->
      module.finalize(state)
    end)
  end

  @doc """
  Combine multiple estimators into a composite estimator.

  ## Parameters

  - `estimators` - List of `{name, module}` tuples

  ## Returns

  A map of results keyed by name.

  ## Example

      iex> estimators = [mean: MeanEstimator, var: VarianceEstimator]
      iex> Estimator.composite_estimate(estimators, samples)
      %{mean: 3.14, var: 0.01}
  """
  @spec composite_estimate([{atom(), module()}], [value()]) :: map()
  def composite_estimate(estimators, values) do
    initial_states =
      Map.new(estimators, fn {name, module} ->
        {name, {module, module.init()}}
      end)

    final_states =
      Enum.reduce(values, initial_states, fn value, states ->
        Map.new(states, fn {name, {module, state}} ->
          {name, {module, module.update(state, value)}}
        end)
      end)

    Map.new(final_states, fn {name, {module, state}} ->
      {name, module.finalize(state)}
    end)
  end
end
