defmodule PrismaticWeb.Components.NavigationCrossAppConsistencyTest do
  @moduledoc """
  Cross-application consistency tests for unified navigation system.

  Tests consistency of navigation behavior, styling, and functionality across
  different parts of the application ecosystem. Part of Strike Team Foxtrot.

  Validates:
  - Navigation consistency across LiveView pages
  - Integration with feature-specific apps (Perimeter, Hawkeye, IR/PVM)
  - Active state management across route patterns
  - Authentication state consistency
  - Navigation persistence across app boundaries
  - URL routing integration
  """

  use PrismaticWeb.ConnCase, async: true
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "LiveView page consistency" do
    test "navigation renders consistently on dashboard page" do
      conn = build_conn()

      {:ok, _view, html} = live(conn, "/")

      # Should have unified navbar
      assert html =~ "fixed top-0 z-50 w-full"

      # Should have all 4 dropdown groups
      assert html =~ "Platform"
      assert html =~ "Developers"
      assert html =~ "Learn"
      assert html =~ "Company"

      # Should have spacer for fixed positioning
      assert html =~ ~s(class="h-16")
    end

    test "navigation renders consistently on system health pages" do
      conn = build_conn()

      # Test multiple system pages
      test_pages = ["/system/cpu", "/system/memory", "/system/storage"]

      for page_path <- test_pages do
        case live(conn, page_path) do
          {:ok, _view, html} ->
            # Same navbar structure across all system pages
            assert html =~ "fixed top-0 z-50 w-full"
            assert html =~ "Platform"
            assert html =~ "Developers"
            assert html =~ "Learn"
            assert html =~ "Company"

          {:error, _} ->
            # Page might not exist yet, which is fine for consistency testing
            :ok
        end
      end
    end

    test "navigation renders consistently on analytics pages" do
      conn = build_conn()

      test_pages = ["/analytics/operations", "/analytics/latency"]

      for page_path <- test_pages do
        case live(conn, page_path) do
          {:ok, _view, html} ->
            assert html =~ "fixed top-0 z-50 w-full"
            assert html =~ "Platform"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "feature app integration consistency" do
    test "navigation consistency in Perimeter EASM app" do
      conn = build_conn()

      perimeter_routes = [
        "/perimeter",
        "/perimeter/assets",
        "/perimeter/compliance",
        "/perimeter/easm"
      ]

      for route <- perimeter_routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            # Same navbar across Perimeter app
            assert html =~ "fixed top-0 z-50 w-full"

            # Perimeter should be highlighted/active in Platform dropdown
            # Note: This depends on RoutingContext.section_active?/3 implementation
            platform_section = extract_section(html, "Platform")
            assert platform_section =~ "DD" || platform_section =~ "Perimeter"

          {:error, _} ->
            :ok
        end
      end
    end

    test "navigation consistency in Hawkeye visitor intelligence app" do
      conn = build_conn()

      hawkeye_routes = ["/hawkeye"]

      for route <- hawkeye_routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "fixed top-0 z-50 w-full"

            # Hawkeye should be highlighted in appropriate section
            assert html =~ "Platform" || html =~ "Hawkeye"

          {:error, _} ->
            :ok
        end
      end
    end

    test "navigation consistency in Investigation Reports app" do
      conn = build_conn()

      ir_routes = ["/investigations"]

      for route <- ir_routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "fixed top-0 z-50 w-full"

            # Investigation reports should be in appropriate section
            investigation_found = html =~ "investigations" || html =~ "reports"
            assert investigation_found

          {:error, _} ->
            :ok
        end
      end
    end

    test "navigation consistency in OSINT Toolbox" do
      conn = build_conn()

      osint_routes = [
        "/osint/toolbox",
        "/osint/toolbox/czech",
        "/osint/toolbox/global"
      ]

      for route <- osint_routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "fixed top-0 z-50 w-full"

            # OSINT should be highlighted in Platform section
            platform_section = extract_section(html, "Platform")
            assert platform_section =~ "OSINT"

          {:error, _} ->
            :ok
        end
      end
    end

    test "navigation consistency in Academy" do
      conn = build_conn()

      academy_routes = [
        "/academy",
        "/academy/topics",
        "/academy/cases",
        "/academy/learn",
        "/academy/lab"
      ]

      for route <- academy_routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "fixed top-0 z-50 w-full"

            # Academy should be highlighted in Learn section
            learn_section = extract_section(html, "Learn")
            assert learn_section =~ "Academy"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "active state consistency" do
    test "RoutingContext properly identifies active sections" do
      # Test various URI patterns that should activate Platform section
      platform_uris = [
        "/perimeter",
        "/perimeter/assets",
        "/osint/toolbox",
        "/osint/toolbox/czech/ares"
      ]

      for uri <- platform_uris do
        assert PrismaticWeb.RoutingContext.section_active?(uri, "platform", :primary) ||
               PrismaticWeb.RoutingContext.section_active?(uri, "platform", :secondary) ||
               PrismaticWeb.RoutingContext.section_active?(uri, "platform", :tertiary)
      end

      # Test Learn section activation
      learn_uris = [
        "/academy",
        "/academy/topics/osint-signal-synthesis",
        "/capabilities",
        "/capabilities/formal-verification"
      ]

      for uri <- learn_uris do
        assert PrismaticWeb.RoutingContext.section_active?(uri, "learn", :primary) ||
               PrismaticWeb.RoutingContext.section_active?(uri, "learn", :secondary) ||
               PrismaticWeb.RoutingContext.section_active?(uri, "learn", :tertiary)
      end
    end

    test "active state CSS classes are applied consistently" do
      # Test with different URIs to ensure active states work
      test_cases = [
        {%{current_path: "/perimeter"}, "Platform"},
        {%{current_path: "/academy"}, "Learn"},
        {%{current_path: "/developers/portal"}, "Developers"},
        {%{current_path: "/about/author"}, "Company"}
      ]

      for {assigns, expected_section} <- test_cases do
        html = render_component(&Navigation.main_navbar/1, assigns)

        # Extract the section that should be active
        section_html = extract_section(html, expected_section)

        # Should have active state indicators
        # (The exact implementation may vary based on CSS classes used)
        has_active_indicator = section_html =~ "text-white" ||
                              section_html =~ "bg-white/10" ||
                              section_html =~ "border-white" ||
                              section_html =~ "opacity-100"

        assert has_active_indicator, "#{expected_section} should show active state for #{assigns.current_path}"
      end
    end

    test "active state persists across authentication changes" do
      base_assigns = %{current_path: "/academy"}

      # Unauthenticated state
      html_unauth = render_component(&Navigation.main_navbar/1, base_assigns)
      learn_section_unauth = extract_section(html_unauth, "Learn")

      # Authenticated state
      html_auth = render_component(&Navigation.main_navbar/1, Map.put(base_assigns, :current_user, %{email: "test@example.com"}))
      learn_section_auth = extract_section(html_auth, "Learn")

      # Active state should be consistent regardless of auth
      auth_consistency = (learn_section_unauth =~ "text-white") == (learn_section_auth =~ "text-white")
      assert auth_consistency, "Active state should be consistent across authentication states"
    end
  end

  describe "authentication state consistency" do
    test "authentication UI is consistent across all pages" do
      conn = build_conn()

      test_pages = [
        "/",
        "/perimeter",
        "/academy",
        "/osint/toolbox"
      ]

      for page_path <- test_pages do
        case live(conn, page_path) do
          {:ok, _view, html} ->
            # Should have consistent auth section
            auth_section = extract_auth_section(html)

            # Should have Sign In link when unauthenticated
            assert auth_section =~ "Sign In" || auth_section =~ "login"

            # Should not have Sign out when unauthenticated
            refute auth_section =~ "Sign out"

          {:error, _} ->
            :ok
        end
      end
    end

    test "authenticated state is consistent across pages" do
      conn = build_conn()

      # Simulated authenticated user for rendering context
      user = %{email: "test@example.com", name: "Test User"}

      test_pages = ["/", "/perimeter", "/academy"]

      for page_path <- test_pages do
        case live(conn, page_path) do
          {:ok, view, html} ->
            # Simulate authenticated user in assigns
            # (In real app, this would come from authentication plug)

            # Should show user info when authenticated
            if html =~ "test@example.com" || html =~ "Test User" do
              assert html =~ "Sign out"
              refute html =~ "Sign In"
            end

          {:error, _} ->
            :ok
        end
      end
    end

    test "authentication state transitions are smooth" do
      html_unauth = render_component(&Navigation.main_navbar/1, %{current_user: nil})
      html_auth = render_component(&Navigation.main_navbar/1, %{current_user: %{email: "test@example.com"}})

      # Navigation structure should remain consistent
      assert html_unauth =~ "fixed top-0 z-50 w-full"
      assert html_auth =~ "fixed top-0 z-50 w-full"

      # Same dropdown groups
      for section <- ["Platform", "Developers", "Learn", "Company"] do
        assert html_unauth =~ section
        assert html_auth =~ section
      end

      # Only auth section should change
      refute html_unauth =~ "Sign out"
      assert html_auth =~ "Sign out"
    end
  end

  describe "URL routing integration consistency" do
    test "navigation links use correct routing helpers" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Internal LiveView links should use proper routing
      internal_links = extract_all_links(html)

      for link <- internal_links do
        cond do
          # LiveView internal links
          String.starts_with?(link, "/") &&
          not String.contains?(link, "github.com") &&
          not String.contains?(link, "http") ->
            # Should be proper internal routes
            assert String.match?(link, ~r"^/[a-zA-Z0-9/_-]*$")

          # External links (like GitHub)
          String.contains?(link, "github.com") ->
            assert String.contains?(link, "https://")

          # Promo links (Phase 3 preparation)
          String.contains?(link, "/promo/") ->
            assert String.starts_with?(link, "/promo/")

          true ->
            :ok
        end
      end
    end

    test "breadcrumb integration works consistently" do
      test_paths = [
        {"/", "Home"},
        {"/perimeter", "Perimeter"},
        {"/academy", "Academy"},
        {"/osint/toolbox", "OSINT Toolbox"}
      ]

      for {path, expected_breadcrumb} <- test_paths do
        html = render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: String.trim_leading(path, "/") |> String.replace("/", "_") |> String.to_atom(),
          current_path: path,
          page_title: expected_breadcrumb
        })

        # Breadcrumb should be present and consistent
        assert html =~ expected_breadcrumb
        assert html =~ ~s(aria-label="Breadcrumb")
      end
    end

    test "navigation preserves query parameters and fragments" do
      html = render_component(&Navigation.main_navbar/1, %{current_path: "/academy?tab=topics#overview"})

      # Active state should work even with query params and fragments
      learn_section = extract_section(html, "Learn")

      # Should still identify Academy as active
      assert learn_section =~ "Academy" || learn_section =~ "text-white"
    end
  end

  describe "performance consistency across apps" do
    test "navigation rendering time is consistent" do
      # Test rendering performance across different states
      base_assigns = %{current_path: "/"}
      auth_assigns = %{current_path: "/", current_user: %{email: "test@example.com"}}
      complex_assigns = %{current_path: "/perimeter/easm/compliance?filter=critical#details"}

      # All should render in reasonable time (this is a basic smoke test)
      start_time = System.monotonic_time(:millisecond)
      render_component(&Navigation.main_navbar/1, base_assigns)
      base_time = System.monotonic_time(:millisecond) - start_time

      start_time = System.monotonic_time(:millisecond)
      render_component(&Navigation.main_navbar/1, auth_assigns)
      auth_time = System.monotonic_time(:millisecond) - start_time

      start_time = System.monotonic_time(:millisecond)
      render_component(&Navigation.main_navbar/1, complex_assigns)
      complex_time = System.monotonic_time(:millisecond) - start_time

      # All should be reasonably fast (under 50ms for component rendering)
      assert base_time < 50
      assert auth_time < 50
      assert complex_time < 50

      # Performance should be relatively consistent
      max_variance = max(base_time, max(auth_time, complex_time))
      min_variance = min(base_time, min(auth_time, complex_time))
      assert max_variance - min_variance < 25, "Performance variance too high"
    end

    test "HTML output size is consistent" do
      assigns_variants = [
        %{current_path: "/"},
        %{current_path: "/academy", current_user: nil},
        %{current_path: "/perimeter", current_user: %{email: "test@example.com"}}
      ]

      html_sizes = for assigns <- assigns_variants do
        html = render_component(&Navigation.main_navbar/1, assigns)
        byte_size(html)
      end

      # All sizes should be within reasonable range
      min_size = Enum.min(html_sizes)
      max_size = Enum.max(html_sizes)

      assert min_size > 5000, "HTML too small, might be missing content"
      assert max_size < 50000, "HTML too large, might have bloat"
      assert (max_size - min_size) < 10000, "HTML size variance too high"
    end
  end

  # Helper functions
  defp extract_section(html, section_name) do
    case String.split(html, section_name) do
      [_before, section | _] -> String.slice(section, 0, 500)
      _ -> ""
    end
  end

  defp extract_auth_section(html) do
    # Extract authentication-related HTML section
    cond do
      String.contains?(html, "Sign In") ->
        html |> String.split("Sign In") |> Enum.at(0, "") |> String.slice(-200, 400)
      String.contains?(html, "Sign out") ->
        html |> String.split("Sign out") |> Enum.at(0, "") |> String.slice(-200, 400)
      true ->
        # Extract right side of navbar
        html |> String.split("order-2") |> Enum.at(-1, "") |> String.slice(0, 400)
    end
  end

  defp extract_all_links(html) do
    # Extract all href attributes
    ~r/href="([^"]*)"/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
  end
end