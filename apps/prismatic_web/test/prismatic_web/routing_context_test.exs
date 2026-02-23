defmodule PrismaticWeb.RoutingContextTest do
  @moduledoc """
  Comprehensive tests for the RoutingContext module.

  Tests all 8 public functions with edge cases, error conditions,
  and the 3-level URI resolution fallback chain.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.RoutingContext

  describe "active?/3" do
    test "returns true when current_page matches page atom (priority 1)" do
      assigns = %{current_page: :dashboard}
      assert RoutingContext.active?(assigns, "/dashboard", [:dashboard])
      assert RoutingContext.active?(assigns, "/dashboard", [:dashboard, :home])
      assert RoutingContext.active?(assigns, "/different/path", [:dashboard])
    end

    test "returns false when current_page doesn't match any page atom" do
      assigns = %{current_page: :settings}
      refute RoutingContext.active?(assigns, "/dashboard", [:dashboard])
      refute RoutingContext.active?(assigns, "/dashboard", [:dashboard, :home])
    end

    test "falls back to URI prefix match when no page atom match" do
      assigns = %{current_page: :settings, current_uri: "/dashboard/widgets"}
      assert RoutingContext.active?(assigns, "/dashboard", [:home])
    end

    test "returns true when current_uri matches href_prefix" do
      assigns = %{current_uri: "/dashboard/analytics"}
      assert RoutingContext.active?(assigns, "/dashboard", [:home])
      assert RoutingContext.active?(assigns, "/dashboard/analytics", [:settings])
    end

    test "returns false when current_uri doesn't match href_prefix" do
      assigns = %{current_uri: "/settings/profile"}
      refute RoutingContext.active?(assigns, "/dashboard", [:home])
    end

    test "handles nil current_page gracefully" do
      assigns = %{current_page: nil, current_uri: "/dashboard"}
      assert RoutingContext.active?(assigns, "/dashboard", [:home])

      assigns = %{current_page: nil}
      refute RoutingContext.active?(assigns, "/dashboard", [:home])
    end

    test "handles empty page_atoms list" do
      assigns = %{current_page: :dashboard, current_uri: "/dashboard"}
      # page_atom_match? fails (empty list), but URI prefix match succeeds
      assert RoutingContext.active?(assigns, "/dashboard", [])
    end

    test "handles empty string href_prefix" do
      assigns = %{current_uri: "/dashboard"}
      # Empty prefix matches any non-empty URI via String.starts_with?
      assert RoutingContext.active?(assigns, "", [:home])

      assigns = %{current_uri: ""}
      # Empty URI is guarded by `uri != ""` check, returns false
      refute RoutingContext.active?(assigns, "", [:home])
    end

    test "page atom match takes precedence over URI match" do
      # Current page matches, but URI doesn't start with href_prefix
      assigns = %{current_page: :dashboard, current_uri: "/completely/different/path"}
      assert RoutingContext.active?(assigns, "/settings", [:dashboard])
    end

    test "handles malformed page atoms" do
      assigns = %{current_page: :dashboard}
      assert RoutingContext.active?(assigns, "/dashboard", [:dashboard, "invalid", 123])
    end

    test "URI fallback with current_route when current_uri is nil" do
      assigns = %{current_route: "/dashboard/overview"}
      assert RoutingContext.active?(assigns, "/dashboard", [:settings])
    end

    test "conn fallback when both current_uri and current_route are nil" do
      assigns = %{conn: %{request_path: "/dashboard/profile"}}
      assert RoutingContext.active?(assigns, "/dashboard", [:settings])
    end
  end

  describe "section_active?/3" do
    test "returns true when current_page matches any page atom" do
      assigns = %{current_page: :osint_analyze}
      assert RoutingContext.section_active?(assigns, ["/hub/osint"], [:osint, :osint_analyze, :osint_cases])
      assert RoutingContext.section_active?(assigns, ["/different"], [:osint_analyze])
    end

    test "returns true when current_uri matches any href_prefix" do
      assigns = %{current_uri: "/hub/osint/analyze"}
      assert RoutingContext.section_active?(assigns, ["/hub/osint", "/hub/dd"], [:settings])
      assert RoutingContext.section_active?(assigns, ["/hub/osint"], [:settings])
    end

    test "returns true when current_uri matches second href_prefix" do
      assigns = %{current_uri: "/hub/dd/companies"}
      assert RoutingContext.section_active?(assigns, ["/hub/osint", "/hub/dd"], [:settings])
    end

    test "returns false when no matches" do
      assigns = %{current_page: :settings, current_uri: "/settings"}
      refute RoutingContext.section_active?(assigns, ["/hub/osint", "/hub/dd"], [:osint, :dd])
    end

    test "handles empty href_prefixes list" do
      assigns = %{current_page: :osint, current_uri: "/hub/osint"}
      assert RoutingContext.section_active?(assigns, [], [:osint])

      assigns = %{current_page: :settings, current_uri: "/hub/osint"}
      refute RoutingContext.section_active?(assigns, [], [:osint])
    end

    test "handles empty page_atoms list" do
      assigns = %{current_uri: "/hub/osint/analyze"}
      assert RoutingContext.section_active?(assigns, ["/hub/osint"], [])

      assigns = %{current_uri: "/settings"}
      refute RoutingContext.section_active?(assigns, ["/hub/osint"], [])
    end

    test "handles nil values gracefully" do
      assigns = %{current_page: nil, current_uri: nil}
      refute RoutingContext.section_active?(assigns, ["/hub/osint"], [:osint])
    end

    test "page atom match takes precedence over URI prefix match" do
      assigns = %{current_page: :osint, current_uri: "/completely/different"}
      assert RoutingContext.section_active?(assigns, ["/hub/dd"], [:osint])
    end
  end

  describe "current_uri/1" do
    test "returns current_uri when present (priority 1)" do
      assigns = %{
        current_uri: "/priority1",
        current_route: "/priority2",
        conn: %{request_path: "/priority3"}
      }

      assert RoutingContext.current_uri(assigns) == "/priority1"
    end

    test "returns current_route when current_uri is nil (priority 2)" do
      assigns = %{
        current_uri: nil,
        current_route: "/priority2",
        conn: %{request_path: "/priority3"}
      }

      assert RoutingContext.current_uri(assigns) == "/priority2"
    end

    test "returns conn.request_path when both current_uri and current_route are nil (priority 3)" do
      assigns = %{
        current_uri: nil,
        current_route: nil,
        conn: %{request_path: "/priority3"}
      }

      assert RoutingContext.current_uri(assigns) == "/priority3"
    end

    test "returns empty string when all sources are nil" do
      assigns = %{
        current_uri: nil,
        current_route: nil,
        conn: %{request_path: nil}
      }

      assert RoutingContext.current_uri(assigns) == ""
    end

    test "returns empty string when no sources are present" do
      assigns = %{}
      assert RoutingContext.current_uri(assigns) == ""
    end

    test "handles malformed conn structure" do
      assigns = %{conn: %{}}
      assert RoutingContext.current_uri(assigns) == ""

      assigns = %{conn: nil}
      assert RoutingContext.current_uri(assigns) == ""

      assigns = %{conn: "invalid"}
      assert RoutingContext.current_uri(assigns) == ""
    end

    test "handles non-binary request_path" do
      assigns = %{conn: %{request_path: 123}}
      assert RoutingContext.current_uri(assigns) == ""

      assigns = %{conn: %{request_path: []}}
      assert RoutingContext.current_uri(assigns) == ""
    end

    test "returns empty strings as-is" do
      assigns = %{current_uri: ""}
      assert RoutingContext.current_uri(assigns) == ""
    end

    test "current_route fallback works" do
      assigns = %{current_route: "/academy/topics"}
      assert RoutingContext.current_uri(assigns) == "/academy/topics"
    end

    test "conn fallback works with valid request_path" do
      assigns = %{conn: %{request_path: "/investigations/123"}}
      assert RoutingContext.current_uri(assigns) == "/investigations/123"
    end
  end

  describe "current_page/1" do
    test "returns current_page when present" do
      assigns = %{current_page: :dashboard}
      assert RoutingContext.current_page(assigns) == :dashboard

      assigns = %{current_page: :osint_analyze}
      assert RoutingContext.current_page(assigns) == :osint_analyze
    end

    test "returns nil when current_page is nil" do
      assigns = %{current_page: nil}
      assert RoutingContext.current_page(assigns) == nil
    end

    test "returns nil when current_page is not present" do
      assigns = %{}
      assert RoutingContext.current_page(assigns) == nil
    end

    test "returns non-atom values as-is" do
      assigns = %{current_page: "string"}
      assert RoutingContext.current_page(assigns) == "string"

      assigns = %{current_page: 123}
      assert RoutingContext.current_page(assigns) == 123
    end
  end

  describe "aria_current/3" do
    test "returns 'page' when link is active" do
      assigns = %{current_page: :dashboard}
      assert RoutingContext.aria_current(assigns, "/dashboard", [:dashboard]) == "page"
    end

    test "returns nil when link is not active" do
      assigns = %{current_page: :settings}
      assert RoutingContext.aria_current(assigns, "/dashboard", [:dashboard]) == nil
    end

    test "returns 'page' when URI matches even if page doesn't" do
      assigns = %{current_page: :settings, current_uri: "/dashboard/widgets"}
      assert RoutingContext.aria_current(assigns, "/dashboard", [:home]) == "page"
    end

    test "handles edge cases same as active?/3" do
      assigns = %{current_page: nil}
      assert RoutingContext.aria_current(assigns, "/dashboard", []) == nil

      assigns = %{}
      assert RoutingContext.aria_current(assigns, "", []) == nil
    end
  end

  describe "aria_current_section/3" do
    test "returns 'true' when section is active" do
      assigns = %{current_page: :osint_analyze}
      assert RoutingContext.aria_current_section(assigns, ["/hub/osint"], [:osint, :osint_analyze]) == "true"
    end

    test "returns nil when section is not active" do
      assigns = %{current_page: :settings}
      assert RoutingContext.aria_current_section(assigns, ["/hub/osint"], [:osint, :osint_analyze]) == nil
    end

    test "returns 'true' when URI matches any prefix" do
      assigns = %{current_uri: "/hub/dd/companies"}
      assert RoutingContext.aria_current_section(assigns, ["/hub/osint", "/hub/dd"], [:settings]) == "true"
    end

    test "handles edge cases same as section_active?/3" do
      assigns = %{}
      assert RoutingContext.aria_current_section(assigns, [], []) == nil
    end
  end

  describe "match_section/2" do
    @prefix_mappings [
      {"/hub/osint", :osint},
      {"/hub/dd", :dd},
      {"/labs", :labs},
      {"/academy", :academy},
      {"/investigations", :investigations}
    ]

    test "returns matching atom for first matching prefix" do
      assigns = %{current_uri: "/hub/osint/analyze"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :osint

      assigns = %{current_uri: "/hub/dd/companies"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :dd

      assigns = %{current_uri: "/labs/playground"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :labs
    end

    test "returns first match when multiple prefixes could match" do
      # More specific prefix should come first in real usage
      mappings = [{"/hub", :hub}, {"/hub/osint", :osint}]
      assigns = %{current_uri: "/hub/osint/analyze"}
      assert RoutingContext.match_section(assigns, mappings) == :hub
    end

    test "returns nil when no prefixes match" do
      assigns = %{current_uri: "/settings/profile"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil

      assigns = %{current_uri: "/unknown/path"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil
    end

    test "returns nil when URI is empty or nil" do
      assigns = %{current_uri: ""}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil

      assigns = %{current_uri: nil}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil

      assigns = %{}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil
    end

    test "handles empty prefix mappings list" do
      assigns = %{current_uri: "/hub/osint"}
      assert RoutingContext.match_section(assigns, []) == nil
    end

    test "handles non-binary URI gracefully" do
      assigns = %{current_uri: 123}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == nil
    end

    test "uses URI fallback chain like current_uri/1" do
      assigns = %{current_route: "/hub/osint/cases"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :osint

      assigns = %{conn: %{request_path: "/labs/experiment"}}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :labs
    end

    test "exact prefix matches work" do
      assigns = %{current_uri: "/labs"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :labs
    end

    test "partial prefix matches work" do
      assigns = %{current_uri: "/investigations/case-123/details"}
      assert RoutingContext.match_section(assigns, @prefix_mappings) == :investigations
    end
  end

  describe "edge cases and error conditions" do
    test "all functions handle completely empty assigns" do
      assigns = %{}

      refute RoutingContext.active?(assigns, "/dashboard", [:dashboard])
      refute RoutingContext.section_active?(assigns, ["/hub/osint"], [:osint])
      assert RoutingContext.current_uri(assigns) == ""
      assert RoutingContext.current_page(assigns) == nil
      assert RoutingContext.aria_current(assigns, "/dashboard", [:dashboard]) == nil
      assert RoutingContext.aria_current_section(assigns, ["/hub/osint"], [:osint]) == nil
      assert RoutingContext.match_section(assigns, [{"/hub/osint", :osint}]) == nil
    end

    test "functions handle malformed assigns gracefully" do
      assigns = nil

      # nil assigns raise BadMapError when Map.get is called
      assert_raise BadMapError, fn ->
        RoutingContext.active?(assigns, "/dashboard", [:dashboard])
      end
    end

    test "URI functions handle special characters" do
      assigns = %{current_uri: "/hub/osint?query=param&other=value"}
      assert RoutingContext.active?(assigns, "/hub/osint", [:settings])

      assigns = %{current_uri: "/hub/osint#fragment"}
      assert RoutingContext.active?(assigns, "/hub/osint", [:settings])
    end

    test "URI functions handle encoded paths" do
      assigns = %{current_uri: "/hub/osint%20with%20spaces"}
      assert RoutingContext.active?(assigns, "/hub/osint%20with%20spaces", [:settings])
    end

    test "handles very long URIs" do
      long_uri = "/hub/osint/" <> String.duplicate("a", 2000)
      assigns = %{current_uri: long_uri}
      assert RoutingContext.active?(assigns, "/hub/osint", [:settings])
    end

    test "handles empty string prefixes in section_active" do
      assigns = %{current_uri: "/any/path"}
      # Empty prefix matches any non-empty URI
      assert RoutingContext.section_active?(assigns, [""], [:settings])

      assigns = %{current_uri: ""}
      # Empty URI is guarded by `uri != ""` check
      refute RoutingContext.section_active?(assigns, [""], [:settings])
    end
  end

  describe "integration with navigation components" do
    test "navbar Platform group active states" do
      # Simulate navbar Platform dropdown group detection
      platform_paths = ["/dd", "/osint", "/labs", "/perimeter", "/dashboard", "/mcp", "/ops", "/health-dashboard"]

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

      assigns = %{current_page: :osint}
      assert RoutingContext.section_active?(assigns, platform_paths, platform_atoms)

      assigns = %{current_uri: "/perimeter/assets"}
      assert RoutingContext.section_active?(assigns, platform_paths, platform_atoms)

      assigns = %{current_page: :settings, current_uri: "/settings"}
      refute RoutingContext.section_active?(assigns, platform_paths, platform_atoms)
    end

    test "sidebar submenu expansion detection" do
      # Simulate OSINT submenu expansion
      osint_paths = ["/hub/osint", "/osint"]
      osint_atoms = [:osint, :osint_analyze, :osint_cases, :osint_sources]

      assigns = %{current_page: :osint_analyze}
      assert RoutingContext.section_active?(assigns, osint_paths, osint_atoms)

      assigns = %{current_uri: "/hub/osint/analyze/email"}
      assert RoutingContext.section_active?(assigns, osint_paths, osint_atoms)
    end

    test "breadcrumb current page detection" do
      assigns = %{current_page: :osint_analyze, current_uri: "/hub/osint/analyze"}

      # Parent breadcrumb (OSINT) - URI prefix "/hub/osint" matches "/hub/osint/analyze"
      # so parent IS also considered active (URI prefix match succeeds)
      assert RoutingContext.active?(assigns, "/hub/osint", [:osint])
      assert RoutingContext.aria_current(assigns, "/hub/osint", [:osint]) == "page"

      # Current page breadcrumb should also be marked current
      assert RoutingContext.active?(assigns, "/hub/osint/analyze", [:osint_analyze])
      assert RoutingContext.aria_current(assigns, "/hub/osint/analyze", [:osint_analyze]) == "page"
    end

    test "quick links active detection" do
      platform_mappings = [
        {"/dashboard", :dashboard},
        {"/osint", :osint},
        {"/investigations", :investigations},
        {"/perimeter", :perimeter}
      ]

      assigns = %{current_uri: "/dashboard/widgets"}
      assert RoutingContext.match_section(assigns, platform_mappings) == :dashboard

      assigns = %{current_uri: "/investigations/case-123"}
      assert RoutingContext.match_section(assigns, platform_mappings) == :investigations
    end
  end
end
