defmodule PrismaticAiAlignmentCore do
  @moduledoc """
  Core trait system for AI Alignment.

  Provides a trait-based architecture for AI alignment operations following
  the `PrismaticStorageCore` pattern. Defines behaviors, protocols, and
  compile-time verification for alignment adapters.

  ## Architecture

  The trait system is built around:

  - **Traits**: Core behaviors that alignment adapters must implement
  - **Adapter Macro**: Compile-time trait verification and default implementations
  - **Contract Tests**: Automated compliance testing for adapters

  ## Traits

  ### Core Alignment
  - `Alignable` - Core alignment assessment operations
  - `ValueAssessable` - Value system assessment
  - `SafetyCheckable` - Safety constraint verification

  ### Analysis
  - `Interpretable` - Model interpretability and explanation
  - `Transparent` - Provenance tracking and audit trails
  - `Measurable` - Metric definition and computation

  ### Evolution
  - `Evolvable` - Evolution tracking and drift detection
  - `Verifiable` - Formal verification support

  ### Integration
  - `Mycelializable` - CRDT-based knowledge synchronization
  - `EpistemicAware` - NABLA axiom compliance
  - `Observable` - Event emission and monitoring
  - `Configurable` - Runtime configuration management

  ## Usage

      defmodule MyAlignmentAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [
            PrismaticAiAlignmentCore.Traits.Alignable,
            PrismaticAiAlignmentCore.Traits.SafetyCheckable
          ]

        # Implementation verified at compile time
      end

  ## Examples

      iex> PrismaticAiAlignmentCore.list_traits() |> length()
      12

      iex> PrismaticAiAlignmentCore.validate_config([])
      {:ok, []}

  """

  alias PrismaticAiAlignmentCore.Traits

  @doc """
  Validates configuration for alignment adapters.

  ## Examples

      iex> PrismaticAiAlignmentCore.validate_config([])
      {:ok, []}

      iex> PrismaticAiAlignmentCore.validate_config(timeout: 5000)
      {:ok, [timeout: 5000]}

  """
  @spec validate_config(keyword()) :: {:ok, keyword()} | {:error, term()}
  def validate_config(config) when is_list(config) do
    {:ok, config}
  end

  @doc """
  Verifies that an adapter implements the required traits.

  ## Examples

      iex> PrismaticAiAlignmentCore.verify_traits(%{__struct__: SomeModule}, [])
      :ok

  """
  @spec verify_traits(adapter :: term(), traits :: [module()]) :: :ok | {:error, term()}
  def verify_traits(adapter, traits) when is_list(traits) do
    module = adapter.__struct__

    missing_traits =
      traits
      |> Enum.reject(&trait_implemented?(module, &1))

    case missing_traits do
      [] -> :ok
      missing -> {:error, {:missing_traits, missing}}
    end
  end

  @doc """
  Lists all available alignment traits.

  ## Examples

      iex> traits = PrismaticAiAlignmentCore.list_traits()
      iex> PrismaticAiAlignmentCore.Traits.Alignable in traits
      true

  """
  @spec list_traits() :: [module()]
  def list_traits do
    Traits.all()
  end

  @doc """
  Gets the associated types for a given adapter and trait.
  """
  @spec associated_types(module(), module()) :: map()
  def associated_types(adapter_module, trait_module) do
    case Code.ensure_loaded(adapter_module) do
      {:module, _} ->
        trait_module.associated_types(adapter_module)

      {:error, _} ->
        %{}
    end
  end

  @spec trait_implemented?(module(), module()) :: boolean()
  defp trait_implemented?(module, trait) do
    behaviours =
      module.module_info(:attributes)
      |> Keyword.get(:behaviour, [])

    trait in behaviours
  end
end
