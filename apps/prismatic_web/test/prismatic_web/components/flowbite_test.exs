defmodule PrismaticWeb.Components.FlowbiteFacadeTest do
  @moduledoc """
  Comprehensive tests for PrismaticWeb.Components.Flowbite facade module.

  Tests cover:
  - Module compilation and loading
  - layout_classes/0 return value
  - javascript_dependencies/0 return value
  - tailwind_config/0 return value
  - chart_hook_example/0 return value
  - All defdelegate functions existence and arity
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.Flowbite

  describe "module compilation" do
    test "module is loaded and compiled" do
      assert Code.ensure_compiled(Flowbite) == {:module, Flowbite}
    end

    test "module has proper moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(Flowbite)
      assert module_doc != :hidden
      assert module_doc != :none
    end
  end

  describe "layout_classes/0" do
    test "returns string with antialiased class" do
      result = Flowbite.layout_classes()
      assert is_binary(result)
      assert result =~ "antialiased"
    end

    test "returns string with bg-gray-950 class" do
      result = Flowbite.layout_classes()
      assert result =~ "bg-gray-950"
    end
  end

  describe "javascript_dependencies/0" do
    test "returns a list" do
      result = Flowbite.javascript_dependencies()
      assert is_list(result)
    end

    test "includes chart.js" do
      result = Flowbite.javascript_dependencies()
      assert "chart.js" in result
    end

    test "includes flowbite" do
      result = Flowbite.javascript_dependencies()
      assert "flowbite" in result
    end
  end

  describe "tailwind_config/0" do
    test "returns a string with TailwindCSS configuration" do
      result = Flowbite.tailwind_config()
      assert is_binary(result)
      assert result =~ "tailwind.config.js"
      assert result =~ "module.exports"
    end

    test "includes dark mode configuration" do
      result = Flowbite.tailwind_config()
      assert result =~ "darkMode"
    end

    test "includes flowbite plugin" do
      result = Flowbite.tailwind_config()
      assert result =~ "flowbite/plugin"
    end

    test "includes shimmer animation" do
      result = Flowbite.tailwind_config()
      assert result =~ "shimmer"
    end

    test "includes slide-in-right animation" do
      result = Flowbite.tailwind_config()
      assert result =~ "slide-in-right"
    end

    test "includes primary color palette" do
      result = Flowbite.tailwind_config()
      assert result =~ "primary"
      assert result =~ "#6366f1"
    end
  end

  describe "chart_hook_example/0" do
    test "returns a string with JavaScript code" do
      result = Flowbite.chart_hook_example()
      assert is_binary(result)
      assert result =~ "ChartHook"
    end

    test "includes mounted lifecycle" do
      result = Flowbite.chart_hook_example()
      assert result =~ "mounted()"
    end

    test "includes destroyed lifecycle" do
      result = Flowbite.chart_hook_example()
      assert result =~ "destroyed()"
    end

    test "includes chart.js import" do
      result = Flowbite.chart_hook_example()
      assert result =~ "import Chart from"
    end
  end

  describe "delegated component functions" do
    test "advanced_table/1 is exported" do
      assert function_exported?(Flowbite, :advanced_table, 1)
    end

    test "toast_container/1 is exported" do
      assert function_exported?(Flowbite, :toast_container, 1)
    end

    test "toast_item/1 is exported" do
      assert function_exported?(Flowbite, :toast_item, 1)
    end

    test "put_toast/3 is exported" do
      assert function_exported?(Flowbite, :put_toast, 3)
    end

    test "put_toast/4 is exported" do
      assert function_exported?(Flowbite, :put_toast, 4)
    end

    test "dismiss_toast/2 is exported" do
      assert function_exported?(Flowbite, :dismiss_toast, 2)
    end

    test "clear_toasts/1 is exported" do
      assert function_exported?(Flowbite, :clear_toasts, 1)
    end

    test "drawer/1 is exported" do
      assert function_exported?(Flowbite, :drawer, 1)
    end

    test "modal/1 is exported" do
      assert function_exported?(Flowbite, :modal, 1)
    end

    test "confirmation_modal/1 is exported" do
      assert function_exported?(Flowbite, :confirmation_modal, 1)
    end

    test "loading_overlay/1 is exported" do
      assert function_exported?(Flowbite, :loading_overlay, 1)
    end

    test "table_skeleton/1 is exported" do
      assert function_exported?(Flowbite, :table_skeleton, 1)
    end

    test "card_skeleton/1 is exported" do
      assert function_exported?(Flowbite, :card_skeleton, 1)
    end

    test "chart_skeleton/1 is exported" do
      assert function_exported?(Flowbite, :chart_skeleton, 1)
    end

    test "list_skeleton/1 is exported" do
      assert function_exported?(Flowbite, :list_skeleton, 1)
    end

    test "connection_status/1 is exported" do
      assert function_exported?(Flowbite, :connection_status, 1)
    end

    test "spinner/1 is exported" do
      assert function_exported?(Flowbite, :spinner, 1)
    end

    test "shimmer/1 is exported" do
      assert function_exported?(Flowbite, :shimmer, 1)
    end

    test "status_badge/1 is exported" do
      assert function_exported?(Flowbite, :status_badge, 1)
    end

    test "chart_container/1 is exported" do
      assert function_exported?(Flowbite, :chart_container, 1)
    end
  end

  describe "delegate targets exist" do
    test "AdvancedTable module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.AdvancedTable)
    end

    test "ToastNotification module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.ToastNotification)
    end

    test "ModalDrawer module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.ModalDrawer)
    end

    test "LoadingSkeleton module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.LoadingSkeleton)
    end

    test "StatusBadge module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.StatusBadge)
    end

    test "ChartContainer module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.Flowbite.ChartContainer)
    end
  end
end
