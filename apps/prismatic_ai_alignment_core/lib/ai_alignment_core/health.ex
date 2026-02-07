defmodule PrismaticAiAlignmentCore.Health do
  @moduledoc """
  Health check system for alignment adapters and the trait system.

  Provides runtime introspection of the alignment infrastructure, including
  trait loading verification, adapter discovery, contract validation, and
  overall system status reporting.

  ## Usage

      # Verify the trait system is fully loaded
      :ok = PrismaticAiAlignmentCore.Health.check_trait_system()

      # List all registered adapters
      adapters = PrismaticAiAlignmentCore.Health.list_loaded_adapters()

      # Verify a specific adapter's contracts
      :ok = PrismaticAiAlignmentCore.Health.verify_adapter_contracts(MyAdapter)

      # Get overall system status
      status = PrismaticAiAlignmentCore.Health.system_status()

  """

  alias PrismaticAiAlignmentCore.Traits

  @expected_trait_count 12

  @doc """
  Verifies that all 12 alignment traits are loaded and accessible.

  Returns `:ok` if all traits are loaded. Returns `{:error, {:missing_traits, list}}`
  if any traits failed to load, where `list` contains the missing trait modules.

  ## Examples

      iex> PrismaticAiAlignmentCore.Health.check_trait_system()
      :ok

  """
  @spec check_trait_system() :: :ok | {:error, term()}
  def check_trait_system do
    all_traits = Traits.all()

    if length(all_traits) != @expected_trait_count do
      {:error, {:unexpected_trait_count, length(all_traits), @expected_trait_count}}
    else
      missing =
        all_traits
        |> Enum.reject(fn trait ->
          match?({:module, _}, Code.ensure_loaded(trait))
        end)

      case missing do
        [] -> :ok
        traits -> {:error, {:missing_traits, traits}}
      end
    end
  end

  @doc """
  Lists all modules that use `PrismaticAiAlignmentCore.Adapter`.

  Discovers adapter modules by checking all loaded modules for the
  `__adapter_traits__/0` function injected by the adapter macro.

  Returns a list of adapter module atoms.

  ## Examples

      iex> adapters = PrismaticAiAlignmentCore.Health.list_loaded_adapters()
      iex> is_list(adapters)
      true

  """
  @spec list_loaded_adapters() :: [module()]
  def list_loaded_adapters do
    :code.all_loaded()
    |> Enum.map(fn {module, _} -> module end)
    |> Enum.filter(fn module ->
      function_exported?(module, :__adapter_traits__, 0)
    end)
  end

  @doc """
  Runs contract verification checks on a specific adapter module.

  Verifies that the adapter:

  1. Exports `__adapter_traits__/0`
  2. Declares at least one trait
  3. Implements all required callbacks for each declared trait

  Returns `:ok` if all checks pass. Returns `{:error, errors}` where
  `errors` is a list of error tuples describing failures.

  ## Parameters

  - `adapter_module` - The adapter module to verify

  ## Examples

      PrismaticAiAlignmentCore.Health.verify_adapter_contracts(MyAdapter)
      :ok

  """
  @spec verify_adapter_contracts(module()) :: :ok | {:error, [term()]}
  def verify_adapter_contracts(adapter_module) do
    errors = []

    errors =
      case Code.ensure_loaded(adapter_module) do
        {:module, _} -> errors
        {:error, reason} -> [{:module_not_loaded, adapter_module, reason} | errors]
      end

    errors =
      if function_exported?(adapter_module, :__adapter_traits__, 0) do
        traits = adapter_module.__adapter_traits__()

        if traits == [] do
          [{:no_traits_declared, adapter_module} | errors]
        else
          trait_errors =
            Enum.flat_map(traits, fn trait ->
              verify_trait_callbacks(adapter_module, trait)
            end)

          trait_errors ++ errors
        end
      else
        [{:not_an_adapter, adapter_module} | errors]
      end

    case errors do
      [] -> :ok
      errs -> {:error, Enum.reverse(errs)}
    end
  end

  @doc """
  Returns the overall system health status as a map.

  The status map includes:

  - `:trait_system` - Result of `check_trait_system/0`
  - `:trait_count` - Number of loaded traits
  - `:adapter_count` - Number of discovered adapters
  - `:adapters` - List of discovered adapter modules
  - `:timestamp` - When the health check was performed

  ## Examples

      iex> status = PrismaticAiAlignmentCore.Health.system_status()
      iex> is_map(status)
      true
      iex> Map.has_key?(status, :trait_system)
      true

  """
  @spec system_status() :: map()
  def system_status do
    adapters = list_loaded_adapters()

    %{
      trait_system: check_trait_system(),
      trait_count: length(Traits.all()),
      adapter_count: length(adapters),
      adapters: adapters,
      timestamp: DateTime.utc_now()
    }
  end

  @spec verify_trait_callbacks(module(), module()) :: [term()]
  defp verify_trait_callbacks(adapter_module, trait) do
    case Code.ensure_loaded(trait) do
      {:module, _} ->
        callbacks = trait.behaviour_info(:callbacks)

        optional =
          if function_exported?(trait, :behaviour_info, 1) do
            try do
              trait.behaviour_info(:optional_callbacks)
            rescue
              _ -> []
            end
          else
            []
          end

        required = callbacks -- optional

        Enum.flat_map(required, fn {function, arity} ->
          if function_exported?(adapter_module, function, arity) do
            []
          else
            [{:missing_callback, adapter_module, trait, {function, arity}}]
          end
        end)

      {:error, reason} ->
        [{:trait_not_loaded, trait, reason}]
    end
  end
end
