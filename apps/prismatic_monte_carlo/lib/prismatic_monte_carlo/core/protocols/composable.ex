defprotocol PrismaticMonteCarlo.Core.Composable do
  @moduledoc """
  Protocol for composable entities.

  Enables functional composition of Monte Carlo entities, supporting
  monadic patterns and category theory concepts for building complex
  probabilistic models from simpler components.

  ## Design Principles

  - **Atomic**: Single responsibility - composition only
  - **Algebraic**: Based on category theory / monad patterns
  - **Associative**: Composition is associative
  - **Chainable**: Enables monadic bind operations

  ## Implementation Requirements

  Implementors must provide:
  - `compose/2` - Compose two entities
  - `chain/2` - Monadic bind (flatMap)
  - `identity/1` - Identity element for composition

  ## Monad Laws

  Implementations should satisfy monad laws:
  - Left identity: `chain(identity(a), f) == f.(a)`
  - Right identity: `chain(m, fn a -> identity(a) end) == m`
  - Associativity: `chain(chain(m, f), g) == chain(m, fn a -> chain(f.(a), g) end)`

  ## Examples

      # Compose distributions (convolution)
      d1 = NormalDistribution.new(0, 1)
      d2 = NormalDistribution.new(0, 1)
      sum_dist = Composable.compose(d1, d2)
      # Result: N(0, sqrt(2)) - sum of two independent normals

      # Chain dependent distributions
      prior = BetaDistribution.new(1, 1)
      likelihood = fn p -> BinomialDistribution.new(10, p) end
      posterior_predictive = Composable.chain(prior, likelihood)

  ## Composition Semantics

  The meaning of composition depends on context:
  - Distributions: May represent sum, product, or joint distribution
  - Simulations: Sequential execution with state passing
  - Transforms: Function composition
  """

  @typedoc """
  Any type implementing the Composable protocol.
  """
  @type t :: term()

  @doc """
  Compose two entities into a combined entity.

  ## Parameters

  - `a` - First entity
  - `b` - Second entity

  ## Returns

  A new entity representing the composition of a and b.

  ## Examples

      iex> d1 = NormalDistribution.new(1, 1)
      iex> d2 = NormalDistribution.new(2, 1)
      iex> composed = PrismaticMonteCarlo.Core.Composable.compose(d1, d2)
      # For additive composition: N(3, sqrt(2))

      iex> sim1 = Simulation.new(step1)
      iex> sim2 = Simulation.new(step2)
      iex> combined = PrismaticMonteCarlo.Core.Composable.compose(sim1, sim2)
      # Sequential simulation: step1 then step2

  ## Composition Properties

  Composition should be:
  - **Closed**: Result is same type as inputs
  - **Associative**: `compose(compose(a, b), c) == compose(a, compose(b, c))`
  - **Well-defined**: Semantics clear for the entity type

  ## Implementation Notes

  The exact semantics depend on the entity type:
  - Distributions: Often convolution (sum of independent RVs)
  - Functions: Standard function composition
  - Simulations: Sequential execution
  """
  @spec compose(t(), t()) :: t()
  def compose(a, b)

  @doc """
  Monadic bind operation (flatMap/chain).

  Applies a function that returns a composable entity to the
  result of the current entity, then flattens the result.

  ## Parameters

  - `entity` - The entity to chain from
  - `fun` - Function that takes a value and returns a new entity

  ## Returns

  A new entity representing the chained computation.

  ## Examples

      iex> # Bayesian inference pattern
      iex> prior = BetaDistribution.new(2, 2)
      iex> likelihood = fn theta -> BernoulliDistribution.new(theta) end
      iex> model = PrismaticMonteCarlo.Core.Composable.chain(prior, likelihood)

      iex> # Sequential simulation with state
      iex> init = Simulation.constant(initial_state)
      iex> step = fn state -> Simulation.evolve(state) end
      iex> trajectory = PrismaticMonteCarlo.Core.Composable.chain(init, step)

  ## Monadic Semantics

  This is the fundamental operation for probabilistic programming:
  - Sample from prior distribution
  - Use sample to parameterize next distribution
  - Result is the joint/marginal distribution

  ## Implementation Notes

  For distributions, this enables:
  - Hierarchical models
  - Dependent random variables
  - Bayesian inference patterns
  """
  @spec chain(t(), (any() -> t())) :: t()
  def chain(entity, fun)

  @doc """
  Return the identity element for composition.

  Creates an entity that, when composed with another,
  leaves it unchanged.

  ## Parameters

  - `entity` - An entity (used for type inference)

  ## Returns

  The identity element for the entity's type.

  ## Examples

      iex> dist = NormalDistribution.new(5, 2)
      iex> id = PrismaticMonteCarlo.Core.Composable.identity(dist)
      iex> PrismaticMonteCarlo.Core.Composable.compose(dist, id) == dist
      true

  ## Identity Properties

  For all entities e:
  - `compose(e, identity(e)) == e` (right identity)
  - `compose(identity(e), e) == e` (left identity)

  ## Implementation Notes

  The identity depends on composition semantics:
  - Additive composition: Zero/constant distribution
  - Multiplicative: Unit distribution
  - Function composition: Identity function
  """
  @spec identity(t()) :: t()
  def identity(entity)
end
