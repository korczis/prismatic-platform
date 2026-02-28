defprotocol PrismaticMonteCarlo.Core.Sampleable do
  @moduledoc """
  Protocol for anything that can be sampled.

  This is the foundational atomic protocol for Monte Carlo sampling operations.
  Any entity implementing this protocol can participate in Monte Carlo simulations.

  ## Design Principles

  - **Atomic**: Single responsibility - sampling only
  - **Generic**: Works with any sampleable entity
  - **Polymorphic**: Dispatch based on entity type
  - **Composable**: Results can be composed with other protocols

  ## Implementation Requirements

  Implementors must provide:
  - `sample/1` - Generate a single sample
  - `sample_n/2` - Generate n samples efficiently
  - `stream/1` - Generate an infinite lazy stream

  ## Examples

      # Implementing for a custom distribution
      defimpl PrismaticMonteCarlo.Core.Sampleable, for: MyDistribution do
        def sample(%MyDistribution{} = dist) do
          # Generate single sample from distribution
        end

        def sample_n(%MyDistribution{} = dist, n) do
          # Efficiently generate n samples
        end

        def stream(%MyDistribution{} = dist) do
          Stream.repeatedly(fn -> sample(dist) end)
        end
      end

  ## Performance Considerations

  - `sample_n/2` should be optimized for batch generation when possible
  - `stream/1` should be lazy and memory-efficient
  - Implementations may use vectorized operations internally
  """

  @typedoc """
  Any type implementing the Sampleable protocol.
  """
  @type t :: term()

  @typedoc """
  A sample value - typically numeric but can be any term.
  """
  @type sample_value :: number() | term()

  @doc """
  Generate a single sample from the sampleable entity.

  ## Parameters

  - `sampleable` - The entity to sample from

  ## Returns

  A single sample value.

  ## Examples

      iex> dist = MyDistribution.normal(0, 1)
      iex> sample = PrismaticMonteCarlo.Core.Sampleable.sample(dist)
      iex> is_number(sample)
      true

  ## Implementation Notes

  - Must be deterministic given the same random state
  - Should respect any configuration in the sampleable entity
  - May use process-local RNG state
  """
  @spec sample(t()) :: sample_value()
  def sample(sampleable)

  @doc """
  Generate n samples from the sampleable entity.

  ## Parameters

  - `sampleable` - The entity to sample from
  - `n` - Number of samples to generate (must be positive)

  ## Returns

  A list of n sample values.

  ## Examples

      iex> dist = MyDistribution.uniform(0, 1)
      iex> samples = PrismaticMonteCarlo.Core.Sampleable.sample_n(dist, 1000)
      iex> length(samples)
      1000

  ## Implementation Notes

  - Should be more efficient than calling `sample/1` n times when possible
  - May use vectorized/batch operations internally
  - Order of samples should be consistent with sequential calls
  """
  @spec sample_n(t(), pos_integer()) :: [sample_value()]
  def sample_n(sampleable, n)

  @doc """
  Generate an infinite lazy stream of samples.

  ## Parameters

  - `sampleable` - The entity to sample from

  ## Returns

  An enumerable stream that yields samples lazily.

  ## Examples

      iex> dist = MyDistribution.exponential(1.0)
      iex> stream = PrismaticMonteCarlo.Core.Sampleable.stream(dist)
      iex> first_10 = stream |> Enum.take(10)
      iex> length(first_10)
      10

  ## Implementation Notes

  - Must be lazy - samples generated on demand
  - Should be memory-efficient for large sample counts
  - Can be composed with Stream functions
  """
  @spec stream(t()) :: Enumerable.t()
  def stream(sampleable)
end
