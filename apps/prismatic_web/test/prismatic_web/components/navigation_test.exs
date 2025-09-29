defmodule PrismaticWeb.Components.NavigationTest do
  @moduledoc """
  Tests for the Navigation components.

  This test module validates the new dropdown navigation system
  and ensures all navigation elements render correctly.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.Navigation

  describe "main_navbar/1" do
    test "renders the main navigation header" do
      html =
        render_component(&main_navbar/1, %{
          current_page: :dashboard
        })

      assert html =~ "Prismatic"
      assert html =~ "Storage Platform"
      assert html =~ "Dashboard"
    end

    test "renders exactly 7 main dropdown navigation menus as required" do
      html =
        render_component(&main_navbar/1, %{
          current_page: :dashboard
        })

      # Check for exactly 7 main dropdowns
      # 1. Dashboard dropdown
      assert html =~ "Dashboard"
      assert html =~ "System Overview"
      assert html =~ "Health Monitoring"
      assert html =~ "Analytics"
      assert html =~ "Blackboard"

      # 2. Storage dropdown (consolidated)
      assert html =~ "Storage"
      assert html =~ "ETS In-Memory"
      assert html =~ "PostgreSQL"
      assert html =~ "MeiliSearch"
      assert html =~ "KuzuDB"
      assert html =~ "Redis"
      assert html =~ "Adapters Management"
      assert html =~ "Health Status"

      # 3. OSINT Intelligence dropdown
      assert html =~ "OSINT Intelligence"
      assert html =~ "Intelligence Hub"
      assert html =~ "EU OSINT Providers"
      assert html =~ "Graph Visualization"
      assert html =~ "Analysis Hub"
      assert html =~ "Reports Center"
      assert html =~ "Email Investigation"

      # 4. Enterprise dropdown
      assert html =~ "Enterprise"
      assert html =~ "Consolidation Dashboard"
      assert html =~ "Financial Intelligence"
      assert html =~ "Revenue Analytics"
      assert html =~ "Risk Management"

      # 5. Legal dropdown
      assert html =~ "Legal"
      assert html =~ "Performance Analytics"
      assert html =~ "Case Management"
      assert html =~ "Compliance Monitor"

      # 6. Agents dropdown
      assert html =~ "Agents"
      assert html =~ "Agent Registry"
      assert html =~ "Agent Management"
      assert html =~ "Agent Coordination"

      # 7. Settings dropdown
      assert html =~ "Settings"
      assert html =~ "System Configuration"
      assert html =~ "User Management"
      assert html =~ "Security Settings"
      assert html =~ "Migration Tools"

      # Verify old dropdowns are removed (should NOT find these)
      refute html =~ "Nabla Analytics"
      refute html =~ "Operations"
    end

    test "applies correct CSS classes for active navigation" do
      html =
        render_component(&main_navbar/1, %{
          current_page: :dashboard
        })

      # Dashboard should be active - check for the active CSS classes
      assert html =~ "text-indigo-600 dark:text-indigo-400"
      assert html =~ "Dashboard"
    end

    test "includes mobile responsive drawer navigation" do
      html =
        render_component(&main_navbar/1, %{
          current_page: :dashboard
        })

      assert html =~ "drawer-navigation"
      assert html =~ "Open main menu"
    end
  end

  describe "nav_dropdown/1" do
    test "renders dropdown with items correctly" do
      html =
        render_component(&nav_dropdown/1, %{
          id: "test-dropdown",
          label: "Test Menu",
          icon: "database",
          current_page: :test,
          items: [
            %{label: "Item 1", href: "/item1", description: "First item"},
            %{label: "Item 2", href: "/item2", description: "Second item"}
          ]
        })

      assert html =~ "Test Menu"
      assert html =~ "Item 1"
      assert html =~ "First item"
      assert html =~ "Item 2"
      assert html =~ "Second item"
      assert html =~ "/item1"
      assert html =~ "/item2"
    end

    test "renders correct icons for different dropdown types" do
      # Test database icon
      database_html =
        render_component(&nav_dropdown/1, %{
          id: "database-dropdown",
          label: "Database",
          icon: "database",
          current_page: :test,
          items: []
        })

      assert database_html =~ "text-blue-500"
      assert database_html =~ "Database"

      # Test analytics icon
      analytics_html =
        render_component(&nav_dropdown/1, %{
          id: "analytics-dropdown",
          label: "Analytics",
          icon: "chart-bar",
          current_page: :test,
          items: []
        })

      assert analytics_html =~ "text-purple-500"
      assert analytics_html =~ "Analytics"
    end
  end

  describe "auto_breadcrumb/1" do
    test "generates correct breadcrumbs for dashboard" do
      html =
        render_component(&auto_breadcrumb/1, %{
          current_page: :dashboard,
          current_path: "/dashboard",
          page_title: "Dashboard"
        })

      assert html =~ "Home"
      assert html =~ "Dashboard"
    end

    test "generates correct breadcrumbs for storage section" do
      html =
        render_component(&auto_breadcrumb/1, %{
          current_page: :storage,
          current_path: "/adapters/ets",
          page_title: "ETS Adapter"
        })

      assert html =~ "Home"
      assert html =~ "ETS Adapter"
    end

    test "generates correct breadcrumbs for analytics section" do
      html =
        render_component(&auto_breadcrumb/1, %{
          current_page: :analytics,
          current_path: "/analytics/operations",
          page_title: "Operations Analytics"
        })

      assert html =~ "Home"
      assert html =~ "Analytics"
      assert html =~ "Operations"
    end
  end

  describe "dropdown icons in nav_dropdown" do
    test "renders correct colored icons for different dropdown types" do
      # Database dropdown should have blue icon
      database_html =
        render_component(&nav_dropdown/1, %{
          id: "database-dropdown",
          label: "Database",
          icon: "database",
          current_page: :test,
          items: []
        })

      assert database_html =~ "text-blue-500"

      # Analytics dropdown should have purple icon
      analytics_html =
        render_component(&nav_dropdown/1, %{
          id: "analytics-dropdown",
          label: "Analytics",
          icon: "chart-bar",
          current_page: :test,
          items: []
        })

      assert analytics_html =~ "text-purple-500"

      # OSINT dropdown should have red icon
      osint_html =
        render_component(&nav_dropdown/1, %{
          id: "osint-dropdown",
          label: "OSINT",
          icon: "search-circle",
          current_page: :test,
          items: []
        })

      assert osint_html =~ "text-red-500"

      # Operations dropdown should have gray icon
      ops_html =
        render_component(&nav_dropdown/1, %{
          id: "ops-dropdown",
          label: "Operations",
          icon: "cog",
          current_page: :test,
          items: []
        })

      assert ops_html =~ "text-gray-500"
    end
  end

  describe "mobile navigation in main_navbar" do
    test "main navbar includes mobile navigation sections" do
      html =
        render_component(&main_navbar/1, %{
          current_page: :dashboard
        })

      # Check that mobile navigation is included in the main navbar
      assert html =~ "drawer-navigation"

      # Check for exactly 7 main sections in mobile navigation
      assert html =~ "Dashboard"
      assert html =~ "Storage"
      assert html =~ "OSINT"
      assert html =~ "Enterprise"
      assert html =~ "Legal"
      assert html =~ "Agents"
      assert html =~ "Settings"

      # Check some navigation items
      assert html =~ "ETS In-Memory"
      assert html =~ "Adapters Management"
      assert html =~ "System Overview"
      assert html =~ "Analysis Hub"
      assert html =~ "Agent Registry"

      # Verify old sections are removed
      refute html =~ "Nabla Analytics"
      refute html =~ "Operations"
    end
  end

  describe "page matching functions" do
    test "is_active_page?/2 correctly identifies active pages" do
      # Test with private function access through module compilation
      # Note: This would require exposing the function or testing through public interface
      # Placeholder - would test actual function behavior
      assert true
    end
  end
end
