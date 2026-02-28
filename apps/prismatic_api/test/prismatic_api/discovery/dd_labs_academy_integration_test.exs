defmodule PrismaticApi.Discovery.DdLabsAcademyIntegrationTest do
  @moduledoc """
  Integration tests verifying that PrismaticDd, PrismaticLabs, and PrismaticAcademy
  are properly discovered by the API auto-discovery scanner.
  """
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.Scanner
  alias PrismaticApi.Discovery.ModuleFilter

  # Ensure all target modules are loaded before tests run
  setup_all do
    Code.ensure_loaded!(PrismaticDd)
    Code.ensure_loaded!(PrismaticLabs)
    Code.ensure_loaded!(PrismaticAcademy)
    :ok
  end

  describe "PrismaticDd discovery" do
    test "PrismaticDd is loaded and available" do
      assert Code.ensure_loaded?(PrismaticDd)
    end

    test "PrismaticDd passes module filter" do
      assert ModuleFilter.allowed?(PrismaticDd)
    end

    test "PrismaticDd is discovered by facade scanner" do
      modules = Scanner.discover_facade_modules()
      assert PrismaticDd in modules
    end

    test "PrismaticDd has discoverable endpoints" do
      endpoints = Scanner.scan_module(PrismaticDd)
      assert length(endpoints) > 0

      # Verify key CRUD endpoints are discovered
      action_names = Enum.map(endpoints, & &1.action_name)
      assert "create_person" in action_names
      assert "create_company" in action_names
      assert "get_entity" in action_names
      assert "list_entities" in action_names
      assert "create_case" in action_names
      assert "get_case" in action_names
    end

    test "PrismaticDd endpoints have correct HTTP methods" do
      endpoints = Scanner.scan_module(PrismaticDd)
      endpoint_map = Map.new(endpoints, &{&1.action_name, &1})

      # Getters should be GET
      if get_entity = endpoint_map["get_entity"] do
        assert get_entity.http_method == :get
      end

      # Creators should be POST
      if create_person = endpoint_map["create_person"] do
        assert create_person.http_method == :post
      end
    end

    test "PrismaticDd endpoints have app_name 'dd'" do
      endpoints = Scanner.scan_module(PrismaticDd)

      Enum.each(endpoints, fn endpoint ->
        assert endpoint.app_name == "dd"
      end)
    end

    test "PrismaticDd entity functions pass function filter" do
      specs = Code.Typespec.fetch_specs(PrismaticDd)

      specs_map =
        case specs do
          {:ok, s} -> Map.new(s, fn {{name, arity}, _} -> {{name, arity}, true} end)
          _ -> %{}
        end

      # Key functions should pass the filter
      assert Map.has_key?(specs_map, {:create_person, 2})
      assert Map.has_key?(specs_map, {:get_entity, 1})
      assert Map.has_key?(specs_map, {:list_entities, 1})
    end
  end

  describe "PrismaticLabs discovery" do
    test "PrismaticLabs is loaded and available" do
      assert Code.ensure_loaded?(PrismaticLabs)
    end

    test "PrismaticLabs passes module filter" do
      assert ModuleFilter.allowed?(PrismaticLabs)
    end

    test "PrismaticLabs is discovered by facade scanner" do
      modules = Scanner.discover_facade_modules()
      assert PrismaticLabs in modules
    end

    test "PrismaticLabs has discoverable endpoints" do
      endpoints = Scanner.scan_module(PrismaticLabs)
      assert length(endpoints) > 0

      action_names = Enum.map(endpoints, & &1.action_name)
      # Labs should expose session management functions
      assert Enum.any?(action_names, &String.contains?(&1, "session"))
    end

    test "PrismaticLabs endpoints have app_name 'labs'" do
      endpoints = Scanner.scan_module(PrismaticLabs)

      Enum.each(endpoints, fn endpoint ->
        assert endpoint.app_name == "labs"
      end)
    end
  end

  describe "PrismaticAcademy discovery" do
    test "PrismaticAcademy is loaded and available" do
      assert Code.ensure_loaded?(PrismaticAcademy)
    end

    test "PrismaticAcademy passes module filter" do
      assert ModuleFilter.allowed?(PrismaticAcademy)
    end

    test "PrismaticAcademy is discovered by facade scanner" do
      modules = Scanner.discover_facade_modules()
      assert PrismaticAcademy in modules
    end

    test "PrismaticAcademy has discoverable endpoints" do
      endpoints = Scanner.scan_module(PrismaticAcademy)
      assert length(endpoints) > 0

      action_names = Enum.map(endpoints, & &1.action_name)
      assert "list_cases" in action_names
      assert "health_check" in action_names
    end

    test "PrismaticAcademy endpoints have app_name 'academy'" do
      endpoints = Scanner.scan_module(PrismaticAcademy)

      Enum.each(endpoints, fn endpoint ->
        assert endpoint.app_name == "academy"
      end)
    end
  end

  describe "cross-app discovery" do
    test "scan_all discovers endpoints from all three apps" do
      all_endpoints = Scanner.scan_all()
      app_names = all_endpoints |> Enum.map(& &1.app_name) |> Enum.uniq()

      assert "dd" in app_names
      assert "labs" in app_names
      assert "academy" in app_names
    end

    test "all discovered endpoints have required fields" do
      all_endpoints = Scanner.scan_all()

      Enum.each(all_endpoints, fn endpoint ->
        assert is_binary(endpoint.app_name)
        assert is_binary(endpoint.action_name)
        assert is_atom(endpoint.module)
        assert is_atom(endpoint.function)
        assert endpoint.http_method in [:get, :post, :put, :delete]
        assert is_integer(endpoint.arity)
      end)
    end

    test "no duplicate endpoints within DD, Labs, or Academy" do
      all_endpoints = Scanner.scan_all()
      target_apps = ["dd", "labs", "academy"]

      target_endpoints =
        Enum.filter(all_endpoints, &(&1.app_name in target_apps))

      keys = Enum.map(target_endpoints, &{&1.app_name, &1.action_name})
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys),
             "Found duplicate endpoints: #{inspect(keys -- unique_keys)}"
    end
  end
end
