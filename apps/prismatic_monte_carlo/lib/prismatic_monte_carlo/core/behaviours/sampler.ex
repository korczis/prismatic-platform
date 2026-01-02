defmodule PrismaticMonteCarlo.Core.Behaviours.Sampler do
  @moduledoc """
  Atomic sampler behaviour for Monte Carlo simulations.

  This behaviour defines the minimal contract for stateful sampling operations.
  It follows the single-responsibility principle: generate samples while
  maintaining state.

  ## Design Principles

  - **Atomic**: Each sample operation is independent and well-defined
  - **Stateful**: Samplers can maintain internal state (RNG, accumulated values)
  - **Composable**: Samplers can be chained and combined
  - **Pure Interface**: State changes are explicit through return values

  ## Use Cases

  1. **Random Number Generation**: Wrap RNG with state
  2. **Markov Chain Monte Carlo**: State = chain position
  3. **Sequential Monte Carlo**: State = particle population
  4. **Quasi-Monte Carlo**: State = sequence position
  5. **Stratified Sampling**: State = stratum index

  ## Callbacks

  - `init/1` - Initialize sampler state
  - `sample/1` - Generate one sample, returning new state
  - `sample_n/2` - Generate multiple samples (optional)
  - `reset/1` - Reset sampler to initial state (optional)

  ## Implementation Example

  ```elixir
  defmodule UniformSampler do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Sampler

    defstruct [:seed, :count]

    @impl true
    def init(opts) do
      seed = Keyword.get(opts, :seed, :os.timestamp() |> :erlang.phash2())
      %__MODULE__{seed: seed, count: 0}
    end

    @impl true
    def sample(%__MODULE__{seed: seed, count: count} = state) do
      # Use seed to generate value
      :rand.seed(:exsplus, {seed, seed + count, seed + count * 2})
      value = :rand.uniform()
      {value, %{state | count: count + 1}}
    end
  end
  ```

  ## MCMC Sampler Example

  ```elixir
  defmodule MetropolisHastingsSampler do
    @behaviour PrismaticMonteCarlo.Core.Behaviours.Sampler

    defstruct [:current, :log_target, :proposal_std, :accepted, :total]

    @impl true
    def init(opts) do
      %__MODULE__{
        current: Keyword.fetch!(opts, :initial),
        log_target: Keyword.fetch!(opts, :log_target),
        proposal_std: Keyword.get(opts, :proposal_std, 1.0),
        accepted: 0,
        total: 0
      }
    end

    @impl true
    def sample(%__MODULE__{} = state) do
      # Propose new state
      proposal = state.current + :rand.normal() * state.proposal_std

      # Compute acceptance ratio
      log_alpha = state.log_target.(proposal) - state.log_target.(state.current)

      # Accept/reject
      {new_current, accepted?} =
        if :math.log(:rand.uniform()) < log_alpha do
          {proposal, true}
        else
          {state.current, false}
        end

      new_state = %{state |
        current: new_current,
        accepted: state.accepted + if(accepted?, do: 1, else: 0),
        total: state.total + 1
      }

      {new_current, new_state}
    end
  end
  ```

  ## Composing Samplers

  ```elixir
  # Chain multiple samplers
  defmodule ChainedSampler do
    def sample_chain(samplers, states) do
      {values, new_states} =
        Enum.zip(samplers, states)
        |> Enum.map(fn {sampler, state} -> sampler.sample(state) end)
        |> Enum.unzip()

      {values, new_states}
    end
  end
  ```
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Sampler state (implementation-specific struct)"
  @type state :: any()

  @typedoc "Sampled value (typically a number, but can be any term)"
  @type value :: any()

  @typedoc "Initialization options"
  @type opts :: keyword()

  @typedoc "Sample result: value and new state"
  @type sample_result :: {value(), state()}

  @typedoc "Batch sample result: list of values and final state"
  @type batch_result :: {[value()], state()}

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Initialize the sampler state.

  Creates the initial state for the sampler from the given options.
  This is called once before sampling begins.

  ## Parameters

  - `opts` - Keyword list of initialization options

  ## Returns

  The initial sampler state.

  ## Common Options

  - `:seed` - Random seed for reproducibility
  - `:initial` - Initial value (for MCMC)
  - `:params` - Distribution/model parameters

  ## Example

      iex> state = MySampler.init(seed: 42, initial: 0.0)
      %MySampler{seed: 42, current: 0.0}
  """
  @callback init(opts()) :: state()

  @doc """
  Generate a single sample and return updated state.

  This is the core atomic sampling operation. It must:
  1. Generate a single sample value
  2. Update the internal state
  3. Return both as a tuple

  ## Parameters

  - `state` - Current sampler state

  ## Returns

  A tuple `{value, new_state}` where:
  - `value` is the sampled value
  - `new_state` is the updated sampler state

  ## Example

      iex> {value, new_state} = MySampler.sample(state)
      {0.5234, %MySampler{...}}

  ## Implementation Notes

  - Must be pure with respect to state (no hidden state mutations)
  - Should be efficient (called millions of times)
  - Can use `:rand` module for randomness
  """
  @callback sample(state()) :: sample_result()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Generate n samples and return final state.

  May be overridden for optimized batch generation.

  ## Parameters

  - `state` - Current sampler state
  - `n` - Number of samples to generate

  ## Returns

  A tuple `{values, final_state}` where:
  - `values` is a list of n sampled values
  - `final_state` is the state after all n samples

  ## Default Implementation

  Recursively calls `sample/1` n times.

  ## Example

      iex> {values, final_state} = MySampler.sample_n(state, 100)
      {[0.52, 0.78, ...], %MySampler{...}}
  """
  @callback sample_n(state(), n :: pos_integer()) :: batch_result()

  @doc """
  Reset the sampler to its initial state.

  Useful for restarting sampling without reinitializing.

  ## Parameters

  - `state` - Current sampler state

  ## Returns

  The reset state.

  ## Example

      iex> reset_state = MySampler.reset(state)
      %MySampler{count: 0, ...}
  """
  @callback reset(state()) :: state()

  @optional_callbacks [sample_n: 2, reset: 1]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides default implementations for:
  - `sample_n/2` - iterative calling of `sample/1`
  - `reset/1` - re-calls `init/1` with empty opts

  ## Example

      defmodule MySampler do
        use PrismaticMonteCarlo.Core.Behaviours.Sampler

        defstruct [:seed, :count]

        @impl true
        def init(opts) do
          %__MODULE__{
            seed: Keyword.get(opts, :seed, 42),
            count: 0
          }
        end

        @impl true
        def sample(%__MODULE__{} = state) do
          value = :rand.uniform()
          {value, %{state | count: state.count + 1}}
        end
      end
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.Sampler

      @doc """
      Generate n samples.
      Default implementation: iteratively calls `sample/1`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Sampler
      def sample_n(state, n) when is_integer(n) and n > 0 do
        PrismaticMonteCarlo.Core.Behaviours.Sampler.default_sample_n(__MODULE__, state, n)
      end

      @doc """
      Reset sampler state.
      Default implementation: re-initializes with empty opts
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Sampler
      def reset(_state), do: init([])

      defoverridable sample_n: 2, reset: 1
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Default implementation of `sample_n/2`.

  Iteratively calls the module's `sample/1` function n times.

  ## Parameters

  - `module` - The sampler module
  - `state` - Initial state
  - `n` - Number of samples

  ## Returns

  `{values, final_state}` tuple.
  """
  @spec default_sample_n(module(), state(), pos_integer()) :: batch_result()
  @doc """
  Executes default sample n.

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.default_sample_n(arg_1, %{}, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.default_sample_n(arg_2, %{}, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.default_sample_n(arg_3, %{}, arg_3)
    result
  """
  def default_sample_n(module, state, n) do
    {values_reversed, final_state} =
      Enum.reduce(1..n, {[], state}, fn _i, {acc, current_state} ->
        {value, new_state} = module.sample(current_state)
        {[value | acc], new_state}
      end)

    {Enum.reverse(values_reversed), final_state}
  end

  @doc """
  Create a stream from a sampler.

  Returns an infinite lazy stream of sampled values.

  ## Parameters

  - `module` - The sampler module
  - `initial_state` - Starting state

  ## Returns

  A `Stream` of sampled values.

  ## Example

      iex> stream = Sampler.to_stream(MySampler, initial_state)
      iex> Enum.take(stream, 10)
      [0.52, 0.78, ...]
  """
  @spec to_stream(module(), state()) :: Enumerable.t()
  def to_stream(module, initial_state) do
    Stream.unfold(initial_state, fn state ->
      {value, new_state} = module.sample(state)
      {value, new_state}
    end)
  end

  @doc """
  Create a stream that includes state information.

  Returns a stream of `{value, state}` tuples.

  ## Parameters

  - `module` - The sampler module
  - `initial_state` - Starting state

  ## Returns

  A `Stream` of `{value, state}` tuples.
  """
  @spec to_stream_with_state(module(), state()) :: Enumerable.t()
  @doc """
  Converts to stream with state given module and given initial state.

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.to_stream_with_state(arg_1, %{})
    converted_value

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.to_stream_with_state(arg_2, %{})
    converted_value

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.to_stream_with_state(arg_3, %{})
    converted_value
  """
  def to_stream_with_state(module, initial_state) do
    Stream.unfold(initial_state, fn state ->
      {value, new_state} = module.sample(state)
      {{value, new_state}, new_state}
    end)
  end

  @doc """
  Run a sampler for n iterations and collect statistics.

  ## Parameters

  - `module` - The sampler module
  - `initial_state` - Starting state
  - `n` - Number of samples
  - `opts` - Options (`:include_state` to include final state)

  ## Returns

  Map with `:samples`, `:count`, and optionally `:final_state`.
  """
  @spec run(module(), state(), pos_integer(), keyword()) :: map()
  @doc """
  Executes run.

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.run(arg_1, %{}, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.run(arg_2, %{}, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.run(arg_3, %{}, arg_3, arg_3)
    result
  """
  def run(module, initial_state, n, opts \\ []) do
    {samples, final_state} = module.sample_n(initial_state, n)

    result = %{
      samples: samples,
      count: n
    }

    if Keyword.get(opts, :include_state, false) do
      Map.put(result, :final_state, final_state)
    else
      result
    end
  end

  @doc """
  Compose two samplers sequentially.

  Creates a new sampler that runs both samplers and combines their outputs.

  ## Parameters

  - `sampler1` - First sampler module
  - `sampler2` - Second sampler module
  - `combiner` - Function to combine values `(val1, val2) -> combined_val`

  ## Returns

  A function that can be used as a composite sampler.
  """
  @spec compose(module(), module(), (any(), any() -> any())) ::
          (any() -> {any(), any()})
  def compose(sampler1, sampler2, combiner) do
    fn {state1, state2} ->
      {val1, new_state1} = sampler1.sample(state1)
      {val2, new_state2} = sampler2.sample(state2)
      {combiner.(val1, val2), {new_state1, new_state2}}
    end
  end

  @doc """
  Create a transformed sampler that applies a function to each sample.

  ## Parameters

  - `module` - The sampler module
  - `transform_fn` - Function to transform values

  ## Returns

  A sampling function that applies the transform.
  """
  @spec transform(module(), (any() -> any())) :: (state() -> sample_result())
  @doc """
  Executes transform.

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.transform(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.transform(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Sampler.transform(arg_3, arg_3)
    result
  """
  def transform(module, transform_fn) do
    fn state ->
      {value, new_state} = module.sample(state)
      {transform_fn.(value), new_state}
    end
  end
end
