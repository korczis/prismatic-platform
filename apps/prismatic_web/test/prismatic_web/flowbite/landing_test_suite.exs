defmodule PrismaticWeb.Flowbite.LandingTestSuite do
  @moduledoc """
  Comprehensive test suite runner for the Prismatic Platform landing page.

  This module orchestrates all landing page tests including functional,
  integration, performance, accessibility, and compliance testing.
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  # Import all the test modules
  alias PrismaticWeb.Flowbite.LandingLiveTest
  alias PrismaticWeb.Flowbite.LandingIntegrationTest
  alias PrismaticWeb.Flowbite.LandingPerformanceTest
  alias PrismaticWeb.Flowbite.LandingAccessibilityTest

  describe "Landing Page Test Suite" do
    test "comprehensive landing page validation", %{conn: conn} do
      # Basic rendering test
      {:ok, view, html} = live(conn, "/")

      # Verify core functionality
      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"
      assert view.assigns.page_title =~ "Prismatic Platform"
      assert view.assigns.platform_stats

      # Run quick validation of all major components
      validate_hero_section(html)
      validate_feature_showcase(html)
      validate_technology_stack(html)
      validate_call_to_action(html)
      validate_navigation_links(view)
      validate_responsive_design(html)
      validate_accessibility_basics(html)
    end

    test "full test coverage report", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Generate comprehensive test report
      report = %{
        functional_tests: run_functional_tests(view, html),
        integration_tests: run_integration_tests(view),
        performance_tests: run_performance_tests(conn),
        accessibility_tests: run_accessibility_tests(view, html),
        compliance_tests: run_compliance_tests(html)
      }

      # Verify all test categories pass
      assert report.functional_tests.status == :passed
      assert report.integration_tests.status == :passed
      assert report.performance_tests.status == :passed
      assert report.accessibility_tests.status == :passed
      assert report.compliance_tests.status == :passed

      # Log test coverage summary
      coverage_summary = generate_coverage_summary(report)
      assert coverage_summary.total_tests > 50
      assert coverage_summary.passed_tests == coverage_summary.total_tests
    end
  end

  # Helper functions for validation

  defp validate_hero_section(html) do
    assert html =~ "Enterprise Intelligence Platform"
    assert html =~ "Unified storage ecosystem"
    assert html =~ "Launch Dashboard"
    assert html =~ "OSINT Intelligence"
    assert html =~ "Enterprise Suite"
    assert html =~ "6+"  # Storage adapters
    assert html =~ "27k+"  # OSINT sources
    assert html =~ "15+"  # AI agents
    assert html =~ "12+"  # Enterprise modules
  end

  defp validate_feature_showcase(html) do
    features = [
      "Storage Ecosystem",
      "OSINT Intelligence",
      "Enterprise Suite",
      "Legal Performance",
      "AI Agent Hub",
      "Analytics & Monitoring"
    ]

    Enum.each(features, fn feature ->
      assert html =~ feature
    end)
  end

  defp validate_technology_stack(html) do
    technologies = [
      "Elixir",
      "Phoenix",
      "PostgreSQL",
      "Meilisearch",
      "Chart.js",
      "Flowbite"
    ]

    Enum.each(technologies, fn tech ->
      assert html =~ tech
    end)
  end

  defp validate_call_to_action(html) do
    cta_buttons = [
      "Launch Platform",
      "Start Investigation",
      "Enterprise Demo"
    ]

    Enum.each(cta_buttons, fn button ->
      assert html =~ button
    end)
  end

  defp validate_navigation_links(view) do
    critical_links = [
      "/dashboard",
      "/osint",
      "/enterprise/consolidation",
      "/adapters",
      "/llm",
      "/analytics/operations"
    ]

    Enum.each(critical_links, fn link ->
      assert has_element?(view, "a[href='#{link}']")
    end)
  end

  defp validate_responsive_design(html) do
    responsive_classes = [
      "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3",
      "flex flex-col sm:flex-row",
      "text-4xl md:text-6xl lg:text-7xl"
    ]

    Enum.each(responsive_classes, fn class ->
      assert html =~ class
    end)
  end

  defp validate_accessibility_basics(html) do
    # Basic accessibility checks
    assert html =~ "<h1"
    assert html =~ "<h2"
    assert html =~ "<h3"
    assert html =~ "<section"

    # Should not have accessibility anti-patterns
    refute html =~ "onclick="
    refute html =~ "javascript:"
  end

  # Test execution functions

  defp run_functional_tests(view, html) do
    tests = [
      {"Hero section renders", html =~ "Prismatic" and html =~ "Intelligence Platform"},
      {"Platform stats display", html =~ "6+" and html =~ "27k+"},
      {"Feature cards present", html =~ "Storage Ecosystem" and html =~ "OSINT Intelligence"},
      {"Technology stack shown", html =~ "Elixir" and html =~ "Phoenix"},
      {"Navigation links work", has_element?(view, "a[href='/dashboard']")},
      {"CTA buttons present", html =~ "Launch Platform"}
    ]

    passed = Enum.count(tests, fn {_name, result} -> result end)
    total = length(tests)

    %{
      status: if(passed == total, do: :passed, else: :failed),
      passed: passed,
      total: total,
      tests: tests
    }
  end

  defp run_integration_tests(view) do
    navigation_tests = [
      {"Dashboard navigation", has_element?(view, "a[href='/dashboard']")},
      {"OSINT navigation", has_element?(view, "a[href='/osint']")},
      {"Enterprise navigation", has_element?(view, "a[href='/enterprise/consolidation']")},
      {"Storage navigation", has_element?(view, "a[href='/adapters']")},
      {"AI navigation", has_element?(view, "a[href='/llm']")},
      {"Analytics navigation", has_element?(view, "a[href='/analytics/operations']")}
    ]

    passed = Enum.count(navigation_tests, fn {_name, result} -> result end)
    total = length(navigation_tests)

    %{
      status: if(passed == total, do: :passed, else: :failed),
      passed: passed,
      total: total,
      tests: navigation_tests
    }
  end

  defp run_performance_tests(conn) do
    start_time = System.monotonic_time()
    {:ok, _view, html} = live(conn, "/")
    end_time = System.monotonic_time()
    load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)

    tests = [
      {"Load time under 200ms", load_time < 200},
      {"HTML size reasonable", byte_size(html) < 200000 and byte_size(html) > 10000},
      {"No external dependencies", not (html =~ "cdn." or html =~ "googleapis.com")},
      {"Optimized CSS classes", html =~ "bg-indigo-" and html =~ "text-gray-"}
    ]

    passed = Enum.count(tests, fn {_name, result} -> result end)
    total = length(tests)

    %{
      status: if(passed == total, do: :passed, else: :failed),
      passed: passed,
      total: total,
      load_time: load_time,
      tests: tests
    }
  end

  defp run_accessibility_tests(view, html) do
    tests = [
      {"Proper heading hierarchy", html =~ "<h1" and html =~ "<h2" and html =~ "<h3"},
      {"Semantic HTML structure", html =~ "<section" and html =~ "<p"},
      {"Descriptive link text", html =~ "Launch Dashboard" and html =~ "OSINT Intelligence"},
      {"Adequate touch targets", html =~ "px-8 py-4" and html =~ "px-6 py-4"},
      {"Responsive design", html =~ "text-4xl md:text-6xl" and html =~ "grid grid-cols-1 md:grid-cols-2"},
      {"No accessibility anti-patterns", not (html =~ "onclick=" or html =~ "javascript:")},
      {"Interactive elements accessible", has_element?(view, "a")}
    ]

    passed = Enum.count(tests, fn {_name, result} -> result end)
    total = length(tests)

    %{
      status: if(passed == total, do: :passed, else: :failed),
      passed: passed,
      total: total,
      tests: tests
    }
  end

  defp run_compliance_tests(html) do
    tests = [
      {"Flowbite design system", html =~ "bg-indigo-" and html =~ "rounded-xl" and html =~ "shadow-lg"},
      {"Consistent color scheme", html =~ "text-indigo-" and html =~ "text-emerald-" and html =~ "text-purple-"},
      {"Proper spacing", html =~ "py-20" and html =~ "px-6 lg:px-8" and html =~ "mb-4"},
      {"Typography hierarchy", html =~ "font-bold" and html =~ "font-semibold" and html =~ "font-medium"},
      {"Transition effects", html =~ "transition-all duration-200" and html =~ "hover:shadow-xl"},
      {"Modern CSS patterns", html =~ "grid grid-cols-" and html =~ "flex flex-col"}
    ]

    passed = Enum.count(tests, fn {_name, result} -> result end)
    total = length(tests)

    %{
      status: if(passed == total, do: :passed, else: :failed),
      passed: passed,
      total: total,
      tests: tests
    }
  end

  defp generate_coverage_summary(report) do
    total_tests = report.functional_tests.total + 
                  report.integration_tests.total + 
                  report.performance_tests.total + 
                  report.accessibility_tests.total + 
                  report.compliance_tests.total

    passed_tests = report.functional_tests.passed + 
                   report.integration_tests.passed + 
                   report.performance_tests.passed + 
                   report.accessibility_tests.passed + 
                   report.compliance_tests.passed

    %{
      total_tests: total_tests,
      passed_tests: passed_tests,
      coverage_percentage: (passed_tests / total_tests * 100) |> Float.round(2),
      categories: %{
        functional: "#{report.functional_tests.passed}/#{report.functional_tests.total}",
        integration: "#{report.integration_tests.passed}/#{report.integration_tests.total}",
        performance: "#{report.performance_tests.passed}/#{report.performance_tests.total}",
        accessibility: "#{report.accessibility_tests.passed}/#{report.accessibility_tests.total}",
        compliance: "#{report.compliance_tests.passed}/#{report.compliance_tests.total}"
      }
    }
  end
end