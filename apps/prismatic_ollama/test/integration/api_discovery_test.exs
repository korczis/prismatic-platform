defmodule PrismaticOllama.Integration.ApiDiscoveryTest do
  @moduledoc """
  Integration test verifying PrismaticOllama satisfies the API
  auto-discovery criteria used by PrismaticApi.Discovery.Scanner.

  The scanner filters for facade modules that:
  1. Start with "Prismatic" (top-level Elixir module)
  2. Have @spec annotations
  3. Have @doc annotations
  """
  use ExUnit.Case, async: true

  @moduletag :api_discovery

  describe "facade module discovery criteria" do
    test "module name starts with Prismatic" do
      name = Atom.to_string(PrismaticOllama)
      assert String.starts_with?(name, "Elixir.Prismatic")
    end

    test "module is a top-level Prismatic module (not nested)" do
      name =
        PrismaticOllama
        |> Atom.to_string()
        |> String.trim_leading("Elixir.")

      # Top-level means exactly one dot-separated segment after "Prismatic"
      parts = String.split(name, ".")
      assert length(parts) == 1
    end

    test "module has @moduledoc" do
      {:docs_v1, _annotation, _lang, _format, moduledoc, _metadata, _docs} =
        Code.fetch_docs(PrismaticOllama)

      assert moduledoc != :none
      assert moduledoc != :hidden
    end

    test "module has documented public functions" do
      {:docs_v1, _annotation, _lang, _format, _moduledoc, _metadata, docs} =
        Code.fetch_docs(PrismaticOllama)

      function_docs =
        Enum.filter(docs, fn
          {{:function, _name, _arity}, _annotation, _signature, doc, _metadata} ->
            doc != :none and doc != :hidden

          _ ->
            false
        end)

      assert function_docs != [],
             "PrismaticOllama should have at least one documented function"
    end

    test "module has @spec annotations" do
      specs = Code.Typespec.fetch_specs(PrismaticOllama)
      assert specs != :error, "PrismaticOllama should have @spec annotations"
      {:ok, spec_list} = specs
      assert spec_list != []
    end

    test "all public functions have specs (full-arity entries)" do
      {:ok, specs} = Code.Typespec.fetch_specs(PrismaticOllama)
      spec_functions = Enum.map(specs, fn {name_arity, _} -> name_arity end)

      # Elixir stores @spec for the declared (maximum) arity only.
      # Functions with defaults like chat(prompt, opts \\ []) produce
      # a spec entry for arity 2, not arity 1.
      expected_specs = [
        {:chat, 2},
        {:generate, 2},
        {:embed, 2},
        {:list_models, 0},
        {:model_info, 1},
        {:pull_model, 1},
        {:health, 0},
        {:version, 0},
        {:supported_operations, 0},
        {:default_model, 0},
        {:chat_with_failover, 2},
        {:select_optimal_model, 2},
        {:warm_up_models, 1},
        {:get_system_status, 0}
      ]

      for expected <- expected_specs do
        assert expected in spec_functions,
               "Missing spec for #{inspect(expected)} in PrismaticOllama"
      end

      assert length(spec_functions) == 14
    end

    test "module exports public functions accessible via __info__" do
      functions = PrismaticOllama.__info__(:functions)
      assert is_list(functions)
      assert {:chat, 1} in functions
      assert {:chat, 2} in functions
      assert {:generate, 1} in functions
      assert {:generate, 2} in functions
      assert {:embed, 1} in functions
      assert {:embed, 2} in functions
      assert {:list_models, 0} in functions
      assert {:model_info, 1} in functions
      assert {:pull_model, 1} in functions
      assert {:health, 0} in functions
      assert {:version, 0} in functions
      assert {:supported_operations, 0} in functions
      assert {:default_model, 0} in functions
    end
  end
end
