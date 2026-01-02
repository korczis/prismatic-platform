defmodule PrismaticMonteCarlo.Core.Behaviours.Simulator do
  @moduledoc """
  Behaviour for Monte Carlo simulation engines.

  This behaviour defines a contract for simulation implementations,
  supporting both simple Monte Carlo and more complex sequential simulations
  like Markov chains or time-series models.

  ## Design Principles

  - **Separation of Concerns**: Model logic separate from execution strategy
  - **Stateful Iterations**: Support for dependent sequential samples
  - **Configurable**: Rich options for controlling simulation behavior
  - **Observable**: Hooks for monitoring progress and intermediate results

  ## Callbacks

  - `simulate/2` - Run complete simulation
  - `step/2` - Single iteration step
  - `init_state/1` - Initialize simulation state
  - `validate_params/1` - Validate simulation parameters
  - `summarize/1` - Summarize raw results

  ## Simulation Types

  1. **Simple Monte Carlo**: Independent iterations
  2. **Markov Chain**: State depends on previous state
  3. **Time Series**: Sequential temporal simulation
  4. **Path Simulation**: Stochastic process paths
  5. **Particle Filters**: Sequential Monte Carlo

  ## Implementation Example (Simple Monte Carlo)

  ```elixir
  defmodule PortfolioSimulator do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Simulator

    @impl true
    def validate_params(params) do
      with :ok <- validate_positive(params[:initial_value], :initial_value),
           :ok <- validate_positive(params[:volatility], :volatility),
           :ok <- validate_number(params[:drift], :drift) do
        :ok
      end
    end

    @impl true
    def init_state(params) do
      %{
        params: params,
        iteration: 0,
        results: []
      }
    end

    @impl true
    def step(iteration, state) do
      params = state.params

      # Geometric Brownian Motion step
      dt = 1.0 / 252  # Daily
      drift = params.drift * dt
      vol = params.volatility * :math.sqrt(dt)
      random_shock = :rand.normal() * vol

      return = drift + random_shock
      final_value = params.initial_value * :math.exp(return * 252)

      {final_value, %{state | iteration: iteration}}
    end

    @impl true
    def simulate(params, opts) do
      iterations = Keyword.get(opts, :iterations, 10_000)

      case validate_params(params) do
        :ok ->
          state = init_state(params)

          results =
            for i <- 1..iterations do
              {value, _state} = step(i, state)
              value
            end

          {:ok, summarize(results)}

        {:error, _} = error ->
          error
      end
    end

    @impl true
    def summarize(results) do
      sorted = Enum.sort(results)
      n = length(results)

      %{
        results: results,
        count: n,
        mean: Enum.sum(results) / n,
        std_dev: std_dev(results),
        percentile_5: Enum.at(sorted, trunc(n * 0.05)),
        percentile_95: Enum.at(sorted, trunc(n * 0.95)),
        min: Enum.min(results),
        max: Enum.max(results)
      }
    end
  end
  ```

  ## Sequential Simulation Example (Markov Chain)

  ```elixir
  defmodule MarkovChainSimulator do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Simulator

    defstruct [:transition_matrix, :states, :current_state, :history]

    @impl true
    def init_state(params) do
      %__MODULE__{
        transition_matrix: params.transition_matrix,
        states: params.states,
        current_state: params.initial_state,
        history: [params.initial_state]
      }
    end

    @impl true
    def step(_iteration, %__MODULE__{} = state) do
      current_idx = Enum.find_index(state.states, &(&1 == state.current_state))
      probs = Enum.at(state.transition_matrix, current_idx)

      # Sample next state
      next_state = sample_categorical(state.states, probs)

      new_state = %{state |
        current_state: next_state,
        history: [next_state | state.history]
      }

      {next_state, new_state}
    end

    # ... rest of implementation
  end
  ```

  ## Integration with Flow/GenStage

  Simulators can be used with parallel processing:

  ```elixir
  # Parallel simulation with Flow
  results =
    1..iterations
    |> Flow.from_enumerable(stages: System.schedulers_online())
    |> Flow.map(fn i -> MySimulator.step(i, state) end)
    |> Flow.map(fn {value, _} -> value end)
    |> Enum.to_list()
  ```
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Simulation parameters"
  @type params :: map()

  @typedoc "Simulation options"
  @type opts :: keyword()

  @typedoc "Simulation state (internal)"
  @type state :: any()

  @typedoc "Single iteration result value"
  @type iteration_value :: any()

  @typedoc "Iteration number (1-indexed)"
  @type iteration :: pos_integer()

  @typedoc "Simulation result"
  @type result :: map()

  @typedoc "Step result: value and new state"
  @type step_result :: {iteration_value(), state()}

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, term()}

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Run a complete Monte Carlo simulation.

  This is the main entry point for simulations. It should:
  1. Validate parameters
  2. Initialize state
  3. Run iterations
  4. Summarize results

  ## Parameters

  - `params` - Simulation parameters (model-specific)
  - `opts` - Simulation options

  ## Common Options

  - `:iterations` - Number of iterations (default: 10_000)
  - `:parallel` - Enable parallel execution (default: false)
  - `:seed` - Random seed for reproducibility
  - `:progress_callback` - Function called with progress updates
  - `:convergence_threshold` - Stop early if converged

  ## Returns

  - `{:ok, result}` - Successful simulation with result map
  - `{:error, reason}` - Validation or execution error

  ## Result Map

  Should include at minimum:
  - `:results` - Raw iteration results
  - `:count` - Number of iterations
  - `:mean` - Mean of results
  - `:std_dev` - Standard deviation

  ## Example

      iex> params = %{initial: 1000, drift: 0.05, vol: 0.2}
      iex> {:ok, result} = PortfolioSimulator.simulate(params, iterations: 50_000)
      iex> result.mean
      1051.27
  """
  @callback simulate(params(), opts()) :: {:ok, result()} | {:error, term()}

  @doc """
  Execute a single simulation iteration.

  Generates one sample/outcome from the simulation model.
  For sequential simulations, updates the state.

  ## Parameters

  - `iteration` - Current iteration number (1-indexed)
  - `state` - Current simulation state

  ## Returns

  A tuple `{value, new_state}` where:
  - `value` is the outcome of this iteration
  - `new_state` is the (possibly updated) simulation state

  ## Example

      iex> state = MySimulator.init_state(params)
      iex> {value, state2} = MySimulator.step(1, state)
      iex> {value2, state3} = MySimulator.step(2, state2)

  ## Implementation Notes

  - For simple MC, state may be unchanged
  - For MCMC/sequential, state contains chain position
  - Should be efficient (called many times)
  """
  @callback step(iteration(), state()) :: step_result()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Initialize simulation state from parameters.

  Creates the initial state for the simulation.

  ## Parameters

  - `params` - Simulation parameters

  ## Returns

  Initial simulation state.

  ## Example

      iex> state = MySimulator.init_state(%{initial: 1000})
      %SimState{value: 1000, iteration: 0}
  """
  @callback init_state(params()) :: state()

  @doc """
  Validate simulation parameters.

  Checks that all required parameters are present and valid.

  ## Parameters

  - `params` - Parameters to validate

  ## Returns

  - `:ok` if valid
  - `{:error, reason}` if invalid

  ## Example

      iex> MySimulator.validate_params(%{initial: -100})
      {:error, {:invalid_param, :initial, "must be positive"}}
  """
  @callback validate_params(params()) :: validation_result()

  @doc """
  Summarize raw simulation results.

  Computes statistics from the raw iteration results.

  ## Parameters

  - `results` - List of iteration results

  ## Returns

  Summary map with statistics.

  ## Example

      iex> MySimulator.summarize([1, 2, 3, 4, 5])
      %{mean: 3.0, std_dev: 1.58, min: 1, max: 5}
  """
  @callback summarize([iteration_value()]) :: result()

  @doc """
  Check for convergence.

  Determines if the simulation has converged and can stop early.

  ## Parameters

  - `results` - Results so far
  - `threshold` - Convergence threshold

  ## Returns

  `true` if converged, `false` otherwise.
  """
  @callback converged?([iteration_value()], threshold :: float()) :: boolean()

  @optional_callbacks [init_state: 1, validate_params: 1, summarize: 1, converged?: 2]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides defaults for:
  - `init_state/1` - returns params as state
  - `validate_params/1` - always returns :ok
  - `summarize/1` - basic statistics
  - `converged?/2` - standard error check
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.Simulator

      @doc """
      Initialize state.
      Default: wraps params in a map
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Simulator
      def init_state(params), do: %{params: params, iteration: 0}

      @doc """
      Validate parameters.
      Default: always valid
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Simulator
      def validate_params(_params), do: :ok

      @doc """
      Summarize results.
      Default: basic statistics
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Simulator
      def summarize(results) do
        PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(results)
      end

      @doc """
      Check convergence.
      Default: relative standard error check
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Simulator
      def converged?(results, threshold) do
        PrismaticMonteCarlo.Core.Behaviours.Simulator.default_converged?(results, threshold)
      end

      defoverridable init_state: 1, validate_params: 1, summarize: 1, converged?: 2
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Default summarize implementation.

  Computes common statistics from results.

  ## Parameters

  - `results` - List of numeric results

  ## Returns

  Map with statistics.
  """
  @spec default_summarize([number()]) :: map()
  @doc """
  Executes default summarize.

    iex> PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(arg_3)
    result
  """
  def default_summarize([]), do: %{count: 0, mean: nil, std_dev: nil}

  def default_summarize(results) do
    n = length(results)
    mean = Enum.sum(results) / n

    variance =
      Enum.reduce(results, 0.0, fn x, acc ->
        diff = x - mean
        acc + diff * diff
      end) / max(n - 1, 1)

    std_dev = :math.sqrt(variance)

    sorted = Enum.sort(results)

    %{
      count: n,
      mean: mean,
      std_dev: std_dev,
      variance: variance,
      std_error: std_dev / :math.sqrt(n),
      min: hd(sorted),
      max: List.last(sorted),
      median: percentile(sorted, 0.5),
      percentile_5: percentile(sorted, 0.05),
      percentile_25: percentile(sorted, 0.25),
      percentile_75: percentile(sorted, 0.75),
      percentile_95: percentile(sorted, 0.95),
      percentile_99: percentile(sorted, 0.99)
    }
  end

  @doc """
  Default convergence check.

  Uses relative standard error.
  """
  @spec default_converged?([number()], float()) :: boolean()
  def default_converged?(results, _threshold) when length(results) < 100, do: false

  def default_converged?(results, threshold) do
    n = length(results)
    mean = Enum.sum(results) / n

    if abs(mean) < 1.0e-10 do
      false
    else
      variance =
        Enum.reduce(results, 0.0, fn x, acc ->
          diff = x - mean
          acc + diff * diff
        end) / (n - 1)

      std_error = :math.sqrt(variance / n)
      relative_error = abs(std_error / mean)

      relative_error < threshold
    end
  end

  # Calculate percentile from sorted list
  defp percentile(sorted, p) do
    n = length(sorted)
    k = (n - 1) * p
    f = floor(k)
    c = ceil(k)

    if f == c do
      Enum.at(sorted, trunc(f))
    else
      d0 = Enum.at(sorted, trunc(f))
      d1 = Enum.at(sorted, trunc(c))
      d0 + (d1 - d0) * (k - f)
    end
  end

  @doc """
  Run simulation with progress tracking.

  Executes simulation with periodic progress callbacks.

  ## Parameters

  - `module` - Simulator module
  - `params` - Simulation parameters
  - `opts` - Options including `:progress_callback`

  ## Returns

  Same as `simulate/2`.
  """
  @spec simulate_with_progress(module(), params(), opts()) ::
          {:ok, result()} | {:error, term()}
  def simulate_with_progress(module, params, opts) do
    callback = Keyword.get(opts, :progress_callback, fn _ -> :ok end)
    iterations = Keyword.get(opts, :iterations, 10_000)
    report_interval = Keyword.get(opts, :report_interval, iterations / 10)

    # Validate first
    validation =
      if function_exported?(module, :validate_params, 1) do
        module.validate_params(params)
      else
        :ok
      end

    case validation do
      :ok ->
        state =
          if function_exported?(module, :init_state, 1) do
            module.init_state(params)
          else
            %{params: params}
          end

        {results, _final_state} =
          Enum.reduce(1..iterations, {[], state}, fn i, {acc, current_state} ->
            {value, new_state} = module.step(i, current_state)

            # Progress callback
            if rem(i, trunc(report_interval)) == 0 do
              callback.(%{
                iteration: i,
                total: iterations,
                percentage: i / iterations * 100,
                latest_value: value
              })
            end

            {[value | acc], new_state}
          end)

        summary =
          if function_exported?(module, :summarize, 1) do
            module.summarize(Enum.reverse(results))
          else
            default_summarize(Enum.reverse(results))
          end

        {:ok, summary}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Run simulation until convergence.

  Stops early if convergence threshold is reached.

  ## Parameters

  - `module` - Simulator module
  - `params` - Simulation parameters
  - `opts` - Options including `:convergence_threshold`, `:min_iterations`, `:max_iterations`

  ## Returns

  Result map with additional `:converged` and `:iterations_to_converge` fields.
  """
  @spec simulate_until_converged(module(), params(), opts()) ::
          {:ok, result()} | {:error, term()}
  def simulate_until_converged(module, params, opts) do
    threshold = Keyword.get(opts, :convergence_threshold, 0.01)
    min_iter = Keyword.get(opts, :min_iterations, 1000)
    max_iter = Keyword.get(opts, :max_iterations, 1_000_000)
    check_interval = Keyword.get(opts, :check_interval, 1000)

    validation =
      if function_exported?(module, :validate_params, 1) do
        module.validate_params(params)
      else
        :ok
      end

    case validation do
      :ok ->
        state =
          if function_exported?(module, :init_state, 1) do
            module.init_state(params)
          else
            %{params: params}
          end

        {results, _final_state, converged_at} =
          Enum.reduce_while(1..max_iter, {[], state, nil}, fn i, {acc, current_state, _} ->
            {value, new_state} = module.step(i, current_state)
            new_results = [value | acc]

            # Check convergence periodically
            should_check = i >= min_iter and rem(i, check_interval) == 0

            converged =
              if should_check do
                if function_exported?(module, :converged?, 2) do
                  module.converged?(Enum.reverse(new_results), threshold)
                else
                  default_converged?(Enum.reverse(new_results), threshold)
                end
              else
                false
              end

            if converged do
              {:halt, {new_results, new_state, i}}
            else
              {:cont, {new_results, new_state, nil}}
            end
          end)

        summary =
          if function_exported?(module, :summarize, 1) do
            module.summarize(Enum.reverse(results))
          else
            default_summarize(Enum.reverse(results))
          end

        enhanced_summary =
          Map.merge(summary, %{
            converged: converged_at != nil,
            iterations_to_converge: converged_at || length(results)
          })

        {:ok, enhanced_summary}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Run parallel simulation using multiple processes.

  Splits iterations across processes and merges results.

  ## Parameters

  - `module` - Simulator module
  - `params` - Simulation parameters
  - `opts` - Options including `:workers`

  ## Returns

  Same as `simulate/2`.
  """
  @spec parallel_simulate(module(), params(), opts()) ::
          {:ok, result()} | {:error, term()}
  def parallel_simulate(module, params, opts) do
    iterations = Keyword.get(opts, :iterations, 10_000)
    workers = Keyword.get(opts, :workers, System.schedulers_online())
    per_worker = div(iterations, workers)

    validation =
      if function_exported?(module, :validate_params, 1) do
        module.validate_params(params)
      else
        :ok
      end

    case validation do
      :ok ->
        tasks =
          for worker_id <- 1..workers do
            Task.async(fn ->
              state =
                if function_exported?(module, :init_state, 1) do
                  module.init_state(params)
                else
                  %{params: params}
                end

              start_iter = (worker_id - 1) * per_worker + 1
              end_iter = worker_id * per_worker

              Enum.reduce(start_iter..end_iter, {[], state}, fn i, {acc, current_state} ->
                {value, new_state} = module.step(i, current_state)
                {[value | acc], new_state}
              end)
              |> elem(0)
              |> Enum.reverse()
            end)
          end

        results =
          tasks
          |> Task.await_many(:infinity)
          |> List.flatten()

        summary =
          if function_exported?(module, :summarize, 1) do
            module.summarize(results)
          else
            default_summarize(results)
          end

        {:ok, Map.put(summary, :workers_used, workers)}

      {:error, _} = error ->
        error
    end
  end
end
