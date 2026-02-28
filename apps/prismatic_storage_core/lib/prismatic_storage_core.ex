defmodule PrismaticStorageCore do
  @moduledoc """
  Core trait system for Prismatic Storage.

  Provides a Rust-inspired trait system for Elixir storage abstraction with
  compile-time verification, default implementations, and type safety.

  ## Architecture

  The trait system is built around:

  - **Traits**: Core behaviors that storage adapters can implement
  - **Protocols**: Elixir protocols for polymorphic dispatch
  - **Behaviors**: Compile-time contract verification
  - **Associated Types**: Type-safe generic programming
  - **Associated Constants**: Adapter-specific configuration

  ## Usage

  Define a storage adapter by implementing required traits:

      defmodule MyAdapter do
        use PrismaticStorageCore.Adapter,
          traits: [Storable, Queryable]

        # Implementation automatically verified at compile time
      end

  ## Examples

      iex> PrismaticStorageCore.validate_config([])
      {:ok, []}

      iex> PrismaticStorageCore.list_traits()
      [PrismaticStorageCore.Traits.Storable, PrismaticStorageCore.Traits.Identifiable, PrismaticStorageCore.Traits.Queryable, PrismaticStorageCore.Traits.Streamable, PrismaticStorageCore.Traits.Transactional, PrismaticStorageCore.Traits.Observable]

  """

  alias PrismaticStorageCore.Traits

  @doc """
  Validates configuration for storage adapters.

  ## Examples

      iex> PrismaticStorageCore.validate_config([])
      {:ok, []}

      iex> PrismaticStorageCore.validate_config([timeout: 5000])
      {:ok, [timeout: 5000]}

  """
  @spec validate_config(keyword()) :: {:ok, keyword()} | {:error, term()}
  def validate_config(config) when is_list(config) do
    {:ok, config}
  end

  @doc """
  Verifies that an adapter implements the required traits.

  ## Examples

      iex> PrismaticStorageCore.verify_traits(%{__struct__: TestModule}, [])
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
  Lists all available traits in the system.

  ## Examples

      iex> traits = PrismaticStorageCore.list_traits()
      iex> Enum.member?(traits, PrismaticStorageCore.Traits.Storable)
      true

  """
  @spec list_traits() :: [module()]
  def list_traits do
    [
      Traits.Storable,
      Traits.Identifiable,
      Traits.Queryable,
      Traits.Streamable,
      Traits.Transactional,
      Traits.Observable
    ]
  end

  @doc """
  Gets the associated types for a given adapter and trait.

  ## Examples

      iex> types = PrismaticStorageCore.associated_types(TestAdapter, PrismaticStorageCore.Traits.Storable)
      iex> is_map(types)
      true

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

  # Private functions

  @spec trait_implemented?(module(), module()) :: boolean()
  defp trait_implemented?(module, trait) do
    behaviours =
      module.module_info(:attributes)
      |> Keyword.get(:behaviour, [])

    trait in behaviours
  end
end
