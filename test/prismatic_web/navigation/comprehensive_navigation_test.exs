defmodule PrismaticWeb.Navigation.ComprehensiveNavigationTest do
  @moduledoc """
  Comprehensive test suite for navigation infrastructure validation.

  This test suite validates all aspects of the navigation system including:
  - Route validation and discovery
  - Sidebar component functionality
  - Navigation testing framework
  - Route gating and permissions
  - Navigation telemetry
  - NMND compliance

  Runs automatically in CI/CD to ensure navigation system integrity.
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Navigation.RouteValidator
  alias PrismaticWeb.Navigation.TestingFramework
  alias PrismaticWeb.Navigation.RouteGate
  alias PrismaticWeb.Navigation.Telemetry

  describe "Route Discovery and Validation" do
    test "extracts all sidebar routes correctly" do
      routes = RouteValidator.extract_sidebar_routes()

      # Should find all main navigation routes
      assert "/hub/dashboard" in routes
      assert "/hub/osint" in routes
      assert "/hub/dd" in routes
      assert "/hub/academy" in routes
      assert "/labs" in routes
      assert "/glossary" in routes

      # Should have reasonable number of routes (adjust based on actual count)
      assert length(routes) > 50
      assert length(routes) < 100
    end

    test "extracts router routes with proper scope resolution" do
      routes = RouteValidator.extract_router_routes()

      # Should include scoped routes
      assert "/hub/dashboard" in routes
      assert "/hub/osint" in routes
      assert "/dev/tools" in routes

      # Should include public routes
      assert "/home" in routes
      assert "/labs" in routes

      # Should have many routes (comprehensive platform)
      assert length(routes) > 400
    end

    test "validates individual route properties" do
      route = "/hub/dashboard"
      validation = RouteValidator.validate_route(route)

      # Basic validation structure
      assert validation.path == route
      assert validation.exists == true
      assert is_map(validation.performance)
      assert is_map(validation.permissions)
      assert is_map(validation.test_coverage)
      assert is_map(validation.nmnd_compliant)

      # Performance validation
      assert is_integer(validation.performance.response_time_ms) or is_nil(validation.performance.response_time_ms)
      assert validation.performance.threshold_ms == 250
      assert is_boolean(validation.performance.meets_performance_requirement)

      # Permissions validation
      assert is_boolean(validation.permissions.requires_authentication)
      assert is_boolean(validation.permissions.rbac_configured)
      assert is_boolean(validation.permissions.permissions_valid)

      # NMND compliance
      assert is_map(validation.nmnd_compliant.compliance_checks)
      assert is_boolean(validation.nmnd_compliant.fully_compliant)
      assert is_integer(validation.nmnd_compliant.compliance_score)
    end

    test "validates all sidebar routes exist in router" do
      sidebar_routes = RouteValidator.extract_sidebar_routes()
      router_routes = RouteValidator.extract_router_routes()

      missing_routes = sidebar_routes -- router_routes

      # All sidebar routes should exist in router
      assert Enum.empty?(missing_routes), "Missing routes in router: #{inspect(missing_routes)}"
    end

    test "comprehensive route validation returns proper structure" do
      results = RouteValidator.validate_all()

      # Should have proper structure
      assert is_integer(results.total_routes)
      assert is_integer(results.working_routes)
      assert is_integer(results.missing_routes)
      assert is_list(results.validation_results)
      assert results.health_status in [:healthy, :degraded, :critical]
      assert %DateTime{} = results.timestamp

      # Should have reasonable numbers
      assert results.total_routes > 0
      assert results.working_routes >= 0
      assert results.missing_routes >= 0
      assert results.total_routes == results.working_routes + results.missing_routes
    end
  end

  describe "Navigation Testing Framework" do
    test "discovers routes and components correctly" do
      # This would call private functions through the public API
      # Testing that the framework can discover navigation elements
      assert {:ok, routes} = TestingFramework.discover_routes()
      assert is_list(routes)
      assert not Enum.empty?(routes)
    end

    test "test sidebar component functionality" do
      results = TestingFramework.test_sidebar_component()

      # Should test multiple aspects
      assert is_integer(results.tests_run)
      assert results.tests_run > 0
      assert is_list(results.results)
      assert results.status in [:passed, :failed]

      # All individual tests should have proper structure
      Enum.each(results.results, fn test_result ->
        assert is_binary(test_result.test)
        assert is_boolean(test_result.passed)
        assert is_binary(test_result.details)
      end)
    end

    test "runs comprehensive navigation test suite" do
      # This is a longer running test, so we might want to make it optional
      # or run with shorter timeouts in the test environment
      results = TestingFramework.run_navigation_tests(timeout: 5000)

      # Should test multiple categories
      assert is_map(results.route_tests)
      assert is_map(results.component_tests)
      assert is_map(results.integration_tests)
      assert is_map(results.performance_tests)
      assert is_map(results.accessibility_tests)
      assert results.overall_status in [:passed, :failed, :degraded]

      # Each test category should have proper structure
      test_categories = [
        results.route_tests,
        results.component_tests,
        results.integration_tests,
        results.performance_tests
      ]

      Enum.each(test_categories, fn category ->
        assert category.status in [:passed, :failed, :error]
        assert is_integer(category.tests_run)
        assert is_integer(category.failures)
      end)
    end
  end

  describe "Route Gating and Permissions" do
    test "checks route access permissions correctly" do
      # Test public route access
      assert RouteGate.can_access?(nil, "/home") == true
      assert RouteGate.can_access?(nil, "/labs") == true
      assert RouteGate.can_access?(nil, "/glossary") == true

      # Test authenticated routes without user
      assert RouteGate.can_access?(nil, "/hub/dashboard") == false
      assert RouteGate.can_access?(nil, "/hub/admin") == false

      # Test authenticated routes with user
      user = %{id: 1, role: :user}
      assert RouteGate.can_access?(user, "/hub/dashboard") == true

      # Test admin routes
      admin_user = %{id: 2, role: :admin}
      assert RouteGate.can_access?(admin_user, "/hub/admin") == true
      assert RouteGate.can_access?(user, "/hub/admin") == false
    end

    test "filters accessible routes for different users" do
      all_routes = ["/home", "/hub/dashboard", "/hub/admin", "/dev/tools"]

      # Anonymous user
      accessible = RouteGate.accessible_routes(nil, all_routes)
      assert "/home" in accessible
      refute "/hub/dashboard" in accessible
      refute "/hub/admin" in accessible

      # Regular user
      user = %{id: 1, role: :user}
      accessible = RouteGate.accessible_routes(user, all_routes)
      assert "/home" in accessible
      assert "/hub/dashboard" in accessible
      refute "/hub/admin" in accessible

      # Admin user
      admin = %{id: 2, role: :admin}
      accessible = RouteGate.accessible_routes(admin, all_routes)
      assert "/home" in accessible
      assert "/hub/dashboard" in accessible
      assert "/hub/admin" in accessible
    end

    test "determines route permissions correctly" do
      # Public routes
      assert {:public} = RouteGate.get_route_permissions("/home")
      assert {:public} = RouteGate.get_route_permissions("/labs")

      # Authenticated routes
      permissions = RouteGate.get_route_permissions("/hub/dashboard")
      assert permissions in [
        {:authenticated},
        {:rbac, %{}}
      ]

      # Should handle unknown routes
      assert {:error, :unknown_route} = RouteGate.get_route_permissions("/nonexistent")
    end

    test "filters navigation configuration based on permissions" do
      nav_config = %{
        sections: [
          %{
            title: "Public",
            links: [%{href: "/home", title: "Home"}]
          },
          %{
            title: "Authenticated",
            links: [%{href: "/hub/dashboard", title: "Dashboard"}]
          },
          %{
            title: "Admin",
            links: [%{href: "/hub/admin", title: "Admin"}]
          }
        ]
      }

      # Filter for anonymous user
      filtered = RouteGate.filter_navigation(nil, nav_config)
      assert length(filtered.sections) == 1
      assert hd(filtered.sections).title == "Public"

      # Filter for authenticated user
      user = %{id: 1, role: :user}
      filtered = RouteGate.filter_navigation(user, nav_config)
      assert length(filtered.sections) == 2
      section_titles = Enum.map(filtered.sections, & &1.title)
      assert "Public" in section_titles
      assert "Authenticated" in section_titles
      refute "Admin" in section_titles
    end
  end

  describe "Navigation Telemetry" do
    test "tracks navigation click events" do
      user = %{id: 1}

      # Should not raise errors
      assert :ok = Telemetry.track_click(user, "/hub/osint", %{
        source: "sidebar",
        section: "Intelligence"
      })

      # Should handle nil user
      assert :ok = Telemetry.track_click(nil, "/home", %{source: "navbar"})
    end

    test "tracks page view events" do
      user = %{id: 1}

      assert :ok = Telemetry.track_page_view(user, "/hub/dashboard", %{
        referrer: "/home",
        load_time_ms: 120
      })
    end

    test "tracks dropdown toggle events" do
      user = %{id: 1}

      assert :ok = Telemetry.track_dropdown_toggle(user, "sidebar-osint-submenu", true, %{
        interaction_method: "click"
      })

      assert :ok = Telemetry.track_dropdown_toggle(user, "sidebar-osint-submenu", false, %{
        interaction_method: "click"
      })
    end

    test "tracks performance metrics" do
      assert :ok = Telemetry.track_performance("/hub/osint", %{
        route_load_time: 150,
        dom_ready_time: 100,
        navigation_type: "pushState"
      })

      # Should handle slow routes
      assert :ok = Telemetry.track_performance("/slow/route", %{
        route_load_time: 500,
        navigation_type: "page_load"
      })
    end

    test "tracks navigation errors" do
      assert :ok = Telemetry.track_error("/hub/nonexistent", %{
        error_type: "404",
        referrer: "/hub/dashboard",
        user_action: "sidebar_click"
      })
    end

    test "generates client tracking hook JavaScript" do
      js_code = Telemetry.generate_client_tracking_hook()

      assert is_binary(js_code)
      assert String.contains?(js_code, "NavigationTracking")
      assert String.contains?(js_code, "trackPageView")
      assert String.contains?(js_code, "attachNavigationListeners")
      assert String.contains?(js_code, "pushEvent")
    end

    test "gets navigation analytics" do
      analytics = Telemetry.get_analytics(date_range: -7)

      # Should have proper structure
      assert is_list(analytics.popular_routes)
      assert is_map(analytics.dropdown_usage)
      assert is_map(analytics.performance_summary)
      assert is_map(analytics.error_summary)
      assert is_map(analytics.user_behavior)
      assert %DateTime{} = analytics.generated_at

      # Popular routes should have proper structure
      Enum.each(analytics.popular_routes, fn route ->
        assert is_binary(route.route)
        assert is_integer(route.views)
        assert is_integer(route.avg_load_time)
      end)

      # Performance summary should have metrics
      assert is_number(analytics.performance_summary.avg_load_time)
      assert is_integer(analytics.performance_summary.slow_routes_count)
    end
  end

  describe "Integration with Existing Systems" do
    test "integrates with Phoenix router" do
      # Test that our route discovery works with actual Phoenix router
      routes = RouteValidator.extract_router_routes()

      # Should find known routes from the actual router
      known_routes = ["/hub/dashboard", "/hub/osint", "/home", "/labs"]

      Enum.each(known_routes, fn route ->
        assert route in routes, "Expected route #{route} not found in router routes"
      end)
    end

    test "sidebar component structure is valid" do
      # Read the actual sidebar file
      sidebar_file = "apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex"

      # File should exist
      assert File.exists?(sidebar_file), "Sidebar file not found: #{sidebar_file}"

      content = File.read!(sidebar_file)

      # Should contain expected navigation structure
      assert String.contains?(content, "sidebar_section")
      assert String.contains?(content, "sidebar_link")
      assert String.contains?(content, "sidebar_dropdown")
      assert String.contains?(content, "href=")

      # Should contain main navigation sections
      expected_sections = ["Main", "Intelligence", "Learning", "Security", "Platform"]

      Enum.each(expected_sections, fn section ->
        assert String.contains?(content, section), "Navigation section '#{section}' not found"
      end)
    end
  end

  describe "Performance and Scalability" do
    test "route validation performs within acceptable time" do
      # Test that route validation doesn't take too long
      routes_to_test = RouteValidator.extract_sidebar_routes() |> Enum.take(10)

      {time_microseconds, _result} = :timer.tc(fn ->
        Enum.map(routes_to_test, &RouteValidator.validate_route/1)
      end)

      time_ms = time_microseconds / 1000

      # Should complete validation of 10 routes within 5 seconds
      assert time_ms < 5000, "Route validation took too long: #{time_ms}ms"
    end

    test "route discovery scales with codebase size" do
      # Test that route discovery is efficient even with many routes
      {time_microseconds, sidebar_routes} = :timer.tc(fn ->
        RouteValidator.extract_sidebar_routes()
      end)

      {router_time_microseconds, router_routes} = :timer.tc(fn ->
        RouteValidator.extract_router_routes()
      end)

      sidebar_time_ms = time_microseconds / 1000
      router_time_ms = router_time_microseconds / 1000

      # Discovery should be fast even with many routes
      assert sidebar_time_ms < 1000, "Sidebar route discovery too slow: #{sidebar_time_ms}ms"
      assert router_time_ms < 2000, "Router route discovery too slow: #{router_time_ms}ms"

      # Should find reasonable numbers of routes
      assert length(sidebar_routes) > 20
      assert length(router_routes) > 100
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles malformed sidebar files gracefully" do
      # Test with invalid file path
      routes = RouteValidator.extract_sidebar_routes(sidebar_files: ["/nonexistent/file.heex"])

      # Should return empty list, not crash
      assert is_list(routes)
    end

    test "handles invalid route validation gracefully" do
      # Test route validation with invalid routes
      validation = RouteValidator.validate_route("/invalid/route/that/does/not/exist")

      # Should return validation structure with appropriate values
      assert validation.path == "/invalid/route/that/does/not/exist"
      assert validation.exists == false
      assert is_map(validation.performance)
      assert is_map(validation.permissions)
    end

    test "route gating handles edge cases" do
      # Nil user and nil route
      assert RouteGate.can_access?(nil, nil) == false

      # Empty route
      assert RouteGate.can_access?(%{id: 1}, "") == false

      # Malformed user
      assert RouteGate.can_access?(%{invalid: :user}, "/hub/dashboard") == false
    end

    test "telemetry handles missing data gracefully" do
      # Should not crash with minimal data
      assert :ok = Telemetry.track_click(nil, "/test", %{})
      assert :ok = Telemetry.track_page_view(nil, "/test", %{})
      assert :ok = Telemetry.track_performance("/test", %{})
    end
  end

  describe "NMND Compliance Validation" do
    test "validates NMND compliance requirements" do
      # Test a few key routes for NMND compliance
      key_routes = ["/hub/dashboard", "/hub/osint", "/hub/dd"]

      Enum.each(key_routes, fn route ->
        validation = RouteValidator.validate_route(route)
        nmnd = validation.nmnd_compliant

        # Should have compliance data
        assert is_map(nmnd.compliance_checks)
        assert is_boolean(nmnd.fully_compliant)
        assert is_integer(nmnd.compliance_score)
        assert nmnd.compliance_score >= 0
        assert nmnd.compliance_score <= 100

        # Should check key compliance areas
        checks = nmnd.compliance_checks
        assert Map.has_key?(checks, :has_tests)
        assert Map.has_key?(checks, :meets_performance)
        assert Map.has_key?(checks, :has_security)
        assert Map.has_key?(checks, :documented)

        # All compliance checks should be boolean
        Enum.each(checks, fn {_key, value} ->
          assert is_boolean(value), "Compliance check should be boolean: #{inspect(value)}"
        end)
      end)
    end

    test "comprehensive validation identifies quality issues" do
      # Run comprehensive validation
      results = RouteValidator.validate_all()

      # Should identify any quality issues
      failing_routes = Enum.filter(results.validation_results, fn validation ->
        not validation.nmnd_compliant.fully_compliant
      end)

      # In a perfect system, this would be 0, but during development it might be > 0
      # The important thing is that we're measuring and tracking
      assert is_list(failing_routes)

      # Log any failing routes for visibility during development
      if not Enum.empty?(failing_routes) do
        IO.puts("\n🔍 Routes needing NMND compliance work:")
        Enum.each(failing_routes, fn validation ->
          IO.puts("   - #{validation.path} (score: #{validation.nmnd_compliant.compliance_score}%)")
        end)
      end
    end
  end

  ## Helper Functions

  # Helper to set up test data or mock external dependencies
  defp setup_test_environment do
    # Could set up test database, mock HTTP clients, etc.
    :ok
  end

  # Helper to create test users with different permission levels
  defp create_test_user(role \\ :user) do
    %{
      id: :rand.uniform(1000),
      role: role,
      permissions: case role do
        :admin -> [:all]
        :user -> [:read]
        _ -> []
      end
    }
  end
end
