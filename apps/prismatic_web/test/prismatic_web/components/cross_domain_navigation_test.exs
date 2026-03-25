defmodule PrismaticWeb.Components.CrossDomainNavigationTest do
  @moduledoc """
  Tests for the CrossDomainNavigation component.

  Ensures proper rendering, navigation links, contextual suggestions,
  and cross-system integration functionality.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.CrossDomainNavigation

  describe "cross_domain_sidebar/1" do
    test "renders sidebar with all navigation sections" do
      assigns = %{
        current_page: :dashboard,
        current_path: "/dashboard",
        user_context: %{},
        show_suggestions: true
      }

      html = render_component(&cross_domain_sidebar/1, assigns)

      # Check main structure
      assert html =~ "Platform Navigator"
      assert html =~ "Intelligent cross-system navigation"
      assert html =~ "Current: System Dashboard"
      assert html =~ "/dashboard"

      # Check navigation sections
      assert html =~ "Core Systems"
      assert html =~ "Intelligence Operations"
      assert html =~ "Agent Systems"
      assert html =~ "Development Tools"
      assert html =~ "Enterprise Intelligence"

      # Check specific links
      assert html =~ "Dashboard"
      assert html =~ "System Health"
      assert html =~ "OSINT Hub"
      assert html =~ "Agent Registry"
      assert html =~ "Investigations"
    end

    test "highlights current page correctly" do
      assigns = %{
        current_page: :osint,
        current_path: "/osint",
        user_context: %{},
        show_suggestions: false
      }

      html = render_component(&cross_domain_sidebar/1, assigns)

      # Should highlight OSINT page
      assert html =~ "bg-blue-100"
      assert html =~ "Current: OSINT Hub"
    end

    test "shows contextual suggestions when enabled" do
      assigns = %{
        current_page: :dashboard,
        current_path: "/dashboard",
        user_context: %{},
        show_suggestions: true
      }

      html = render_component(&cross_domain_sidebar/1, assigns)

      assert html =~ "Suggested Actions"
      assert html =~ "Check System Health"
      assert html =~ "View Analytics"
      assert html =~ "Manage Adapters"
    end

    test "hides suggestions when disabled" do
      assigns = %{
        current_page: :dashboard,
        current_path: "/dashboard",
        user_context: %{},
        show_suggestions: false
      }

      html = render_component(&cross_domain_sidebar/1, assigns)

      refute html =~ "Suggested Actions"
    end
  end

  describe "cross_domain_fab/1" do
    test "renders floating action button" do
      assigns = %{current_page: :dashboard}

      html = render_component(&cross_domain_fab/1, assigns)

      assert html =~ "fixed bottom-6 right-6"
      assert html =~ "Open Platform Navigator"
      assert html =~ "hero-squares-2x2"
    end

    test "includes quick action buttons" do
      assigns = %{current_page: :dashboard}

      html = render_component(&cross_domain_fab/1, assigns)

      assert html =~ "Quick Analysis"
      assert html =~ "Agents"
      assert html =~ "Dashboard"
      assert html =~ "/osint/analyze"
      assert html =~ "/hub/agents"
    end
  end

  describe "cross_system_metrics/1" do
    test "renders system overview metrics" do
      assigns = %{
        current_page: :dashboard,
        metrics: %{
          active_adapters: 5,
          active_agents: 12,
          osint_reports: 34,
          investigations: 8
        }
      }

      html = render_component(&cross_system_metrics/1, assigns)

      assert html =~ "System Overview"
      # active_adapters
      assert html =~ "5"
      # active_agents
      assert html =~ "12"
      # osint_reports
      assert html =~ "34"
      # investigations
      assert html =~ "8"
      assert html =~ "Adapters"
      assert html =~ "Agents"
      assert html =~ "Reports"
      assert html =~ "Cases"
    end

    test "handles missing metrics gracefully" do
      assigns = %{
        current_page: :dashboard,
        metrics: %{}
      }

      html = render_component(&cross_system_metrics/1, assigns)

      assert html =~ "System Overview"
      # default values
      assert html =~ "0"
    end

    test "includes quick links" do
      assigns = %{
        current_page: :dashboard,
        metrics: %{}
      }

      html = render_component(&cross_system_metrics/1, assigns)

      assert html =~ "/dashboard"
      assert html =~ "/osint"
      assert html =~ "/hub/agents"
      assert html =~ "/investigations"
    end
  end

  describe "enhanced_breadcrumb/1" do
    test "renders breadcrumb with home link" do
      assigns = %{
        current_page: :osint,
        current_path: "/osint/analyze/email",
        page_title: "Email Analysis",
        show_cross_links: true
      }

      html = render_component(&enhanced_breadcrumb/1, assigns)

      assert html =~ "hero-home"
      assert html =~ "hero-chevron-right"
      assert html =~ "Email Analysis"
    end

    test "builds correct breadcrumb path" do
      assigns = %{
        current_page: :osint,
        current_path: "/osint/analyze/email",
        page_title: "Email Analysis",
        show_cross_links: false
      }

      html = render_component(&enhanced_breadcrumb/1, assigns)

      assert html =~ "OSINT"
      assert html =~ "Analyze"
      assert html =~ "Email Analysis"
    end

    test "shows cross-system links when enabled" do
      assigns = %{current_page: :osint}

      html = render_component(&cross_system_quick_links/1, assigns)

      assert html =~ "Investigate"
      assert html =~ "Agents"
      assert html =~ "/investigations"
      assert html =~ "/hub/agents"
    end
  end
end
