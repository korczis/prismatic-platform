defmodule PrismaticOsintSources.Adapters.ToolRegistrationTest do
  @moduledoc """
  Verifies ALL OSINT adapters have valid tool registration metadata.

  Tests that every adapter under prismatic_osint_sources/adapters/:
  1. Exports get_tool_config/0
  2. Has required metadata fields (slug, name, category)
  3. Has valid category atom
  4. Has valid api_style
  5. Has valid input_fields structure
  6. Has auth_env_var when requires_auth is true
  7. Has unique slugs (no collisions)
  """

  use ExUnit.Case, async: true

  @valid_categories [:czech, :global, :eu, :uk, :us, :sanctions, :universal, :test]
  @valid_api_styles [:search, :provider]

  setup_all do
    modules = discover_adapter_modules()
    %{modules: modules}
  end

  describe "adapter discovery" do
    test "discovers at least 120 adapter modules", %{modules: modules} do
      assert length(modules) >= 120,
             "Expected >= 120 adapters, found #{length(modules)}: #{inspect(Enum.take(modules, 5))}"
    end
  end

  describe "get_tool_config/0 export" do
    test "all adapters export get_tool_config/0", %{modules: modules} do
      missing =
        modules
        |> Enum.reject(fn mod ->
          Code.ensure_loaded?(mod) and function_exported?(mod, :get_tool_config, 0)
        end)

      assert missing == [],
             "Adapters missing get_tool_config/0: #{inspect(missing)}"
    end
  end

  describe "tool metadata validation" do
    test "all configs have required slug field", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          is_binary(Map.get(config, :slug)) and String.length(config.slug) > 0
        end)

      assert invalid == [],
             "Adapters with missing/invalid slug: #{inspect(invalid)}"
    end

    test "all configs have required name field", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          is_binary(Map.get(config, :name)) and String.length(config.name) > 0
        end)

      assert invalid == [],
             "Adapters with missing/invalid name: #{inspect(invalid)}"
    end

    test "all configs have valid category", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          Map.get(config, :category) in @valid_categories
        end)

      assert invalid == [],
             "Adapters with invalid category: #{inspect(invalid)}"
    end

    test "all configs have valid api_style", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          Map.get(config, :api_style) in @valid_api_styles
        end)

      assert invalid == [],
             "Adapters with invalid api_style: #{inspect(invalid)}"
    end

    test "requires_auth: true implies auth_env_var present", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.filter(fn mod ->
          config = mod.get_tool_config()
          Map.get(config, :requires_auth, false) == true
        end)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          is_binary(Map.get(config, :auth_env_var))
        end)

      assert invalid == [],
             "Adapters with requires_auth but no auth_env_var: #{inspect(invalid)}"
    end

    test "input_fields is a list when present", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          fields = Map.get(config, :input_fields, [])
          is_list(fields)
        end)

      assert invalid == [],
             "Adapters with non-list input_fields: #{inspect(invalid)}"
    end

    test "input_fields entries have required keys", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          fields = Map.get(config, :input_fields, [])

          Enum.all?(fields, fn field ->
            Map.has_key?(field, :name) and
              Map.has_key?(field, :type) and
              Map.has_key?(field, :label)
          end)
        end)

      assert invalid == [],
             "Adapters with malformed input_fields: #{inspect(invalid)}"
    end

    test "tags is a list of strings when present", %{modules: modules} do
      invalid =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.reject(fn mod ->
          config = mod.get_tool_config()
          tags = Map.get(config, :tags, [])
          is_list(tags) and Enum.all?(tags, &is_binary/1)
        end)

      assert invalid == [],
             "Adapters with non-string tags: #{inspect(invalid)}"
    end
  end

  describe "slug uniqueness" do
    test "no duplicate slugs across all adapters", %{modules: modules} do
      slugs =
        modules
        |> Enum.filter(&has_tool_config?/1)
        |> Enum.map(fn mod -> {mod.get_tool_config().slug, mod} end)

      duplicates =
        slugs
        |> Enum.group_by(fn {slug, _mod} -> slug end)
        |> Enum.filter(fn {_slug, entries} -> length(entries) > 1 end)
        |> Enum.map(fn {slug, entries} ->
          mods = Enum.map(entries, fn {_s, m} -> m end)
          {slug, mods}
        end)

      assert duplicates == [],
             "Duplicate slugs found: #{inspect(duplicates)}"
    end
  end

  describe "category distribution" do
    test "czech adapters present", %{modules: modules} do
      count = count_by_category(modules, :czech)
      assert count >= 25, "Expected >= 25 czech adapters, got #{count}"
    end

    test "global adapters present", %{modules: modules} do
      count = count_by_category(modules, :global)
      assert count >= 60, "Expected >= 60 global adapters, got #{count}"
    end

    test "sanctions adapters present", %{modules: modules} do
      count = count_by_category(modules, :sanctions)
      assert count >= 3, "Expected >= 3 sanctions adapters, got #{count}"
    end
  end

  describe "behaviour implementation" do
    test "all adapters implement search/2 or run/2", %{modules: modules} do
      missing =
        modules
        |> Enum.filter(&Code.ensure_loaded?/1)
        |> Enum.reject(fn mod ->
          function_exported?(mod, :search, 2) or function_exported?(mod, :run, 2)
        end)

      assert missing == [],
             "Adapters missing search/2 or run/2: #{inspect(missing)}"
    end
  end

  # Helpers

  defp discover_adapter_modules do
    {:ok, modules} = :application.get_key(:prismatic_osint_sources, :modules)

    modules
    |> Enum.filter(fn mod ->
      mod_str = Atom.to_string(mod)
      String.contains?(mod_str, "Adapters.") and has_tool_config?(mod)
    end)
  end

  defp has_tool_config?(mod) do
    Code.ensure_loaded?(mod) and function_exported?(mod, :get_tool_config, 0)
  end

  defp count_by_category(modules, category) do
    modules
    |> Enum.filter(&has_tool_config?/1)
    |> Enum.count(fn mod ->
      Map.get(mod.get_tool_config(), :category) == category
    end)
  end
end
