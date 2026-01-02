defmodule PrismaticMonteCarlo.Core.Behaviours.Distribution do
  @moduledoc """
  Behaviour for probability distributions in Monte Carlo simulations.

  This behaviour defines a comprehensive contract for probability distributions,
  enabling atomic, composable, and testable distribution implementations.
  All 25+ distributions in the platform implement this behaviour.

  ## Design Principles

  - **Atomic Operations**: Each callback performs a single, well-defined operation
  - **Composability**: Distributions can be combined and transformed
  - **Testability**: Clear contracts enable comprehensive property-based testing
  - **Performance**: Optional callbacks allow optimized implementations

  ## Callbacks Overview

  ### Construction (2 callbacks)
  - `new/1` - Create distribution from parameters
  - `validate/1` - Validate distribution parameters

  ### Sampling (4 callbacks)
  - `sample/1` - Generate single random sample
  - `sample_n/2` - Generate n samples (batch)
  - `sample_with_seed/2` - Reproducible sampling
  - `sample_stream/1` - Lazy infinite stream

  ### Probability Functions (4 callbacks)
  - `pdf/2` - Probability density/mass function
  - `log_pdf/2` - Log probability (numerical stability)
  - `cdf/2` - Cumulative distribution function
  - `quantile/2` - Inverse CDF (percent point function)

  ### Statistics (4 callbacks)
  - `mean/1` - Expected value
  - `variance/1` - Variance (second central moment)
  - `mode/1` - Most likely value
  - `entropy/1` - Shannon entropy

  ### Support (1 callback)
  - `support/1` - Distribution support interval

  ## Implementation Example

  ```elixir
  defmodule PrismaticMonteCarlo.Distributions.Exponential do
    use PrismaticMonteCarlo.Core.Behaviours.Distribution

    defstruct [:lambda]

    @impl true
    def new(params) do
      %__MODULE__{lambda: Keyword.fetch!(params, :lambda)}
    end

    @impl true
    def validate(%__MODULE__{lambda: lambda}) when lambda > 0, do: :ok
    def validate(_), do: {:error, :lambda_must_be_positive}

    @impl true
    def sample(%__MODULE__{lambda: lambda}) do
      -:math.log(:rand.uniform()) / lambda
    end

    @impl true
    def pdf(%__MODULE__{lambda: lambda}, x) when x >= 0 do
      lambda * :math.exp(-lambda * x)
    end
    def pdf(_, _), do: 0.0

    @impl true
    def cdf(%__MODULE__{lambda: lambda}, x) when x >= 0 do
      1.0 - :math.exp(-lambda * x)
    end
    def cdf(_, _), do: 0.0

    @impl true
    def quantile(%__MODULE__{lambda: lambda}, p) when p >= 0 and p < 1 do
      -:math.log(1.0 - p) / lambda
    end

    @impl true
    def mean(%__MODULE__{lambda: lambda}), do: 1.0 / lambda

    @impl true
    def variance(%__MODULE__{lambda: lambda}), do: 1.0 / (lambda * lambda)

    @impl true
    def support(_), do: {0, :infinity}
  end
  ```

  ## Property Testing

  Distributions implementing this behaviour should satisfy:

  1. **PDF Integration**: CDF(x) = integral of PDF from -inf to x
  2. **Quantile Inverse**: quantile(cdf(x)) ~= x for valid x
  3. **Mean Consistency**: sample mean converges to theoretical mean
  4. **Variance Consistency**: sample variance converges to theoretical variance
  5. **Support Validity**: PDF is zero outside support

  ## Performance Considerations

  - Override `sample_n/2` for vectorized implementations
  - Override `log_pdf/2` for distributions prone to underflow
  - Use `sample_stream/1` for memory-efficient large sample generation
  - Consider caching distribution parameters in struct
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Distribution struct implementing this behaviour"
  @type t :: struct()

  @typedoc "Distribution parameters as keyword list"
  @type params :: keyword()

  @typedoc "Sampled value from the distribution"
  @type sample_value :: number()

  @typedoc "Point in the distribution's domain"
  @type point :: number()

  @typedoc "Probability value in [0, 1]"
  @type probability :: float()

  @typedoc "Random seed for reproducibility"
  @type seed :: integer() | {integer(), integer(), integer()}

  @typedoc "Support boundary (finite or infinite)"
  @type support_bound :: number() | :neg_infinity | :infinity

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, term()}

  # ===========================================================================
  # Construction Callbacks
  # ===========================================================================

  @doc """
  Create a new distribution instance from parameters.

  ## Parameters

  - `params` - Keyword list of distribution parameters

  ## Returns

  A new distribution struct.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      %Normal{mean: 0.0, std: 1.0}

  ## Implementation Notes

  - Should NOT validate parameters (use `validate/1` separately)
  - Should use `Keyword.fetch!/2` for required params
  - Should use `Keyword.get/3` for optional params with defaults
  """
  @callback new(params()) :: t()

  @doc """
  Validate distribution parameters.

  Checks that all parameters are within valid ranges and internally consistent.

  ## Parameters

  - `distribution` - The distribution struct to validate

  ## Returns

  - `:ok` if valid
  - `{:error, reason}` if invalid

  ## Example

      iex> Normal.validate(%Normal{mean: 0.0, std: 1.0})
      :ok

      iex> Normal.validate(%Normal{mean: 0.0, std: -1.0})
      {:error, :std_must_be_positive}

  ## Implementation Notes

  - Check all parameters have valid types
  - Check numeric constraints (e.g., std > 0)
  - Check inter-parameter constraints (e.g., min < max)
  """
  @callback validate(t()) :: validation_result()

  # ===========================================================================
  # Sampling Callbacks
  # ===========================================================================

  @doc """
  Generate a single random sample from the distribution.

  This is the core atomic sampling operation. All other sampling methods
  may be built on top of this.

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  A single randomly sampled value.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> sample = Normal.sample(dist)
      iex> is_float(sample)
      true

  ## Implementation Notes

  - Should use `:rand.uniform/0` or similar for randomness
  - Should be efficient (called millions of times)
  - Should respect distribution support
  """
  @callback sample(t()) :: sample_value()

  @doc """
  Generate n random samples from the distribution.

  May be overridden for vectorized implementations.

  ## Parameters

  - `distribution` - The distribution struct
  - `n` - Number of samples to generate (must be positive)

  ## Returns

  A list of n randomly sampled values.

  ## Example

      iex> dist = Uniform.new(min: 0.0, max: 1.0)
      iex> samples = Uniform.sample_n(dist, 100)
      iex> length(samples)
      100

  ## Default Implementation

  Calls `sample/1` n times using list comprehension.

  ## Performance Notes

  Override for distributions where batch generation is more efficient
  (e.g., using Ziggurat algorithm for normals).
  """
  @callback sample_n(t(), n :: pos_integer()) :: [sample_value()]

  @doc """
  Generate a sample with a specific random seed for reproducibility.

  Enables deterministic testing and reproducible simulations.

  ## Parameters

  - `distribution` - The distribution struct
  - `seed` - Random seed (integer or tuple)

  ## Returns

  A single randomly sampled value (deterministic given the seed).

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> s1 = Normal.sample_with_seed(dist, 42)
      iex> s2 = Normal.sample_with_seed(dist, 42)
      iex> s1 == s2
      true
  """
  @callback sample_with_seed(t(), seed()) :: sample_value()

  @doc """
  Create an infinite lazy stream of samples.

  Useful for memory-efficient sampling when the total count
  is unknown or very large.

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  A `Stream` that generates samples lazily.

  ## Example

      iex> dist = Exponential.new(lambda: 1.0)
      iex> stream = Exponential.sample_stream(dist)
      iex> samples = Enum.take(stream, 10)
      iex> length(samples)
      10
  """
  @callback sample_stream(t()) :: Enumerable.t()

  # ===========================================================================
  # Probability Function Callbacks
  # ===========================================================================

  @doc """
  Probability density function (continuous) or probability mass function (discrete).

  For continuous distributions: f(x) such that P(a < X < b) = integral of f from a to b.
  For discrete distributions: P(X = x).

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - Point at which to evaluate

  ## Returns

  The probability density/mass at x (non-negative).

  ## Mathematical Definition

  - Continuous: f(x) where F(x) = integral from -inf to x of f(t) dt
  - Discrete: P(X = x)

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> pdf = Normal.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.3989
  """
  @callback pdf(t(), point()) :: float()

  @doc """
  Log probability density function.

  Returns log(pdf(x)), useful for numerical stability when dealing with
  very small probabilities or when multiplying many probabilities.

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - Point at which to evaluate

  ## Returns

  The log probability density at x. Returns `:neg_infinity` for zero density.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> log_pdf = Normal.log_pdf(dist, 0.0)
      iex> Float.round(log_pdf, 4)
      -0.9189

  ## Default Implementation

  Returns `:math.log(pdf(dist, x))`.

  ## When to Override

  - When pdf(x) can underflow to 0.0
  - When closed-form log_pdf is available and more stable
  """
  @callback log_pdf(t(), point()) :: float() | :neg_infinity

  @doc """
  Cumulative distribution function.

  F(x) = P(X <= x)

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - Point at which to evaluate

  ## Returns

  The cumulative probability at x, a value in [0, 1].

  ## Properties

  - F(-inf) = 0
  - F(+inf) = 1
  - F is monotonically non-decreasing
  - F is right-continuous

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> cdf = Normal.cdf(dist, 0.0)
      0.5
  """
  @callback cdf(t(), point()) :: probability()

  @doc """
  Quantile function (inverse CDF / percent point function).

  Q(p) = inf{x : F(x) >= p}

  ## Parameters

  - `distribution` - The distribution struct
  - `p` - Probability in [0, 1]

  ## Returns

  The quantile value x such that P(X <= x) = p.

  ## Properties

  - quantile(cdf(x)) ~= x for x in support
  - cdf(quantile(p)) = p for p in (0, 1)

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> q = Normal.quantile(dist, 0.5)
      0.0

      iex> q975 = Normal.quantile(dist, 0.975)
      iex> Float.round(q975, 2)
      1.96
  """
  @callback quantile(t(), probability()) :: point()

  # ===========================================================================
  # Statistics Callbacks
  # ===========================================================================

  @doc """
  Expected value (first moment about origin).

  E[X] = integral of x * f(x) dx (continuous)
       = sum of x * P(X = x) (discrete)

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The mean value, or `:undefined` if the mean does not exist
  (e.g., Cauchy distribution).

  ## Example

      iex> dist = Normal.new(mean: 5.0, std: 2.0)
      iex> Normal.mean(dist)
      5.0
  """
  @callback mean(t()) :: float() | :undefined

  @doc """
  Variance (second central moment).

  Var(X) = E[(X - mu)^2] = E[X^2] - (E[X])^2

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The variance (non-negative), or `:undefined` if variance does not exist.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 2.0)
      iex> Normal.variance(dist)
      4.0
  """
  @callback variance(t()) :: float() | :undefined

  @doc """
  Mode (most likely value).

  argmax f(x) for continuous distributions
  argmax P(X = x) for discrete distributions

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The mode value, or `:undefined` if no unique mode exists.

  ## Example

      iex> dist = Normal.new(mean: 5.0, std: 1.0)
      iex> Normal.mode(dist)
      5.0

  ## Notes

  - Some distributions are multimodal (return primary mode)
  - Uniform has no unique mode (any point in support)
  """
  @callback mode(t()) :: point() | :undefined

  @doc """
  Shannon entropy.

  H(X) = -integral of f(x) * log(f(x)) dx (continuous)
       = -sum of p(x) * log(p(x)) (discrete)

  Measures the uncertainty or "information content" of the distribution.

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The entropy in nats (natural log base), or `:undefined` if not applicable.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> entropy = Normal.entropy(dist)
      iex> Float.round(entropy, 4)
      1.4189

  ## Notes

  Higher entropy = more uncertainty/spread.
  Maximum entropy for bounded support is uniform distribution.
  """
  @callback entropy(t()) :: float() | :undefined

  # ===========================================================================
  # Support Callback
  # ===========================================================================

  @doc """
  Support of the distribution.

  The interval [a, b] where f(x) > 0 (or P(X = x) > 0 for discrete).

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  A tuple {lower_bound, upper_bound} where bounds can be:
  - Finite numbers
  - `:neg_infinity` for unbounded below
  - `:infinity` for unbounded above

  ## Examples

      iex> Uniform.support(%Uniform{min: 0, max: 1})
      {0, 1}

      iex> Normal.support(%Normal{mean: 0, std: 1})
      {:neg_infinity, :infinity}

      iex> Exponential.support(%Exponential{lambda: 1})
      {0, :infinity}
  """
  @callback support(t()) :: {support_bound(), support_bound()}

  # ===========================================================================
  # Optional Callbacks Declaration
  # ===========================================================================

  @optional_callbacks [
    log_pdf: 2,
    mode: 1,
    entropy: 1,
    sample_with_seed: 2,
    sample_stream: 1
  ]

  # ===========================================================================
  # Using Macro with Default Implementations
  # ===========================================================================

  @doc """
  Use this module to get default implementations.

  Provides default implementations for:
  - `log_pdf/2` - via `:math.log(pdf(...))`
  - `sample_n/2` - via list comprehension
  - `sample_with_seed/2` - via `:rand.seed/2`
  - `sample_stream/1` - via `Stream.repeatedly/1`

  ## Example

      defmodule MyDistribution do
        use PrismaticMonteCarlo.Core.Behaviours.Distribution

        defstruct [:param]

        @impl true
        def new(params), do: %__MODULE__{param: params[:param]}

        # ... implement required callbacks
      end
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMonteCarlo.Core.Behaviours.Distribution

      @doc """
      Log probability density function.
      Default implementation: `:math.log(pdf(dist, x))`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Distribution
      def log_pdf(dist, x) do
        pdf_val = pdf(dist, x)

        if pdf_val > 0 do
          :math.log(pdf_val)
        else
          :neg_infinity
        end
      end

      @doc """
      Generate n samples.
      Default implementation: list comprehension over `sample/1`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Distribution
      def sample_n(dist, n) when is_integer(n) and n > 0 do
        for _ <- 1..n, do: sample(dist)
      end

      @doc """
      Sample with reproducible seed.
      Default implementation: seeds `:rand` then calls `sample/1`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Distribution
      def sample_with_seed(dist, seed) do
        seed_tuple = PrismaticMonteCarlo.Core.Behaviours.Distribution.normalize_seed(seed)
        :rand.seed(:exsplus, seed_tuple)
        sample(dist)
      end

      @doc """
      Create infinite sample stream.
      Default implementation: `Stream.repeatedly/1` over `sample/1`
      """
      @impl PrismaticMonteCarlo.Core.Behaviours.Distribution
      def sample_stream(dist) do
        Stream.repeatedly(fn -> sample(dist) end)
      end

      defoverridable log_pdf: 2,
                     sample_n: 2,
                     sample_with_seed: 2,
                     sample_stream: 1
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Normalize a seed to tuple format for `:rand.seed/2`.

  ## Examples

      iex> Distribution.normalize_seed(42)
      {42, 42, 42}

      iex> Distribution.normalize_seed({1, 2, 3})
      {1, 2, 3}
  """
  @spec normalize_seed(seed()) :: {integer(), integer(), integer()}
  def normalize_seed(seed) when is_integer(seed), do: {seed, seed, seed}

  def normalize_seed({a, b, c} = seed) when is_integer(a) and is_integer(b) and is_integer(c) do
    seed
  end

  @doc """
  Create a validated distribution.

  Combines `new/1` and `validate/1` into a single operation.

  ## Parameters

  - `module` - The distribution module
  - `params` - Distribution parameters

  ## Returns

  - `{:ok, distribution}` if valid
  - `{:error, reason}` if invalid
  """
  @spec create(module(), params()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes create.

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.create(arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.create(arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.create(arg_3, %{})
    result
  """
  def create(module, params) do
    dist = module.new(params)

    case module.validate(dist) do
      :ok -> {:ok, dist}
      {:error, _} = error -> error
    end
  end

  @doc """
  Create a validated distribution, raising on error.

  ## Parameters

  - `module` - The distribution module
  - `params` - Distribution parameters

  ## Returns

  The distribution struct.

  ## Raises

  `ArgumentError` if validation fails.
  """
  @spec create!(module(), params()) :: t()
  def create!(module, params) do
    case create(module, params) do
      {:ok, dist} ->
        dist

      {:error, reason} ->
        raise ArgumentError, "Invalid distribution parameters: #{inspect(reason)}"
    end
  end

  @doc """
  Compute standard deviation from distribution.

  A convenience function that computes sqrt(variance).

  ## Parameters

  - `module` - The distribution module
  - `distribution` - The distribution struct

  ## Returns

  The standard deviation, or `:undefined` if variance is undefined.
  """
  @spec std_dev(module(), t()) :: float() | :undefined
  @doc """
  Executes std dev.

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.std_dev(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.std_dev(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Behaviours.Distribution.std_dev(arg_3, arg_3)
    result
  """
  def std_dev(module, distribution) do
    case module.variance(distribution) do
      :undefined -> :undefined
      var -> :math.sqrt(var)
    end
  end

  @doc """
  Check if a point is within the distribution's support.

  ## Parameters

  - `module` - The distribution module
  - `distribution` - The distribution struct
  - `x` - Point to check

  ## Returns

  `true` if x is in the support, `false` otherwise.
  """
  @spec in_support?(module(), t(), point()) :: boolean()
  def in_support?(module, distribution, x) do
    {lower, upper} = module.support(distribution)

    lower_ok =
      case lower do
        :neg_infinity -> true
        bound -> x >= bound
      end

    upper_ok =
      case upper do
        :infinity -> true
        bound -> x <= bound
      end

    lower_ok and upper_ok
  end
end
