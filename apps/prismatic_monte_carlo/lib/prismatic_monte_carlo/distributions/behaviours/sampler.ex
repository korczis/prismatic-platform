defmodule PrismaticMonteCarlo.Distributions.Behaviours.Sampler do
  @moduledoc """
  Behavior defining sampling capabilities for statistical distributions.

  This behavior ensures consistent implementation of random sampling methods
  across all distribution types. It provides hooks for both single and batch
  sampling, as well as reproducible sampling with seeds.

  ## Callbacks

  Required:
  - `sample/1` - Generate a single sample from the distribution
  - `sample_n/2` - Generate multiple samples

  Optional (with defaults):
  - `sample_with_seed/2` - Reproducible sampling with seed
  - `sample_stream/1` - Lazy infinite stream of samples

  ## Implementation Example

  ```elixir
  defmodule MyDistribution do
    @behaviour PrismaticMonteCarlo.Distributions.Behaviours.Sampler

    defstruct [:param1, :param2]

    @impl true
    def sample(%__MODULE__{param1: p1, param2: p2}) do
      # Sampling implementation
      :rand.uniform() * p1 + p2
    end

    @impl true
    def sample_n(dist, n) when n > 0 do
      for _ <- 1..n, do: sample(dist)
    end
  end
  ```

  ## Performance Considerations

  - `sample_n/2` may be overridden for vectorized implementations
  - `sample_stream/1` enables lazy evaluation for large sample sizes
  - Batch sampling should minimize per-sample overhead
  """

  @typedoc "Distribution struct implementing this behavior"
  @type distribution :: struct()

  @typedoc "Random seed for reproducibility"
  @type seed :: integer() | {integer(), integer(), integer()}

  @typedoc "Sampled value"
  @type sample_value :: number()

  @doc """
  Generate a single random sample from the distribution.

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  A single randomly sampled value.

  ## Example

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> sample = Normal.sample(dist)
      iex> is_float(sample)
      true
  """
  @callback sample(distribution()) :: sample_value()

  @doc """
  Generate n random samples from the distribution.

  Implementations may optimize this for batch operations, but the
  default implementation simply calls `sample/1` n times.

  ## Parameters

  - `distribution` - The distribution struct
  - `n` - Number of samples to generate (must be positive)

  ## Returns

  A list of n randomly sampled values.

  ## Example

      iex> dist = Uniform.new(min: 0.0, max: 10.0)
      iex> samples = Uniform.sample_n(dist, 100)
      iex> length(samples)
      100
  """
  @callback sample_n(distribution(), n :: pos_integer()) :: [sample_value()]

  @doc """
  Generate a sample with a specific random seed for reproducibility.

  This enables deterministic testing and reproducible simulations.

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
  @callback sample_with_seed(distribution(), seed()) :: sample_value()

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
  @callback sample_stream(distribution()) :: Enumerable.t()

  @optional_callbacks sample_with_seed: 2, sample_stream: 1

  @doc """
  Default implementation helper for sample_with_seed.

  Implementations can use this if they don't have a specialized version.
  """
  @spec default_sample_with_seed(module(), distribution(), seed()) :: sample_value()
  @doc """
  Executes default sample with seed.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_with_seed(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_with_seed(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_with_seed(arg_3, arg_3, arg_3)
    result
  """
  def default_sample_with_seed(module, distribution, seed) do
    seed_tuple = normalize_seed(seed)
    :rand.seed(:exsplus, seed_tuple)
    module.sample(distribution)
  end

  @doc """
  Default implementation helper for sample_stream.

  Creates an infinite stream using `Stream.repeatedly/1`.
  """
  @spec default_sample_stream(module(), distribution()) :: Enumerable.t()
  @doc """
  Executes default sample stream.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_stream(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_stream(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_stream(arg_3, arg_3)
    result
  """
  def default_sample_stream(module, distribution) do
    Stream.repeatedly(fn -> module.sample(distribution) end)
  end

  @doc """
  Default implementation helper for sample_n.

  Simple list comprehension calling sample/1.
  """
  @spec default_sample_n(module(), distribution(), pos_integer()) :: [sample_value()]
  @doc """
  Executes default sample n.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_n(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_n(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Sampler.default_sample_n(arg_3, arg_3, arg_3)
    result
  """
  def default_sample_n(module, distribution, n) when n > 0 do
    for _ <- 1..n, do: module.sample(distribution)
  end

  # Normalize seed to tuple format
  defp normalize_seed(seed) when is_integer(seed), do: {seed, seed, seed}
  defp normalize_seed({_a, _b, _c} = seed), do: seed
end
