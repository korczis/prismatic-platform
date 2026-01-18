# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

# Exclude doctest for trait modules with example MyAdapter that isn't defined
ExUnit.start(exclude: [:doctest])

defmodule PrismaticStorageCoreTestHelper do
  @moduledoc """
  Enhanced test utilities for Prismatic Storage Core testing.

  Propagated from Enhanced Test Suite Template - provides:
  - Module/function creation and testing
  - AST-based code validation
  - Trait implementation verification
  - Property testing helpers
  - Contract testing utilities

  Based on AIAD Enhanced Test Suite Template (mycelial propagation).
  """

  import ExUnit.Assertions

  @doc """
  Creates a test module with the given code for trait testing.
  """
  def create_test_module(code, module_name \\ "TestModule") do
    try do
      Code.eval_string(code, [], file: "#{module_name}.ex")
    rescue
      e -> {:error, e}
    else
      {_result, _bindings} -> {:ok, module_name}
    end
  end

  @doc """
  Validates trait implementation against core requirements.
  """
  def validate_trait_implementation(module, trait) when is_atom(module) and is_atom(trait) do
    case Code.ensure_loaded(module) do
      {:module, ^module} ->
        trait_functions = trait.behaviour_info(:callbacks)
        implemented_functions = module.__info__(:functions)

        missing = trait_functions -- implemented_functions

        if Enum.empty?(missing) do
          {:ok, :complete}
        else
          {:error, {:missing_functions, missing}}
        end

      {:error, reason} ->
        {:error, {:module_not_loaded, reason}}
    end
  end

  @doc """
  Asserts that a module correctly implements a trait.
  """
  def assert_trait_implementation(module, trait) do
    case validate_trait_implementation(module, trait) do
      {:ok, :complete} ->
        :ok

      {:error, {:missing_functions, missing}} ->
        flunk("Module #{inspect(module)} missing trait functions: #{inspect(missing)}")

      {:error, {:module_not_loaded, reason}} ->
        flunk("Could not load module #{inspect(module)}: #{inspect(reason)}")
    end
  end

  @doc """
  Creates a property test assertion for trait behavior.
  """
  def assert_trait_property(module, property_fn, generator) do
    import PropCheck

    property = forall(data <- generator, do: property_fn.(module, data))

    case PropCheck.quickcheck(property) do
      true -> :ok
      {:error, reason} -> flunk("Property test failed: #{inspect(reason)}")
    end
  end

  @doc """
  Verifies contract test execution for trait implementation.
  """
  def assert_contract_test_passes(module, contract_module) do
    test_results = contract_module.run_contract_tests(module)

    failures = Enum.filter(test_results, fn {_test, result} -> result != :ok end)

    assert Enum.empty?(failures),
           "Contract tests failed for #{inspect(module)}: #{inspect(failures)}"
  end

  @doc """
  Helper for creating storage adapter test instances.
  """
  def create_adapter_instance(adapter_module, opts \\ []) do
    case adapter_module.start_link(opts) do
      {:ok, pid} -> {:ok, pid}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Cleanup helper for adapter instances.
  """
  def cleanup_adapter_instance(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid)
    end

    :ok
  end
end
