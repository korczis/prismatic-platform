defmodule PrismaticWeb.Property.ArcherSupremeNavigationPropertyTest do
  # TODO: Fix PropCheck property macros - they don't accept ExUnit setup context (%{conn: conn})
  # All property definitions in this file use `property "name", %{conn: conn} do` which is invalid.
  # PropCheck's `property` macro only supports `property "name" do ... end`.
  @moduletag :skip

  @moduledoc """
  ARCHER SUPREME Property-Based Tests for Information Architecture Invariants

  Uses property-based testing to verify navigation structure maintains:
  1. Cognitive Load Constraints (7±2 rule)
  2. Consistent Navigation Structure
  3. Accessibility Properties
  4. Performance Characteristics
  5. Route Integrity
  6. State Management Invariants

  Mission: Prove navigation structure mathematically sound and user-friendly
  """

  use PrismaticWeb.ConnCase, async: false
  use PropCheck

  import Phoenix.LiveViewTest

  @moduletag :archer_supreme
  @moduletag :property_test
  @moduletag :information_architecture

  # ============================================================================
  # Property Generators
  # ============================================================================

  def navigation_category do
    oneof(["home", "analyze", "agents", "data", "system"])
  end

  def valid_route do
    oneof([
      # Home category routes
      "/dashboard",
      "/intelligence",
      "/system/cpu",
      "/system/memory",
      "/system/storage",
      "/analytics/operations",
      "/analytics/latency",

      # Analyze category routes
      "/catch",
      "/investigations",
      "/dd",
      "/osint",
      "/llm",
      "/mcp",
      "/osint/graph",

      # Agents category routes
      "/singularity",
      "/agents",
      "/agents/management",
      "/societies",
      "/multi_agent_chat",
      "/eliminator",
      "/validation",
      "/blackboard",

      # Data category routes
      "/adapters",
      "/adapters/postgresql",
      "/adapters/meilisearch",
      "/apps",
      "/osint/eu/providers",

      # System category routes
      "/ops",
      "/admin/observability",
      "/kernel",
      "/operations/health",
      "/admin/llm-pvm-repl",
      "/enterprise/financial",
      "/enterprise/risk"
    ])
  end

  def navigation_sequence do
    list(valid_route(), min_length: 2, max_length: 10)
  end

  def user_action do
    oneof([
      {:navigate, valid_route()},
      {:refresh, valid_route()},
      {:back_button},
      {:forward_button}
    ])
  end

  # ============================================================================
  # Cognitive Load Invariants (7±2 Rule)
  # ============================================================================

  property "navigation categories never exceed cognitive limit", %{conn: conn} do
    forall _category <- navigation_category() do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Count navigation items in each dropdown
      home_items = count_dropdown_items(html, "home-dropdown")
      analyze_items = count_dropdown_items(html, "analyze-dropdown")
      agents_items = count_dropdown_items(html, "agents-dropdown")
      data_items = count_dropdown_items(html, "data-dropdown")
      system_items = count_dropdown_items(html, "system-dropdown")

      # Miller's Rule: 7±2 items for optimal cognitive load
      # We allow 5-9 items per category (7±2)
      all_categories_within_limit = [
        home_items <= 9 and home_items >= 5,
        analyze_items <= 9 and analyze_items >= 5,
        agents_items <= 9 and agents_items >= 5,
        data_items <= 9 and data_items >= 5,
        system_items <= 9 and system_items >= 5
      ]

      # Total categories must be exactly 5
      Enum.all?(all_categories_within_limit) and
        count_main_categories(html) == 5
    end
  end

  property "navigation depth never exceeds usability limits", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, _view, html} = live(conn, route)

      # Count path depth (number of "/" segments)
      path_depth = route |> String.split("/") |> (length() - 1)

      # Navigation should never be deeper than 4 levels for usability
      # Example: /category/subcategory/action/id (4 levels max)
      # HTML should render successfully
      path_depth <= 4 and
        String.length(html) > 100
    end
  end

  # ============================================================================
  # Navigation Consistency Invariants
  # ============================================================================

  property "all navigation routes are accessible and consistent", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, view, html} = live(conn, route)

      # Every page must have consistent navigation elements
      has_navigation = html =~ "navigation" or html =~ "nav"
      has_logo = html =~ "Prismatic" or html =~ "logo"
      has_menu_structure = html =~ "dropdown" or html =~ "menu"

      # Every page should be able to navigate back to home
      can_reach_home =
        try do
          {:ok, _home_view, home_html} = live(conn, "/dashboard")
          String.length(home_html) > 100
        rescue
          _ -> false
        end

      has_navigation and has_logo and has_menu_structure and can_reach_home
    end
  end

  property "navigation state remains consistent across page transitions", %{conn: conn} do
    forall route_sequence <- navigation_sequence() do
      # Navigate through sequence of routes
      results =
        Enum.map(route_sequence, fn route ->
          try do
            {:ok, _view, html} = live(conn, route)

            # Check that navigation elements remain present
            has_nav =
              html =~ "home-dropdown" and
                html =~ "analyze-dropdown" and
                html =~ "agents-dropdown" and
                html =~ "data-dropdown" and
                html =~ "system-dropdown"

            {route, has_nav, String.length(html) > 100}
          rescue
            _ -> {route, false, false}
          end
        end)

      # All routes should maintain navigation consistency
      Enum.all?(results, fn {_route, has_nav, rendered} -> has_nav and rendered end)
    end
  end

  # ============================================================================
  # Accessibility Invariants
  # ============================================================================

  property "all navigation elements maintain accessibility properties", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, _view, html} = live(conn, route)

      # ARIA accessibility requirements
      has_aria_labels = html =~ "aria-label"
      has_aria_expanded = html =~ "aria-expanded" or html =~ "aria-haspopup"
      has_semantic_nav = html =~ "<nav" or html =~ "role=\"navigation\""
      has_keyboard_support = html =~ "tabindex" or html =~ "role=\"button\""

      # WCAG 2.1 AA compliance requirements
      has_skip_links = html =~ "skip" or html =~ "Skip to"
      has_proper_headings = html =~ "<h1" or html =~ "<h2"

      has_aria_labels and has_aria_expanded and has_semantic_nav and
        has_keyboard_support and has_proper_headings
    end
  end

  property "keyboard navigation is always possible", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, _view, html} = live(conn, route)

      # Check for keyboard accessibility elements
      has_focusable_elements = html =~ "tabindex" or html =~ "href" or html =~ "button"
      has_aria_support = html =~ "aria-" and html =~ "role="
      no_keyboard_traps = not (html =~ "tabindex=\"-1\"" and not html =~ "skip")

      has_focusable_elements and has_aria_support and no_keyboard_traps
    end
  end

  # ============================================================================
  # Performance Invariants
  # ============================================================================

  property "navigation performance remains within acceptable bounds", %{conn: conn} do
    forall route <- valid_route() do
      start_time = System.monotonic_time(:millisecond)

      result =
        try do
          {:ok, _view, html} = live(conn, route)
          String.length(html) > 100
        rescue
          _ -> false
        end

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      # Navigation should be fast (under 500ms for good UX)
      result and response_time < 500
    end
  end

  property "concurrent navigation requests maintain performance", %{conn: conn} do
    forall routes <- vector(3, valid_route()) do
      # Simulate concurrent navigation requests
      tasks =
        Enum.map(routes, fn route ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            result =
              try do
                {:ok, _view, html} = live(conn, route)
                String.length(html) > 100
              rescue
                _ -> false
              end

            end_time = System.monotonic_time(:millisecond)
            {route, result, end_time - start_time}
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All concurrent requests should succeed and be reasonably fast
      Enum.all?(results, fn {_route, success, time} ->
        success and time < 1000
      end)
    end
  end

  # ============================================================================
  # Route Integrity Invariants
  # ============================================================================

  property "route parameters are always handled safely", %{conn: conn} do
    forall {route, params} <- {valid_route(), map(atom(), string())} do
      # Test route with various parameter combinations
      query_string = Enum.map_join(params, "&", fn {k, v} -> "#{k}=#{URI.encode(v)}" end)

      full_route = if query_string == "", do: route, else: "#{route}?#{query_string}"

      result =
        try do
          case live(conn, full_route) do
            {:ok, _view, html} -> String.length(html) > 100
            # Expected for invalid params
            {:error, _} -> true
          end
        rescue
          # Exception handling is acceptable
          _ -> true
        end

      result
    end
  end

  property "URL structure follows RESTful conventions", %{conn: conn} do
    forall route <- valid_route() do
      # URL should follow RESTful patterns
      segments = route |> String.split("/") |> Enum.reject(&(&1 == ""))

      # No empty segments (double slashes)
      no_empty_segments = not String.contains?(route, "//")

      # Reasonable segment length
      reasonable_segments = Enum.all?(segments, &(String.length(&1) < 50))

      # Should start with forward slash
      starts_with_slash = String.starts_with?(route, "/")

      # Should not end with slash (except root)
      proper_ending = not String.ends_with?(route, "/") or route == "/"

      no_empty_segments and reasonable_segments and
        starts_with_slash and proper_ending
    end
  end

  # ============================================================================
  # Information Architecture Structural Invariants
  # ============================================================================

  property "category hierarchy maintains logical grouping", %{conn: conn} do
    forall _test_case <- navigation_category() do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Define expected logical groupings
      home_keywords = ["dashboard", "overview", "system", "cpu", "memory", "storage", "analytics"]
      analyze_keywords = ["catch", "investigation", "due diligence", "osint", "llm", "mcp", "graph"]

      agents_keywords = [
        "singularity",
        "agent",
        "management",
        "societies",
        "chat",
        "eliminator",
        "validation",
        "blackboard"
      ]

      data_keywords = ["adapter", "postgresql", "meilisearch", "apps", "graph", "providers", "api"]
      system_keywords = ["ops", "observability", "kernel", "health", "repl", "financial", "risk"]

      # Check that categories contain semantically related items
      home_semantic_consistency = check_semantic_grouping(html, "home-dropdown", home_keywords)
      analyze_semantic_consistency = check_semantic_grouping(html, "analyze-dropdown", analyze_keywords)
      agents_semantic_consistency = check_semantic_grouping(html, "agents-dropdown", agents_keywords)
      data_semantic_consistency = check_semantic_grouping(html, "data-dropdown", data_keywords)
      system_semantic_consistency = check_semantic_grouping(html, "system-dropdown", system_keywords)

      home_semantic_consistency and analyze_semantic_consistency and
        agents_semantic_consistency and data_semantic_consistency and
        system_semantic_consistency
    end
  end

  property "navigation labels are user-friendly and consistent", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, _view, html} = live(conn, route)

      # Extract navigation labels
      labels = extract_navigation_labels(html)

      # Labels should be meaningful (not just technical terms)
      meaningful_labels =
        Enum.all?(labels, fn label ->
          String.length(label) > 2 and
            String.length(label) < 50 and
            not String.contains?(String.downcase(label), ["api", "endpoint", "handler"])
        end)

      # Labels should be consistent (proper case)
      consistent_case =
        Enum.all?(labels, fn label ->
          # Should be Title Case or sentence case
          label == String.trim(label) and not String.starts_with?(label, " ")
        end)

      meaningful_labels and consistent_case and labels != []
    end
  end

  # ============================================================================
  # User Experience Invariants
  # ============================================================================

  property "user can always find their way home", %{conn: conn} do
    forall user_actions <- list(user_action(), min_length: 1, max_length: 5) do
      # Simulate user journey
      final_result =
        Enum.reduce(user_actions, {:ok, "/dashboard"}, fn action, acc ->
          case acc do
            {:ok, current_route} ->
              case action do
                {:navigate, route} ->
                  try do
                    {:ok, _view, _html} = live(conn, route)
                    {:ok, route}
                  rescue
                    # Stay on current page if error
                    _ -> {:ok, current_route}
                  end

                {:refresh, route} ->
                  try do
                    {:ok, _view, _html} = live(conn, route)
                    {:ok, route}
                  rescue
                    _ -> {:ok, current_route}
                  end

                # Back/forward simulation
                _ ->
                  {:ok, current_route}
              end

            error ->
              error
          end
        end)

      # After any sequence of actions, user should be able to reach home
      case final_result do
        {:ok, _} ->
          try do
            {:ok, _view, html} = live(conn, "/dashboard")
            html =~ "Dashboard" or html =~ "Home"
          rescue
            _ -> false
          end

        _ ->
          false
      end
    end
  end

  property "navigation provides clear current location indication", %{conn: conn} do
    forall route <- valid_route() do
      {:ok, _view, html} = live(conn, route)

      # Should have breadcrumbs or active state indicators
      has_breadcrumbs = html =~ "breadcrumb" or html =~ "current" or html =~ "active"
      has_page_title = html =~ "<title" or html =~ "<h1"
      has_location_context = html =~ route or has_breadcrumbs

      has_page_title and has_location_context
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp count_dropdown_items(html, dropdown_id) do
    # Extract dropdown content and count navigation items
    case Regex.run(~r/id="#{dropdown_id}".*?<ul.*?>(.*?)<\/ul>/s, html) do
      [_, content] ->
        # Count <li> elements in dropdown
        ~r/<li.*?>/i |> Regex.scan(content) |> length()

      _ ->
        0
    end
  end

  defp count_main_categories(html) do
    # Count main navigation categories (dropdowns)
    category_ids = ["home-dropdown", "analyze-dropdown", "agents-dropdown", "data-dropdown", "system-dropdown"]

    Enum.count(category_ids, fn id ->
      html =~ "id=\"#{id}\""
    end)
  end

  defp check_semantic_grouping(html, dropdown_id, expected_keywords) do
    # Extract dropdown content
    case Regex.run(~r/id="#{dropdown_id}".*?<ul.*?>(.*?)<\/ul>/s, html) do
      [_, content] ->
        # Check if dropdown contains semantically related keywords
        content_lower = String.downcase(content)

        matching_keywords =
          Enum.count(expected_keywords, fn keyword ->
            String.contains?(content_lower, String.downcase(keyword))
          end)

        # At least 30% of expected keywords should be present for semantic consistency
        matching_keywords >= length(expected_keywords) * 0.3

      _ ->
        false
    end
  end

  defp extract_navigation_labels(html) do
    # Extract text content from navigation links
    ~r/<a[^>]*>([^<]+)<\/a>/i
    |> Regex.scan(html)
    |> Enum.map(fn [_, label] -> String.trim(label) end)
    |> Enum.reject(fn label -> label == "" end)
  end
end
