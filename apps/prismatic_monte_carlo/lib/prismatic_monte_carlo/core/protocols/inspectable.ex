defprotocol PrismaticMonteCarlo.Core.Inspectable do
  @moduledoc """
  Protocol for meta/introspection of Monte Carlo entities.

  Provides self-describing capabilities for any Monte Carlo entity,
  enabling runtime inspection, validation, and metadata access.

  ## Design Principles

  - **Atomic**: Single responsibility - introspection only
  - **Self-describing**: Entities know their own properties
  - **Validatable**: Runtime correctness checking
  - **Debuggable**: Support for development and diagnostics

  ## Implementation Requirements

  Implementors must provide:
  - `metadata/1` - Return entity metadata as map
  - `type_info/1` - Return entity type identifier
  - `validate/1` - Verify entity correctness

  ## Examples

      # Get metadata about a distribution
      dist = NormalDistribution.new(0, 1)
      meta = Inspectable.metadata(dist)
      # %{family: :normal, parameters: %{mu: 0, sigma: 1}, support: :real, ...}

      # Check type
      type = Inspectable.type_info(dist)
      # :normal_distribution

      # Validate entity
      case Inspectable.validate(dist) do
        :ok -> # Valid
        {:error, reason} -> # Invalid
      end

  ## Use Cases

  - **Debugging**: Inspect entity state and properties
  - **Serialization**: Extract metadata for storage/transmission
  - **Validation**: Verify parameters are in valid ranges
  - **Documentation**: Auto-generate descriptions
  - **Type dispatch**: Runtime type checking and routing
  """

  @typedoc """
  Any type implementing the Inspectable protocol.
  """
  @type t :: term()

  @typedoc """
  Metadata map containing entity properties.
  """
  @type metadata_map :: %{
          optional(:name) => String.t(),
          optional(:type) => atom(),
          optional(:parameters) => map(),
          optional(:support) => term(),
          optional(:properties) => map(),
          optional(:created_at) => DateTime.t(),
          optional(atom()) => term()
        }

  @typedoc """
  Validation result.
  """
  @type validation_result :: :ok | {:error, term()}

  @doc """
  Return metadata describing the entity.

  ## Parameters

  - `entity` - The entity to inspect

  ## Returns

  A map containing entity metadata.

  ## Examples

      iex> dist = NormalDistribution.new(5.0, 2.0)
      iex> meta = PrismaticMonteCarlo.Core.Inspectable.metadata(dist)
      iex> meta.parameters
      %{mu: 5.0, sigma: 2.0}
      iex> meta.support
      {:real, :unbounded}

      iex> sim = MonteCarloSimulation.new(config)
      iex> meta = PrismaticMonteCarlo.Core.Inspectable.metadata(sim)
      iex> meta.iterations
      10000
      iex> meta.convergence_criteria
      %{tolerance: 0.001}

  ## Standard Metadata Keys

  Implementations should include relevant keys:
  - `:name` - Human-readable name
  - `:type` - Entity type atom
  - `:parameters` - Configuration parameters
  - `:support` - Domain/range of values
  - `:properties` - Mathematical properties (e.g., moments)
  - `:created_at` - Creation timestamp
  - `:version` - Schema/format version

  ## Implementation Notes

  - Metadata should be serializable (no functions/PIDs)
  - Include all information needed to recreate entity
  - Use consistent key naming across implementations
  """
  @spec metadata(t()) :: metadata_map()
  def metadata(entity)

  @doc """
  Return the type identifier for the entity.

  ## Parameters

  - `entity` - The entity to identify

  ## Returns

  An atom identifying the entity type.

  ## Examples

      iex> PrismaticMonteCarlo.Core.Inspectable.type_info(NormalDistribution.new(0, 1))
      :normal_distribution

      iex> PrismaticMonteCarlo.Core.Inspectable.type_info(SampleSet.new([1, 2, 3]))
      :sample_set

      iex> PrismaticMonteCarlo.Core.Inspectable.type_info(MonteCarloSimulation.new(cfg))
      :monte_carlo_simulation

  ## Type Hierarchy

  Type atoms should follow a consistent naming convention:
  - Distributions: `:normal_distribution`, `:uniform_distribution`, etc.
  - Collections: `:sample_set`, `:trajectory`, etc.
  - Simulations: `:monte_carlo_simulation`, `:markov_chain`, etc.

  ## Implementation Notes

  - Return a single atom, not a module name
  - Use snake_case for consistency
  - Consider hierarchy (e.g., `:continuous_distribution` parent)
  """
  @spec type_info(t()) :: atom()
  def type_info(entity)

  @doc """
  Validate the entity for correctness.

  ## Parameters

  - `entity` - The entity to validate

  ## Returns

  - `:ok` if the entity is valid
  - `{:error, reason}` if validation fails

  ## Examples

      iex> valid_dist = NormalDistribution.new(0, 1)
      iex> PrismaticMonteCarlo.Core.Inspectable.validate(valid_dist)
      :ok

      iex> invalid_dist = NormalDistribution.new(0, -1)  # negative sigma
      iex> PrismaticMonteCarlo.Core.Inspectable.validate(invalid_dist)
      {:error, {:invalid_parameter, :sigma, "must be positive"}}

      iex> empty_samples = SampleSet.new([])
      iex> PrismaticMonteCarlo.Core.Inspectable.validate(empty_samples)
      {:error, {:empty_samples, "sample set cannot be empty"}}

  ## Validation Checks

  Implementations should verify:
  - Parameter constraints (ranges, types)
  - Internal consistency
  - Required fields present
  - Mathematical validity

  ## Error Format

  Error reasons should be structured:
  - `{:invalid_parameter, param_name, message}`
  - `{:missing_field, field_name}`
  - `{:constraint_violation, constraint, details}`
  - `{:internal_inconsistency, description}`

  ## Implementation Notes

  - Validation should be fast (O(1) or O(n) where n is small)
  - Return first error found or collect all errors
  - Consider optional strict/lenient modes
  """
  @spec validate(t()) :: validation_result()
  def validate(entity)
end
