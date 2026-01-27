defmodule PrismaticMycelialNx.Testing.Macros.ContractTest do
  @moduledoc """
  Macro for generating contract tests for modules.

  Automatically verifies that modules implement required behaviors and exports
  expected functions.

  ## Usage

      defmodule MyModuleContractTest do
        use PrismaticMycelialNx.Testing.Macros.ContractTest,
          module: MyModule,
          required_functions: [
            {:start_link, 1},
            {:stop, 1},
            {:get, 2}
          ],
          behaviours: [GenServer]
      end

  ## Generated Tests

  - Function export verification
  - Behaviour implementation check
  - Typespec presence validation
  - Documentation completeness

  ## Options

  - `:module` - Module under test (required)
  - `:required_functions` - List of `{name, arity}` tuples
  - `:behaviours` - List of expected behaviours
  - `:check_docs` - Verify @doc/@moduledoc presence (default: true)
  - `:check_specs` - Verify @spec presence (default: true)
  """

  @doc """
  Generates contract tests for a module.
  """
  defmacro __using__(opts) do
    module = Keyword.fetch!(opts, :module)
    required_functions = Keyword.get(opts, :required_functions, [])
    behaviours = Keyword.get(opts, :behaviours, [])
    check_docs = Keyword.get(opts, :check_docs, true)
    check_specs = Keyword.get(opts, :check_specs, true)

    quote do
      use ExUnit.Case, async: true

      @moduletag :contract

      describe "#{inspect(unquote(module))} contract" do
        # Function export tests
        unquote(generate_export_tests(module, required_functions))

        # Behaviour implementation tests
        unquote(generate_behaviour_tests(module, behaviours))

        # Documentation tests
        if unquote(check_docs) do
          unquote(generate_doc_tests(module))
        end

        # Typespec tests
        if unquote(check_specs) do
          unquote(generate_spec_tests(module, required_functions))
        end
      end
    end
  end

  defp generate_export_tests(module, required_functions) do
    tests =
      Enum.map(required_functions, fn {name, arity} ->
        quote do
          test "exports #{unquote(name)}/#{unquote(arity)}" do
            assert function_exported?(unquote(module), unquote(name), unquote(arity)),
                   "#{inspect(unquote(module))} should export #{unquote(name)}/#{unquote(arity)}"
          end
        end
      end)

    quote do
      unquote_splicing(tests)
    end
  end

  defp generate_behaviour_tests(module, behaviours) do
    tests =
      Enum.map(behaviours, fn behaviour ->
        quote do
          test "implements #{inspect(unquote(behaviour))} behaviour" do
            behaviours = unquote(module).__info__(:attributes)[:behaviour] || []

            assert unquote(behaviour) in behaviours,
                   "#{inspect(unquote(module))} should implement #{inspect(unquote(behaviour))}"
          end
        end
      end)

    quote do
      unquote_splicing(tests)
    end
  end

  defp generate_doc_tests(module) do
    quote do
      test "has @moduledoc" do
        case Code.fetch_docs(unquote(module)) do
          {:docs_v1, _, :elixir, _, %{"en" => moduledoc}, _, _} ->
            assert moduledoc != nil and moduledoc != "",
                   "#{inspect(unquote(module))} should have @moduledoc"

          {:docs_v1, _, :elixir, _, :hidden, _, _} ->
            # Hidden modules are acceptable
            :ok

          {:docs_v1, _, :elixir, _, :none, _, _} ->
            flunk("#{inspect(unquote(module))} is missing @moduledoc")

          {:error, _} ->
            # Can't fetch docs, skip
            :ok
        end
      end
    end
  end

  defp generate_spec_tests(module, required_functions) do
    tests =
      Enum.map(required_functions, fn {name, arity} ->
        quote do
          test "has @spec for #{unquote(name)}/#{unquote(arity)}" do
            case Code.Typespec.fetch_specs(unquote(module)) do
              {:ok, specs} ->
                spec_names = Enum.map(specs, fn {{n, a}, _} -> {n, a} end)

                assert {unquote(name), unquote(arity)} in spec_names,
                       "#{inspect(unquote(module))}.#{unquote(name)}/#{unquote(arity)} should have @spec"

              :error ->
                # Can't fetch specs, skip
                :ok
            end
          end
        end
      end)

    quote do
      unquote_splicing(tests)
    end
  end
end
