defmodule PrismaticWeb.Components.NavigationCrossAppConsistencyTest do
  @moduledoc """
  Cross-application consistency tests for unified navigation system.

  Tests consistency of navigation behavior, styling, and functionality across
  different parts of the application ecosystem. Part of Strike Team Foxtrot.

  Validates:
  - Navigation consistency across different assign states
  - Integration with feature-specific apps (Perimeter, Hawkeye, IR/PVM)
  - Active state management across route patterns
  - Authentication state consistency
  - Navigation persistence across app boundaries
  - URL routing integration
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation
  alias PrismaticWeb.RoutingContext

  describe "render consistency across different pages" do
    test "navigation renders consistently with default assigns" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Should have unified navbar
      assert html =~ "fixed top-0"
      assert html =~ "z-50"
      assert html =~ "w-full"

      # Should have all 4 dropdown groups
      assert html =~ "Platform"
      assert html =~ "Developers"
      assert html =~ "Learn"
      assert html =~ "System"

      # Should have the h-16 container for spacer alignment
      assert html =~ "h-16"
    end

    test "navigation renders consistently with different current_page values" do
      test_pages = [:dashboard, :perimeter, :academy, :osint, :system_cpu]

      for page <- test_pages do
        html = render_component(&Navigation.main_navbar/1, %{current_page: page})

        # Same navbar structure across all pages
        assert html =~ "fixed top-0",
               "Navbar should be fixed for page #{page}"

        assert html =~ "Platform",
               "Platform dropdown should be present for page #{page}"

        assert html =~ "Developers",
               "Developers dropdown should be present for page #{page}"

        assert html =~ "Learn",
               "Learn dropdown should be present for page #{page}"

        assert html =~ "System",
               "System dropdown should be present for page #{page}"
      end
    end

    test "navigation renders consistently with different URIs" do
      test_uris = [
        "/",
        "/perimeter",
        "/academy",
        "/osint/toolbox",
        "/system/cpu"
      ]

      for uri <- test_uris do
        html = render_component(&Navigation.main_navbar/1, %{current_uri: uri})

        assert html =~ "fixed top-0",
               "Navbar should be fixed for URI #{uri}"

        assert html =~ "Platform",
               "Platform dropdown should be present for URI #{uri}"
      end
    end
  end

  describe "feature app integration consistency" do
    test "navigation renders Platform group with Perimeter link" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :perimeter})

      # Perimeter link should be in the Platform dropdown
      assert html =~ "Perimeter"
      assert html =~ ~s(href="/perimeter")
    end

    test "navigation renders Platform group with OSINT link" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :osint})

      # OSINT link should be in the Platform dropdown
      assert html =~ "OSINT"
      assert html =~ ~s(href="/osint")
    end

    test "navigation renders Learn group with Academy link" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :academy})

      # Academy link should be in the Learn dropdown
      assert html =~ "Academy"
      assert html =~ ~s(href="/academy")
    end

    test "navigation renders Learn group with Investigations link" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :investigations})

      # Investigations link should be in the Learn dropdown
      assert html =~ "Investigations"
      assert html =~ ~s(href="/investigations")
    end

    test "navigation renders System group with system pages" do
      html = render_component(&Navigation.main_navbar/1, %{current_page: :system_cpu})

      assert html =~ "System CPU"
      assert html =~ "System Memory"
      assert html =~ "System Storage"
    end
  end

  describe "active state consistency" do
    test "RoutingContext properly identifies active sections for Platform" do
      # Platform section routes
      platform_assigns = [
        %{current_page: :dd},
        %{current_page: :osint},
        %{current_page: :perimeter},
        %{current_uri: "/perimeter/assets"},
        %{current_uri: "/osint/toolbox"}
      ]

      platform_prefixes = ["/dd", "/osint", "/labs", "/perimeter", "/dashboard", "/mcp", "/ops", "/health-dashboard"]

      platform_atoms = [
        :dd,
        :due_diligence,
        :osint,
        :labs,
        :perimeter,
        :perimeter_assets,
        :perimeter_compliance,
        :perimeter_easm,
        :dashboard,
        :mcp,
        :ops,
        :ops_center,
        :health_dashboard
      ]

      for assigns <- platform_assigns do
        assert RoutingContext.section_active?(assigns, platform_prefixes, platform_atoms),
               "Platform section should be active for assigns: #{inspect(assigns)}"
      end
    end

    test "RoutingContext properly identifies active sections for Learn" do
      learn_assigns = [
        %{current_page: :academy},
        %{current_page: :investigations},
        %{current_page: :glossary},
        %{current_uri: "/academy/topics"}
      ]

      learn_prefixes = ["/academy", "/investigations", "/glossary", "/blackboard"]
      learn_atoms = [:academy, :investigations, :glossary, :blackboard]

      for assigns <- learn_assigns do
        assert RoutingContext.section_active?(assigns, learn_prefixes, learn_atoms),
               "Learn section should be active for assigns: #{inspect(assigns)}"
      end
    end

    test "active state CSS classes are applied consistently" do
      # Test with different current_page values to ensure active states render
      # Active classes are on the <button> element BEFORE the label text,
      # so we need the section with context to see them
      test_cases = [
        {%{current_page: :perimeter}, "Platform"},
        {%{current_page: :academy}, "Learn"},
        {%{current_page: :agents}, "Developers"},
        {%{current_page: :system_cpu}, "System"}
      ]

      for {assigns, expected_section} <- test_cases do
        html = render_component(&Navigation.main_navbar/1, assigns)

        # Extract with context to capture the button classes before the label
        section_html = extract_section_with_context(html, expected_section)

        # Active state uses text-white and a colored bg (e.g. bg-indigo-500/20)
        has_active_indicator =
          section_html =~ "text-white" ||
            section_html =~ "500/20" ||
            section_html =~ "ring-1"

        assert has_active_indicator, "#{expected_section} should show active state for #{inspect(assigns)}"
      end
    end

    test "active state persists across authentication changes" do
      base_assigns = %{current_page: :academy}

      # Unauthenticated state
      html_unauth = render_component(&Navigation.main_navbar/1, base_assigns)
      learn_section_unauth = extract_section(html_unauth, "Learn")

      # Authenticated state
      html_auth =
        render_component(&Navigation.main_navbar/1, Map.put(base_assigns, :current_user, %{email: "test@example.com"}))

      learn_section_auth = extract_section(html_auth, "Learn")

      # Active state should be consistent regardless of auth
      auth_consistency =
        String.contains?(learn_section_unauth, "text-white") == String.contains?(learn_section_auth, "text-white")

      assert auth_consistency, "Active state should be consistent across authentication states"
    end
  end

  describe "authentication state consistency" do
    test "authentication UI is consistent with no user" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      # Should have Sign In link when unauthenticated
      assert html =~ "Sign In"
      assert html =~ ~s(href="/login")

      # Should not have Sign out when unauthenticated
      refute html =~ "Sign out"
    end

    test "authenticated state is consistent across different pages" do
      user = %{email: "test@example.com"}

      test_pages = [:dashboard, :perimeter, :academy]

      for page <- test_pages do
        html =
          render_component(&Navigation.main_navbar/1, %{
            current_page: page,
            current_user: user
          })

        # Should show Sign out when authenticated
        assert html =~ "Sign out",
               "Sign out should be visible for page #{page}"

        # Should not show Sign In when authenticated
        refute html =~ "Sign In",
               "Sign In should not be visible for page #{page}"

        # Should show user initial
        assert html =~ "T",
               "User initial T should be visible for page #{page}"
      end
    end

    test "authentication state transitions are smooth" do
      html_unauth = render_component(&Navigation.main_navbar/1, %{current_user: nil})
      html_auth = render_component(&Navigation.main_navbar/1, %{current_user: %{email: "test@example.com"}})

      # Navigation structure should remain consistent
      assert html_unauth =~ "fixed top-0"
      assert html_auth =~ "fixed top-0"

      # Same dropdown groups
      for section <- ["Platform", "Developers", "Learn", "System"] do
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
              not String.contains?(link, "http") ->
            assert String.match?(link, ~r"^/[a-zA-Z0-9/_-]*$"),
                   "Internal link #{link} should be a valid path"

          # External links (like GitHub)
          String.contains?(link, "github.com") ->
            assert String.contains?(link, "https://")

          true ->
            :ok
        end
      end
    end

    test "breadcrumb integration works consistently" do
      # Test pages that generate breadcrumb items via the auto_breadcrumb component
      # Note: Some pages (dashboard, perimeter, osint) return [] for auto items,
      # but the breadcrumb always renders "Home" and aria-label
      test_paths = [
        {:dashboard, "/dashboard", "Dashboard"},
        {:academy, "/academy", "Academy"},
        {:settings, "/settings", "Settings"}
      ]

      for {page_atom, path, page_title} <- test_paths do
        html =
          render_component(&Navigation.auto_breadcrumb/1, %{
            current_page: page_atom,
            current_path: path,
            page_title: page_title
          })

        # Breadcrumb should always be present with Home and proper ARIA
        assert html =~ "Home"
        assert html =~ ~s(aria-label="Breadcrumb")
      end

      # Verify that pages falling through to the default clause show page_title
      html =
        render_component(&Navigation.auto_breadcrumb/1, %{
          current_page: :settings,
          current_path: "/settings",
          page_title: "Settings"
        })

      assert html =~ "Settings"
    end

    test "navigation preserves query parameters and fragments in active state" do
      html = render_component(&Navigation.main_navbar/1, %{current_uri: "/academy?tab=topics#overview"})

      # Active state should work even with query params and fragments
      # Need context extraction since active classes are on button before label
      learn_section = extract_section_with_context(html, "Learn")

      # Should still identify Learn section as having active styling
      # (Academy is in Learn section, and URI prefix /academy should match)
      assert learn_section =~ "text-white" || learn_section =~ "bg-emerald"
    end
  end

  describe "performance consistency across apps" do
    test "navigation rendering time is consistent" do
      base_assigns = %{current_page: :dashboard}
      auth_assigns = %{current_page: :dashboard, current_user: %{email: "test@example.com"}}

      complex_assigns = %{
        current_page: :perimeter_easm,
        current_uri: "/perimeter/easm/compliance?filter=critical#details"
      }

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

      # All should be reasonably fast (under 100ms for component rendering)
      assert base_time < 100
      assert auth_time < 100
      assert complex_time < 100
    end

    test "HTML output size is consistent" do
      assigns_variants = [
        %{current_page: :dashboard},
        %{current_page: :academy, current_user: nil},
        %{current_page: :perimeter, current_user: %{email: "test@example.com"}}
      ]

      html_sizes =
        for assigns <- assigns_variants do
          html = render_component(&Navigation.main_navbar/1, assigns)
          byte_size(html)
        end

      # All sizes should be within reasonable range
      min_size = Enum.min(html_sizes)
      max_size = Enum.max(html_sizes)

      assert min_size > 5000, "HTML too small, might be missing content"
      assert max_size < 50_000, "HTML too large, might have bloat"
      assert max_size - min_size < 10_000, "HTML size variance too high"
    end
  end

  # Helper functions

  # Extract content AFTER the section name (for dropdown content)
  defp extract_section(html, section_name) do
    case String.split(html, section_name) do
      [_before, section | _] -> String.slice(section, 0, 500)
      _ -> ""
    end
  end

  # Extract with context BEFORE the section name (captures button classes)
  # The active classes are on the <button> element ~400+ chars before the label text
  defp extract_section_with_context(html, section_name) do
    case String.split(html, section_name) do
      [before, after_section | _] ->
        before_context = String.slice(before, max(0, byte_size(before) - 600), 600)
        after_context = String.slice(after_section, 0, 500)
        before_context <> section_name <> after_context

      _ ->
        ""
    end
  end

  defp extract_all_links(html) do
    ~r/href="([^"]*)"/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
  end
end
