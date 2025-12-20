defprotocol PrismaticMonteCarlo.Core.Streamable do
  @moduledoc """
  Protocol for streamable entities.

  Provides lazy evaluation support for Monte Carlo computations,
  enabling efficient processing of large or infinite sequences
  of samples and simulation results.

  ## Design Principles

  - **Atomic**: Single responsibility - streaming only
  - **Lazy**: Evaluation deferred until consumption
  - **Memory-efficient**: Constant memory for infinite streams
  - **Composable**: Streams can be transformed and combined

  ## Implementation Requirements

  Implementors must provide:
  - `to_stream/1` - Convert entity to lazy stream
  - `from_stream/1` - Construct entity from stream

  ## Stream Properties

  Streams produced by this protocol should:
  - Be lazy (elements computed on demand)
  - Be potentially infinite (for distributions)
  - Support standard Enum/Stream operations
  - Be memory-efficient for large datasets

  ## Examples

      # Convert distribution to sample stream
      dist = NormalDistribution.new(0, 1)
      stream = Streamable.to_stream(dist)
      samples = stream |> Enum.take(10000)

      # Create distribution from sample stream
      stream = Stream.repeatedly(fn -> :rand.uniform() end)
      empirical = Streamable.from_stream(stream)

  ## Use Cases

  - **Large-scale sampling**: Process millions of samples without memory issues
  - **Online algorithms**: Running statistics on streaming data
  - **Infinite simulations**: Continuous monitoring/sampling
  - **Pipeline processing**: Integrate with Flow/GenStage
  """

  @typedoc """
  Any type implementing the Streamable protocol.
  """
  @type t :: term()

  @doc """
  Convert the entity to a lazy stream.

  ## Parameters

  - `entity` - The entity to convert

  ## Returns

  A lazy enumerable stream.

  ## Examples

      iex> dist = ExponentialDistribution.new(1.0)
      iex> stream = PrismaticMonteCarlo.Core.Streamable.to_stream(dist)
      iex> first_100 = stream |> Enum.take(100)
      iex> length(first_100)
      100

      iex> samples = SampleSet.new([1, 2, 3, 4, 5])
      iex> stream = PrismaticMonteCarlo.Core.Streamable.to_stream(samples)
      iex> Enum.to_list(stream)
      [1, 2, 3, 4, 5]

  ## Stream Characteristics

  For distributions:
  - Stream is infinite
  - Each element is an independent sample
  - Lazily evaluated

  For finite collections:
  - Stream matches collection size
  - May be cyclic if specified

  ## Implementation Notes

  - Use `Stream.repeatedly/1` or `Stream.unfold/2` for infinite streams
  - Ensure memory efficiency for large iterations
  - Consider parallelization hints for Flow integration
  """
  @spec to_stream(t()) :: Enumerable.t()
  def to_stream(entity)

  @doc """
  Construct an entity from a stream.

  ## Parameters

  - `stream` - The stream to construct from

  ## Returns

  An entity of the implementing type.

  ## Examples

      iex> stream = Stream.repeatedly(fn -> :rand.normal() end)
      iex> empirical = PrismaticMonteCarlo.Core.Streamable.from_stream(stream)
      # Creates empirical distribution from samples

      iex> data_stream = Stream.map(1..1000, fn _ -> :rand.uniform() end)
      iex> sample_set = PrismaticMonteCarlo.Core.Streamable.from_stream(data_stream)

  ## Materialization

  For infinite streams, `from_stream/1` may:
  - Take a default number of samples
  - Create a lazy/deferred entity
  - Require explicit materialization

  ## Implementation Notes

  - Handle both finite and infinite streams appropriately
  - May need to materialize samples for statistical computations
  - Consider memory implications for large streams
  - Document default behavior for infinite streams
  """
  @spec from_stream(Enumerable.t()) :: t()
  def from_stream(stream)
end
