defmodule PrismaticPluginKitTest do
  use ExUnit.Case
  doctest PrismaticPluginKit

  alias PrismaticPluginKit

  # Note: These are basic module-level tests
  # Plugin functionality is tested through integration tests
  # with actual plugin implementations

  describe "module functions" do
    test "has proper module documentation" do
      {:docs_v1, _, :elixir, _, %{"en" => module_doc}, _, _} = Code.fetch_docs(PrismaticPluginKit)
      assert is_binary(module_doc)
      assert String.contains?(module_doc, "Plugin Kit")
    end

    test "exposes main API functions" do
      functions = PrismaticPluginKit.__info__(:functions)

      expected_functions = [
        {:register_plugin, 2},
        {:unregister_plugin, 1},
        {:execute_plugin, 3},
        {:list_plugins, 0},
        {:list_plugins, 1},
        {:plugin_status, 1},
        {:set_plugin_enabled, 2},
        {:health_check_plugin, 1}
      ]

      Enum.each(expected_functions, fn func ->
        assert func in functions, "Expected function #{inspect(func)} to be exported"
      end)
    end
  end
end
