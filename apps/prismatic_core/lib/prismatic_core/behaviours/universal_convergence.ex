defmodule PrismaticCore.Behaviours.UniversalConvergence do
  @moduledoc """
  Universal Convergence Behaviour - Cross-Domain Convergence Detection.

  This behaviour provides a unified interface for convergence detection across
  all Prismatic Platform domains, enabling consistent convergence patterns for:

  - **Monte Carlo Simulations**: Statistical convergence detection
  - **NABLA Cognitive Processing**: Epistemic state convergence
  - **Evolutionary Algorithms**: Fitness and diversity convergence
  - **Mycelial Networks**: Pattern propagation convergence

  ## Design Principles

  1. **Domain-Agnostic**: Works with any convergence criteria
  2. **Stateful Tracking**: Maintains convergence state across updates
  3. **Confidence-Based**: Provides confidence levels, not just boolean
  4. **Mycelial-Ready**: Integrates with pattern propagation network

  ## Callbacks

  Required:
  - `init/1` - Initialize convergence detector state
  - `update/2` - Update state with new observation
  - `converged?/1` - Check if convergence criteria met
  - `confidence/1` - Get current confidence level (0.0-1.0)

  Optional:
  - `reset/1` - Reset to initial state
  - `diagnostics/1` - Get diagnostic information
  - `estimate_remaining/1` - Estimate iterations to convergence

  ## Implementation Example

      defmodule MyConvergence do
        use PrismaticCore.Behaviours.UniversalConvergence

        defstruct [:threshold, :count, :sum, :sum_sq]

        @impl true
        def init(opts) do
          %__MODULE__{
            threshold: Keyword.get(opts, :threshold, 0.01),
            count: 0,
            sum: 0.0,
            sum_sq: 0.0
          }
        end

        @impl true
        def update(state, value) do
          %{state |
            count: state.count + 1,
            sum: state.sum + value,
            sum_sq: state.sum_sq + value * value
          }
        end

        @impl true
        def converged?(state) do
          state.count >= 100 and standard_error(state) < state.threshold
        end

        @impl true
        def confidence(state) do
          if state.count < 10, do: 0.0, else: min(1.0, state.threshold / standard_error(state))
        end

        defp standard_error(%{count: n, sum: sum, sum_sq: sum_sq}) when n > 1 do
          mean = sum / n
          variance = (sum_sq - n * mean * mean) / (n - 1)
          :math.sqrt(variance / n)
        end
        defp standard_error(_), do: 1.0
      end

  ## Cross-Domain Usage

      # Monte Carlo
      mc_detector = MonteCarlo.Convergence.new(threshold: 0.01)

      # NABLA
      nabla_detector = Nabla.ConvergenceDetector.new(threshold: 0.95)

      # EvoStats
      evo_detector = EvoStats.Convergence.new(stagnation_threshold: 20)

      # Universal interface works with all
      all_converged = Enum.all?([mc_detector, nabla_detector, evo_detector], fn d ->
        PrismaticCore.Behaviours.UniversalConvergence.converged?(d)
      end)
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Convergence detector state"
  @type state :: term()

  @typedoc "Observed value (number, map, or any observable)"
  @type observation :: term()

  @typedoc "Initialization options"
  @type opts :: keyword()

  @typedoc "Confidence level (0.0 to 1.0)"
  @type confidence_level :: float()

  @typedoc "Diagnostic information"
  @type diagnostics :: map()

  @typedoc "Convergence domain identifier"
  @type domain :: :monte_carlo | :nabla | :evolution | :mycelial | :custom

  @typedoc "Convergence result with metadata"
  @type convergence_result :: %{
          converged: boolean(),
          confidence: confidence_level(),
          domain: domain(),
          iterations: non_neg_integer(),
          diagnostics: diagnostics()
        }

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Initialize the convergence detector state.

  ## Parameters

  - `opts` - Configuration options (domain-specific)

  ## Common Options

  - `:threshold` - Convergence threshold
  - `:min_samples` - Minimum samples before checking
  - `:window_size` - Window for moving averages

  ## Returns

  Initial detector state.
  """
  @callback init(opts()) :: state()

  @doc """
  Update detector state with a new observation.

  ## Parameters

  - `state` - Current detector state
  - `observation` - New observation (domain-specific type)

  ## Returns

  Updated detector state.
  """
  @callback update(state(), observation()) :: state()

  @doc """
  Check if convergence criteria have been met.

  ## Parameters

  - `state` - Current detector state

  ## Returns

  `true` if converged, `false` otherwise.
  """
  @callback converged?(state()) :: boolean()

  @doc """
  Get current confidence in convergence.

  ## Parameters

  - `state` - Current detector state

  ## Returns

  Confidence level from 0.0 (no confidence) to 1.0 (fully converged).

  ## Interpretation

  - 0.0 - 0.3: Far from convergence
  - 0.3 - 0.7: Approaching convergence
  - 0.7 - 0.9: Near convergence
  - 0.9 - 1.0: Effectively converged
  """
  @callback confidence(state()) :: confidence_level()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Reset detector to initial state.

  Clears accumulated statistics while keeping configuration.
  """
  @callback reset(state()) :: state()

  @doc """
  Get diagnostic information about convergence state.

  Returns domain-specific metrics for debugging and monitoring.
  """
  @callback diagnostics(state()) :: diagnostics()

  @doc """
  Estimate remaining iterations to convergence.

  Returns estimated iterations, or `:unknown` if cannot estimate.
  """
  @callback estimate_remaining(state()) :: non_neg_integer() | :unknown

  @doc """
  Get the domain this detector operates in.
  """
  @callback domain(state()) :: domain()

  @optional_callbacks [reset: 1, diagnostics: 1, estimate_remaining: 1, domain: 1]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to implement the UniversalConvergence behaviour.

  Provides default implementations for optional callbacks.

  ## Options

  - `:domain` - The convergence domain (default: :custom)
  """
  defmacro __using__(opts) do
    domain = Keyword.get(opts, :domain, :custom)

    quote do
      @behaviour PrismaticCore.Behaviours.UniversalConvergence

      @doc """
      Reset detector to initial state.
      Default: re-initializes with preserved options.
      """
      @impl PrismaticCore.Behaviours.UniversalConvergence
      def reset(state) do
        opts =
          state
          |> Map.from_struct()
          |> Enum.filter(fn {k, _v} -> k in [:threshold, :min_samples, :window_size] end)
          |> Keyword.new()

        init(opts)
      end

      @doc """
      Get diagnostic information.
      Default: returns state as map.
      """
      @impl PrismaticCore.Behaviours.UniversalConvergence
      def diagnostics(state) do
        state
        |> Map.from_struct()
        |> Map.put(:converged, converged?(state))
        |> Map.put(:confidence, confidence(state))
      end

      @doc """
      Estimate remaining iterations.
      Default: unknown.
      """
      @impl PrismaticCore.Behaviours.UniversalConvergence
      def estimate_remaining(_state), do: :unknown

      @doc """
      Get the convergence domain.
      """
      @impl PrismaticCore.Behaviours.UniversalConvergence
      def domain(_state), do: unquote(domain)

      defoverridable reset: 1, diagnostics: 1, estimate_remaining: 1, domain: 1
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Process a stream of observations through a convergence detector.

  Stops early when convergence is detected.

  ## Parameters

  - `module` - Convergence detector module
  - `observations` - Enumerable of observations
  - `opts` - Init options for detector

  ## Returns

  Convergence result with final state.
  """
  @spec process(module(), Enumerable.t(), opts()) :: convergence_result()
  @doc """
  Executes process.

    iex> PrismaticCore.Behaviours.UniversalConvergence.process(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.process(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.process(arg_3, arg_3, arg_3)
    result
  """
  def process(module, observations, opts \\ []) do
    initial_state = module.init(opts)

    {final_state, count} =
      Enum.reduce_while(observations, {initial_state, 0}, fn obs, {state, n} ->
        new_state = module.update(state, obs)

        if module.converged?(new_state) do
          {:halt, {new_state, n + 1}}
        else
          {:cont, {new_state, n + 1}}
        end
      end)

    domain =
      if function_exported?(module, :domain, 1) do
        module.domain(final_state)
      else
        :custom
      end

    diagnostics =
      if function_exported?(module, :diagnostics, 1) do
        module.diagnostics(final_state)
      else
        %{}
      end

    %{
      converged: module.converged?(final_state),
      confidence: module.confidence(final_state),
      domain: domain,
      iterations: count,
      diagnostics: diagnostics
    }
  end

  @doc """
  Check multiple detectors for unanimous convergence.

  ## Parameters

  - `detectors` - List of `{module, state}` tuples

  ## Returns

  `true` if all detectors have converged.
  """
  @spec all_converged?([{module(), state()}]) :: boolean()
  def all_converged?(detectors) do
    Enum.all?(detectors, fn {module, state} -> module.converged?(state) end)
  end

  @doc """
  Check if any detector has converged.

  ## Parameters

  - `detectors` - List of `{module, state}` tuples

  ## Returns

  `true` if any detector has converged.
  """
  @spec any_converged?([{module(), state()}]) :: boolean()
  def any_converged?(detectors) do
    Enum.any?(detectors, fn {module, state} -> module.converged?(state) end)
  end

  @doc """
  Get aggregate confidence across multiple detectors.

  ## Parameters

  - `detectors` - List of `{module, state}` tuples
  - `opts` - Options
    - `:method` - Aggregation method (:mean, :min, :max, :weighted)

  ## Returns

  Aggregate confidence level.
  """
  @spec aggregate_confidence([{module(), state()}], keyword()) :: confidence_level()
  @doc """
  Executes aggregate confidence.

    iex> PrismaticCore.Behaviours.UniversalConvergence.aggregate_confidence(arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.aggregate_confidence(arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.aggregate_confidence(arg_3, arg_3)
    result
  """
  def aggregate_confidence(detectors, opts \\ []) do
    method = Keyword.get(opts, :method, :mean)

    confidences =
      Enum.map(detectors, fn {module, state} -> module.confidence(state) end)

    case method do
      :mean ->
        case confidences do
          [] -> 0.0
          [_ | _] ->
            {sum, count} = Enum.reduce(confidences, {0.0, 0}, fn c, {s, n} -> {s + c, n + 1} end)
            sum / count
        end

      :min ->
        Enum.min(confidences, fn -> 0.0 end)

      :max ->
        Enum.max(confidences, fn -> 0.0 end)

      :weighted ->
        weights = Keyword.get(opts, :weights, List.duplicate(1.0, length(detectors)))

        {weighted_sum, total_weight} =
          Enum.zip(confidences, weights)
          |> Enum.reduce({0.0, 0.0}, fn {c, w}, {sum, total} ->
            {sum + c * w, total + w}
          end)

        if total_weight > 0, do: weighted_sum / total_weight, else: 0.0
    end
  end

  @doc """
  Create a convergence-checking stream wrapper.

  Wraps an observation stream to stop when converged.

  ## Parameters

  - `module` - Convergence detector module
  - `observations` - Stream of observations
  - `opts` - Init options

  ## Returns

  Stream that stops when converged.
  """
  @spec converging_stream(module(), Enumerable.t(), opts()) :: Enumerable.t()
  @doc """
  Executes converging stream.

    iex> PrismaticCore.Behaviours.UniversalConvergence.converging_stream(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.converging_stream(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.converging_stream(arg_3, arg_3, arg_3)
    result
  """
  def converging_stream(module, observations, opts \\ []) do
    initial_state = module.init(opts)

    observations
    |> Stream.transform(initial_state, fn obs, state ->
      new_state = module.update(state, obs)

      if module.converged?(new_state) do
        {:halt, new_state}
      else
        {[obs], new_state}
      end
    end)
  end

  @doc """
  Create a multi-domain convergence monitor.

  Tracks convergence across multiple domains simultaneously.

  ## Parameters

  - `detectors` - Map of domain -> {module, opts}

  ## Returns

  Monitor state for use with `update_monitor/2` and `monitor_status/1`.
  """
  @spec create_monitor(%{domain() => {module(), opts()}}) :: map()
  @doc """
  Creates monitor given detectors.

    iex> PrismaticCore.Behaviours.UniversalConvergence.create_monitor(arg_1)
    {:ok, struct}

    iex> PrismaticCore.Behaviours.UniversalConvergence.create_monitor(arg_2)
    {:ok, struct}

    iex> PrismaticCore.Behaviours.UniversalConvergence.create_monitor(arg_3)
    {:ok, struct}
  """
  def create_monitor(detectors) do
    states =
      detectors
      |> Enum.map(fn {domain, {module, opts}} ->
        {domain, %{module: module, state: module.init(opts)}}
      end)
      |> Map.new()

    %{
      states: states,
      created_at: DateTime.utc_now(),
      update_count: 0
    }
  end

  @doc """
  Update a specific domain in the monitor.

  ## Parameters

  - `monitor` - Monitor state
  - `domain` - Domain to update
  - `observation` - New observation

  ## Returns

  Updated monitor state.
  """
  @spec update_monitor(map(), domain(), observation()) :: map()
  @doc """
  Updates monitor given monitor and given domain and given observation.

    iex> PrismaticCore.Behaviours.UniversalConvergence.update_monitor(arg_1, arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticCore.Behaviours.UniversalConvergence.update_monitor(arg_2, arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticCore.Behaviours.UniversalConvergence.update_monitor(arg_3, arg_3, arg_3)
    {:ok, updated}
  """
  def update_monitor(monitor, domain, observation) do
    case Map.get(monitor.states, domain) do
      nil ->
        monitor

      %{module: module, state: state} = entry ->
        new_state = module.update(state, observation)
        new_entry = %{entry | state: new_state}

        %{
          monitor
          | states: Map.put(monitor.states, domain, new_entry),
            update_count: monitor.update_count + 1
        }
    end
  end

  @doc """
  Get status of all domains in the monitor.

  ## Parameters

  - `monitor` - Monitor state

  ## Returns

  Map of domain -> convergence_result.
  """
  @spec monitor_status(map()) :: %{domain() => convergence_result()}
  @doc """
  Executes monitor status.

    iex> PrismaticCore.Behaviours.UniversalConvergence.monitor_status(arg_1)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.monitor_status(arg_2)
    result

    iex> PrismaticCore.Behaviours.UniversalConvergence.monitor_status(arg_3)
    result
  """
  def monitor_status(monitor) do
    monitor.states
    |> Enum.map(fn {domain, %{module: module, state: state}} ->
      {domain,
       %{
         converged: module.converged?(state),
         confidence: module.confidence(state),
         domain: domain,
         iterations: monitor.update_count,
         diagnostics:
           if function_exported?(module, :diagnostics, 1) do
             module.diagnostics(state)
           else
             %{}
           end
       }}
    end)
    |> Map.new()
  end
end
