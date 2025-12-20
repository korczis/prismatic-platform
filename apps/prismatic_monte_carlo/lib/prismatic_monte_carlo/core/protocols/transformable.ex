defprotocol PrismaticMonteCarlo.Core.Transformable do
  @moduledoc """
  Protocol for transformable entities.

  Provides a functional interface for transforming Monte Carlo entities
  using map, filter, and reduce operations. Enables lambda-like composition
  and functional programming patterns.

  ## Design Principles

  - **Atomic**: Single responsibility - transformations only
  - **Functional**: Pure functional transformations
  - **Composable**: Transformations can be chained
  - **Lazy**: Transformations may be deferred until evaluation

  ## Implementation Requirements

  Implementors must provide:
  - `map/2` - Apply function to each element
  - `filter/2` - Select elements matching predicate
  - `reduce/3` - Fold elements with accumulator

  ## Functor Laws

  Implementations should satisfy functor laws where applicable:
  - Identity: `map(entity, fn x -> x end) == entity`
  - Composition: `map(map(entity, f), g) == map(entity, fn x -> g.(f.(x)) end)`

  ## Examples

      # Transform distribution samples
      dist = NormalDistribution.new(0, 1)
      transformed = Transformable.map(dist, fn x -> x * 2 + 1 end)
      # Equivalent to N(1, 2) distribution

      # Filter simulation results
      results = SimulationResults.new(samples)
      positive = Transformable.filter(results, fn x -> x > 0 end)

      # Reduce to aggregate
      total = Transformable.reduce(results, 0, fn x, acc -> x + acc end)

  ## Deferred Execution

  Implementations may defer transformation until samples are materialized:
  - Distributions: Transform the sampling function
  - Streams: Create transformed stream
  - Collections: Immediate or lazy based on implementation
  """

  @typedoc """
  Any type implementing the Transformable protocol.
  """
  @type t :: term()

  @doc """
  Apply a transformation function to each element of the entity.

  ## Parameters

  - `entity` - The entity to transform
  - `fun` - The transformation function

  ## Returns

  A new entity of the same type with transformed elements.

  ## Examples

      iex> samples = SampleSet.new([1, 2, 3, 4, 5])
      iex> doubled = PrismaticMonteCarlo.Core.Transformable.map(samples, fn x -> x * 2 end)
      iex> SampleSet.to_list(doubled)
      [2, 4, 6, 8, 10]

      iex> dist = UniformDistribution.new(0, 1)
      iex> scaled = PrismaticMonteCarlo.Core.Transformable.map(dist, fn x -> x * 10 end)
      # Now samples from U(0, 10)

  ## Implementation Notes

  - For distributions, this creates a derived distribution
  - For collections, this may be eager or lazy
  - The returned type should match the input type
  """
  @spec map(t(), (any() -> any())) :: t()
  def map(entity, fun)

  @doc """
  Filter elements of the entity by a predicate.

  ## Parameters

  - `entity` - The entity to filter
  - `pred` - The predicate function (returns boolean)

  ## Returns

  A new entity containing only elements satisfying the predicate.

  ## Examples

      iex> samples = SampleSet.new([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
      iex> evens = PrismaticMonteCarlo.Core.Transformable.filter(samples, fn x -> rem(x, 2) == 0 end)
      iex> SampleSet.to_list(evens)
      [2, 4, 6, 8, 10]

      iex> results = SimulationResults.new(outcomes)
      iex> profitable = PrismaticMonteCarlo.Core.Transformable.filter(results, fn x -> x > 0 end)

  ## Implementation Notes

  - For finite collections, filters elements
  - For distributions, creates conditional/truncated distribution
  - For streams, creates filtered stream (may be sparse)

  ## Warning

  Filtering distributions changes the underlying probability measure.
  Use with understanding of the statistical implications.
  """
  @spec filter(t(), (any() -> boolean())) :: t()
  def filter(entity, pred)

  @doc """
  Reduce the entity to a single value using an accumulator.

  ## Parameters

  - `entity` - The entity to reduce
  - `acc` - The initial accumulator value
  - `fun` - The reduction function `(element, accumulator) -> new_accumulator`

  ## Returns

  The final accumulated value.

  ## Examples

      iex> samples = SampleSet.new([1, 2, 3, 4, 5])
      iex> sum = PrismaticMonteCarlo.Core.Transformable.reduce(samples, 0, fn x, acc -> x + acc end)
      iex> sum
      15

      iex> samples = SampleSet.new([3, 1, 4, 1, 5, 9, 2, 6])
      iex> max = PrismaticMonteCarlo.Core.Transformable.reduce(samples, 0, fn x, acc -> max(x, acc) end)
      iex> max
      9

  ## Implementation Notes

  - Forces evaluation of lazy entities
  - For infinite streams, may require take/limit first
  - Order of reduction is implementation-defined
  """
  @spec reduce(t(), any(), (any(), any() -> any())) :: any()
  def reduce(entity, acc, fun)
end
