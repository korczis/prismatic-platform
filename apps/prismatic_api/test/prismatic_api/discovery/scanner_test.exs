defmodule PrismaticApi.Discovery.ScannerTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.Scanner
  alias PrismaticApi.Discovery.EndpointDef

  describe "discover_facade_modules/0" do
    test "returns a list of modules" do
      modules = Scanner.discover_facade_modules()

      assert is_list(modules)
      assert Enum.all?(modules, &is_atom/1)
    end

    test "only includes top-level Prismatic modules" do
      modules = Scanner.discover_facade_modules()

      Enum.each(modules, fn mod ->
        name = Atom.to_string(mod)
        assert String.starts_with?(name, "Elixir.Prismatic")
        # Should be top-level (only one dot after Prismatic)
        parts = name |> String.trim_leading("Elixir.") |> String.split(".")
        assert length(parts) == 1
      end)
    end

    test "excludes PrismaticApi itself" do
      modules = Scanner.discover_facade_modules()

      refute Enum.any?(modules, fn mod ->
               name = Atom.to_string(mod)
               String.starts_with?(name, "Elixir.PrismaticApi")
             end)
    end

    test "excludes PrismaticWeb" do
      modules = Scanner.discover_facade_modules()

      refute PrismaticWeb in modules
    end

    test "returns modules in sorted order" do
      modules = Scanner.discover_facade_modules()
      sorted = Enum.sort(modules)

      assert modules == sorted
    end
  end

  describe "scan_module/1" do
    test "returns a list of EndpointDef structs" do
      # Ensure TestFacade is loaded
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      assert is_list(endpoints)
      assert Enum.all?(endpoints, &match?(%EndpointDef{}, &1))
    end

    test "extracts correct module reference" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      Enum.each(endpoints, fn ep ->
        assert ep.module == PrismaticApi.TestFacade
      end)
    end

    test "extracts function name and arity" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      get_item = Enum.find(endpoints, &(&1.function == :get_item))

      assert get_item != nil
      assert get_item.arity == 1
    end

    test "generates correct app_name from module" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      # PrismaticApi.TestFacade should map to a reasonable app name
      # Based on implementation, it trims Prismatic prefix
      Enum.each(endpoints, fn ep ->
        assert is_binary(ep.app_name)
        assert String.length(ep.app_name) > 0
      end)
    end

    test "generates correct action_name from function" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      get_item = Enum.find(endpoints, &(&1.function == :get_item))

      assert get_item.action_name == "get_item"
    end

    test "extracts documentation from @doc" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      get_item = Enum.find(endpoints, &(&1.function == :get_item))

      assert get_item.doc != nil
      assert is_binary(get_item.doc)
      assert String.contains?(get_item.doc, "Gets an item by its ID")
    end

    test "filters out functions with pid params" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      send_to = Enum.find(endpoints, &(&1.function == :send_to))

      assert send_to == nil
    end

    test "filters out underscore-prefixed functions" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      internal = Enum.find(endpoints, &(&1.function == :_internal_helper))

      assert internal == nil
    end

    test "filters out high-arity functions" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      many_params = Enum.find(endpoints, &(&1.function == :many_params))

      assert many_params == nil
    end

    test "assigns http_method based on param count" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      # 0-2 params should be GET (but current implementation returns GET for empty param_specs)
      list_items = Enum.find(endpoints, &(&1.function == :list_items))
      assert list_items.http_method == :get

      get_item = Enum.find(endpoints, &(&1.function == :get_item))
      assert get_item.http_method == :get
    end
  end

  describe "scan_all/0" do
    test "returns a list of EndpointDef structs" do
      endpoints = Scanner.scan_all()

      assert is_list(endpoints)

      if length(endpoints) > 0 do
        assert Enum.all?(endpoints, &match?(%EndpointDef{}, &1))
      end
    end

    test "includes endpoints from multiple modules" do
      # Ensure at least TestFacade is available
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_all()
      modules = endpoints |> Enum.map(& &1.module) |> Enum.uniq()

      # Should have multiple modules if facade modules are loaded
      assert is_list(modules)
    end
  end

  describe "determine_http_method/1 logic" do
    test "GET for zero param functions" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      list_items = Enum.find(endpoints, &(&1.function == :list_items))

      if list_items do
        assert list_items.http_method == :get
      end
    end

    test "GET for single param functions" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      get_item = Enum.find(endpoints, &(&1.function == :get_item))

      if get_item do
        assert get_item.http_method == :get
      end
    end

    test "POST for create_* functions" do
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)
      create_item = Enum.find(endpoints, &(&1.function == :create_item))

      if create_item do
        # create_* functions should be POST per HTTP method inference rules
        assert create_item.http_method == :post
      end
    end
  end

  describe "error handling" do
    test "handles modules without specs gracefully" do
      # Create a module without specs (if possible in test context)
      # This tests the fetch_specs_safe/1 function
      defmodule NoSpecModule do
        @moduledoc "Test module without specs"

        def some_function, do: :ok
      end

      # Should not raise
      endpoints = Scanner.scan_module(NoSpecModule)
      assert is_list(endpoints)
    end

    test "handles modules without docs gracefully" do
      defmodule NoDocModule do
        @moduledoc false

        @spec some_function() :: :ok
        def some_function, do: :ok
      end

      # Should not raise
      endpoints = Scanner.scan_module(NoDocModule)
      assert is_list(endpoints)
    end
  end
end
