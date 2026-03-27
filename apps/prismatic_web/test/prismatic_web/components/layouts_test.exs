defmodule PrismaticWeb.LayoutsTest do
  @moduledoc """
  Tests for sidebar navigation helpers in PrismaticWeb.Layouts.

  Covers all sidebar CSS class computation functions with 100% coverage
  of active/inactive states, page atoms, and URI prefix matching.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Layouts

  # ---------------------------------------------------------------------------
  # sidebar_link_classes/3
  # ---------------------------------------------------------------------------

  describe "sidebar_link_classes/3" do
    test "returns active classes when current_page matches" do
      assigns = %{current_page: :dashboard}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [:dashboard])

      assert result =~ "text-white"
      assert result =~ "bg-indigo-600/20"
      assert result =~ "font-medium"
    end

    test "returns inactive classes when current_page does not match" do
      assigns = %{current_page: :settings}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [:dashboard])

      assert result =~ "text-gray-400"
      assert result =~ "hover:text-white"
      assert result =~ "hover:bg-white/8"
    end

    test "matches by URI prefix when current_page is nil" do
      assigns = %{current_page: nil, current_uri: "/dashboard/stats"}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [])

      assert result =~ "text-white"
      assert result =~ "bg-indigo-600/20"
    end

    test "returns inactive when URI does not match prefix" do
      assigns = %{current_page: nil, current_uri: "/settings"}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [])

      assert result =~ "text-gray-400"
    end

    test "returns inactive when current_uri is empty" do
      assigns = %{current_page: nil, current_uri: ""}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [])

      assert result =~ "text-gray-400"
    end

    test "returns inactive when both current_page and current_uri are nil" do
      assigns = %{}
      result = Layouts.sidebar_link_classes(assigns, "/dashboard", [:dashboard])

      assert result =~ "text-gray-400"
    end

    test "matches first atom in page_atoms list" do
      assigns = %{current_page: :dd}
      result = Layouts.sidebar_link_classes(assigns, "/hub/dd", [:dd, :due_diligence])

      assert result =~ "text-white"
    end

    test "matches second atom in page_atoms list" do
      assigns = %{current_page: :due_diligence}
      result = Layouts.sidebar_link_classes(assigns, "/hub/dd", [:dd, :due_diligence])

      assert result =~ "text-white"
    end

    test "always includes base classes" do
      assigns = %{current_page: nil}
      result = Layouts.sidebar_link_classes(assigns, "/x", [])

      assert result =~ "flex items-center"
      assert result =~ "rounded-lg"
      assert result =~ "transition-all"
    end
  end

  # ---------------------------------------------------------------------------
  # sidebar_collapse_button_classes/3
  # ---------------------------------------------------------------------------

  describe "sidebar_collapse_button_classes/3" do
    test "returns active classes when any child route matches by page atom" do
      assigns = %{current_page: :dd_cases}
      result = Layouts.sidebar_collapse_button_classes(assigns, ["/hub/dd"], [:dd, :dd_cases])

      assert result =~ "text-white"
      assert result =~ "bg-indigo-600/20"
    end

    test "returns active classes when URI matches any prefix" do
      assigns = %{current_page: nil, current_uri: "/hub/dd/cases/123"}
      result = Layouts.sidebar_collapse_button_classes(assigns, ["/hub/dd"], [])

      assert result =~ "text-white"
    end

    test "returns inactive when nothing matches" do
      assigns = %{current_page: :settings, current_uri: "/settings"}
      result = Layouts.sidebar_collapse_button_classes(assigns, ["/hub/dd"], [:dd])

      assert result =~ "text-gray-400"
    end

    test "matches any of multiple href prefixes" do
      assigns = %{current_page: nil, current_uri: "/perimeter/assets"}
      result = Layouts.sidebar_collapse_button_classes(assigns, ["/perimeter", "/security"], [])

      assert result =~ "text-white"
    end
  end

  # ---------------------------------------------------------------------------
  # sidebar_submenu_classes/3
  # ---------------------------------------------------------------------------

  describe "sidebar_submenu_classes/3" do
    test "shows submenu (no hidden) when section is active" do
      assigns = %{current_page: :dd}
      result = Layouts.sidebar_submenu_classes(assigns, ["/hub/dd"], [:dd])

      assert result =~ "py-1 space-y-1"
      refute result =~ "hidden"
    end

    test "hides submenu when section is not active" do
      assigns = %{current_page: :settings}
      result = Layouts.sidebar_submenu_classes(assigns, ["/hub/dd"], [:dd])

      assert result =~ "hidden"
      assert result =~ "py-1 space-y-1"
    end
  end

  # ---------------------------------------------------------------------------
  # sidebar_sublink_classes/3
  # ---------------------------------------------------------------------------

  describe "sidebar_sublink_classes/3" do
    test "returns active sublink classes when page matches" do
      assigns = %{current_page: :dd_cases}
      result = Layouts.sidebar_sublink_classes(assigns, "/hub/dd/cases", [:dd_cases])

      assert result =~ "text-white"
      assert result =~ "bg-white/10"
    end

    test "returns inactive sublink classes when page does not match" do
      assigns = %{current_page: :dd}
      result = Layouts.sidebar_sublink_classes(assigns, "/hub/dd/cases", [:dd_cases])

      assert result =~ "text-gray-400"
      assert result =~ "hover:text-white"
    end

    test "matches by URI prefix for sublinks" do
      assigns = %{current_page: nil, current_uri: "/hub/dd/cases/123"}
      result = Layouts.sidebar_sublink_classes(assigns, "/hub/dd/cases", [])

      assert result =~ "text-white"
    end

    test "includes sublink base classes" do
      assigns = %{current_page: nil}
      result = Layouts.sidebar_sublink_classes(assigns, "/x", [])

      assert result =~ "pl-11"
      assert result =~ "text-sm"
    end
  end

  # ---------------------------------------------------------------------------
  # dev_routes?/0
  # ---------------------------------------------------------------------------

  describe "dev_routes?/0" do
    test "returns a boolean value" do
      result = Layouts.dev_routes?()
      assert is_boolean(result)
    end
  end
end
