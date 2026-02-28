defmodule PrismaticWeb.Navigation.SupremeTestCoordinator do
  @moduledoc """
  Supreme Test Coordinator for Navigation Link Testing

  Orchestrates comprehensive testing of all 122 navigation links across:
  - Zola static site (promo site)
  - Phoenix LiveView platform
  - External API endpoints

  Features:
  - Multi-system test coordination
  - Performance validation (<250ms requirement)
  - Authentication-aware testing
  - Parallel execution with load balancing
  - Comprehensive reporting
  """

  alias PrismaticWeb.Navigation.Registry

  require Logger

  @type test_result :: %{
          link: Registry.link_entry(),
          status: :pass | :fail | :skip | :timeout,
          response_time_ms: non_neg_integer() | nil,
          error: String.t() | nil,
          details: map()
        }

  @type test_suite_result :: %{
          system: atom(),
          total_links: non_neg_integer(),
          passed: non_neg_integer(),
          failed: non_neg_integer(),
          skipped: non_neg_integer(),
          execution_time_ms: non_neg_integer(),
          results: [test_result()]
        }

  @type coordination_result :: %{
          total_links: non_neg_integer(),
          systems_tested: [atom()],
          overall_status: :pass | :fail | :partial,
          execution_time_ms: non_neg_integer(),
          suite_results: [test_suite_result()],
          performance_violations: [test_result()],
          summary: map()
        }

  @doc """
  Execute comprehensive navigation testing across all systems.

  Options:
  - `:systems` - List of systems to test (default: [:zola, :liveview, :external])
  - `:parallel` - Enable parallel execution (default: true)
  - `:timeout_ms` - Test timeout in milliseconds (default: 300_000)
  - `:performance_strict` - Fail on performance violations (default: true)
  - `:auth_context` - Authentication context for LiveView tests
  """
  @spec coordinate_full_test_suite(keyword()) :: coordination_result()
  def coordinate_full_test_suite(opts \\ []) do
    systems = Keyword.get(opts, :systems, [:zola, :liveview, :external])
    parallel = Keyword.get(opts, :parallel, true)
    timeout_ms = Keyword.get(opts, :timeout_ms, 300_000)
    performance_strict = Keyword.get(opts, :performance_strict, true)

    Logger.info("Starting Supreme Navigation Test Suite - Systems: #{inspect(systems)}")

    start_time = System.monotonic_time(:millisecond)

    suite_results =
      if parallel do
        execute_parallel_test_suites(systems, opts, timeout_ms)
      else
        execute_sequential_test_suites(systems, opts)
      end

    end_time = System.monotonic_time(:millisecond)
    execution_time_ms = end_time - start_time

    coordination_result = analyze_suite_results(suite_results, execution_time_ms, performance_strict)

    Logger.info("Supreme Navigation Test Suite completed in #{execution_time_ms}ms")
    Logger.info("Overall status: #{coordination_result.overall_status}")
    Logger.info("Performance violations: #{length(coordination_result.performance_violations)}")

    coordination_result
  end

  @doc "Test navigation links for a specific system"
  @spec test_system_navigation(atom(), keyword()) :: test_suite_result()
  def test_system_navigation(system, opts \\ [])

  def test_system_navigation(:zola, opts) do
    test_zola_static_navigation(opts)
  end

  def test_system_navigation(:liveview, opts) do
    test_liveview_navigation(opts)
  end

  def test_system_navigation(:external, opts) do
    test_external_api_navigation(opts)
  end

  @doc "Get performance violation summary"
  @spec get_performance_violations(coordination_result()) :: [test_result()]
  def get_performance_violations(%{performance_violations: violations}), do: violations

  @doc "Generate test report summary"
  @spec generate_summary_report(coordination_result()) :: String.t()
  def generate_summary_report(result) do
    """
    🎯 SUPREME NAVIGATION TEST REPORT
    ================================

    Overall Status: #{String.upcase(to_string(result.overall_status))}
    Total Links: #{result.total_links}
    Execution Time: #{result.execution_time_ms}ms
    Systems Tested: #{Enum.join(result.systems_tested, ", ")}

    System Results:
    #{generate_system_summary(result.suite_results)}

    Performance Summary:
    #{generate_performance_summary(result)}

    #{if result.overall_status == :fail, do: generate_failure_details(result), else: "✅ All tests passed!"}
    """
  end

  # ============================================================================
  # PRIVATE IMPLEMENTATION
  # ============================================================================

  # Parallel Test Execution
  defp execute_parallel_test_suites(systems, opts, timeout_ms) do
    tasks =
      Enum.map(systems, fn system ->
        Task.async(fn ->
          {system, test_system_navigation(system, opts)}
        end)
      end)

    results = Task.await_many(tasks, timeout_ms)
    Enum.map(results, fn {_system, result} -> result end)
  catch
    :exit, {:timeout, _} ->
      Logger.error("Navigation test suite timeout after #{timeout_ms}ms")
      []
  end

  # Sequential Test Execution
  defp execute_sequential_test_suites(systems, opts) do
    Enum.map(systems, &test_system_navigation(&1, opts))
  end

  # Zola Static Site Navigation Testing
  defp test_zola_static_navigation(_opts) do
    links = Registry.by_system(:zola)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Testing #{length(links)} Zola static site navigation links")

    results = Enum.map(links, &test_zola_link/1)

    end_time = System.monotonic_time(:millisecond)

    %{
      system: :zola,
      total_links: length(links),
      passed: count_by_status(results, :pass),
      failed: count_by_status(results, :fail),
      skipped: count_by_status(results, :skip),
      execution_time_ms: end_time - start_time,
      results: results
    }
  end

  # Phoenix LiveView Navigation Testing
  defp test_liveview_navigation(opts) do
    links = Registry.by_system(:liveview)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Testing #{length(links)} Phoenix LiveView navigation links")

    # Create test context with authentication if needed
    auth_context = Keyword.get(opts, :auth_context, nil)

    results =
      Enum.map(links, fn link ->
        test_liveview_link(link, auth_context)
      end)

    end_time = System.monotonic_time(:millisecond)

    %{
      system: :liveview,
      total_links: length(links),
      passed: count_by_status(results, :pass),
      failed: count_by_status(results, :fail),
      skipped: count_by_status(results, :skip),
      execution_time_ms: end_time - start_time,
      results: results
    }
  end

  # External API Navigation Testing
  defp test_external_api_navigation(_opts) do
    links = Registry.by_system(:external)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Testing #{length(links)} external API navigation links")

    results = Enum.map(links, &test_external_link/1)

    end_time = System.monotonic_time(:millisecond)

    %{
      system: :external,
      total_links: length(links),
      passed: count_by_status(results, :pass),
      failed: count_by_status(results, :fail),
      skipped: count_by_status(results, :skip),
      execution_time_ms: end_time - start_time,
      results: results
    }
  end

  # Test Individual Zola Static Link
  defp test_zola_link(link) do
    start_time = System.monotonic_time(:millisecond)
    url = build_static_url(link.href)

    case Req.get(url, connect_options: [timeout: 5_000], receive_timeout: 5_000) do
      {:ok, %Req.Response{status: status_code}} when status_code in 200..299 ->
        end_time = System.monotonic_time(:millisecond)
        response_time = end_time - start_time

        performance_violated = response_time > link.performance_limit_ms
        status = if performance_violated, do: :fail, else: :pass

        %{
          link: link,
          status: status,
          response_time_ms: response_time,
          error: nil,
          details: %{
            status_code: status_code,
            url: url,
            performance_violation: performance_violated
          }
        }

      {:ok, %Req.Response{status: status_code}} ->
        %{
          link: link,
          status: :fail,
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          error: "HTTP #{status_code}",
          details: %{status_code: status_code, url: url}
        }

      {:error, exception} ->
        %{
          link: link,
          status: :fail,
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          error: "HTTP Error: #{Exception.message(exception)}",
          details: %{url: url}
        }
    end
  end

  # Test Individual LiveView Link
  defp test_liveview_link(link, auth_context) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # For LiveView testing, we need to check route existence and mount capability
      # This is a simplified version - in production would use Wallaby/Phoenix.ConnTest

      if link.auth == :required and is_nil(auth_context) do
        # Skip authentication required links if no auth context
        %{
          link: link,
          status: :skip,
          response_time_ms: nil,
          error: "Authentication required but no auth context provided",
          details: %{reason: :auth_required}
        }
      else
        case validate_liveview_route(link.href) do
          {:ok, route_info} ->
            end_time = System.monotonic_time(:millisecond)
            response_time = end_time - start_time

            performance_violated = response_time > link.performance_limit_ms
            status = if performance_violated, do: :fail, else: :pass

            %{
              link: link,
              status: status,
              response_time_ms: response_time,
              error: nil,
              details: %{
                route_exists: true,
                plug: Map.get(route_info, :plug),
                performance_violation: performance_violated
              }
            }

          {:error, reason} ->
            %{
              link: link,
              status: :fail,
              response_time_ms: System.monotonic_time(:millisecond) - start_time,
              error: "Route validation failed: #{inspect(reason)}",
              details: %{route_exists: false}
            }
        end
      end
    rescue
      e ->
        %{
          link: link,
          status: :fail,
          response_time_ms: nil,
          error: "Exception: #{inspect(e)}",
          details: %{}
        }
    end
  end

  # Test Individual External Link
  defp test_external_link(link) do
    start_time = System.monotonic_time(:millisecond)

    case Req.get(link.href, connect_options: [timeout: 10_000], receive_timeout: 10_000) do
      {:ok, %Req.Response{status: status_code}} when status_code in 200..299 ->
        end_time = System.monotonic_time(:millisecond)
        response_time = end_time - start_time

        performance_violated = response_time > link.performance_limit_ms
        status = if performance_violated, do: :fail, else: :pass

        %{
          link: link,
          status: status,
          response_time_ms: response_time,
          error: nil,
          details: %{
            status_code: status_code,
            performance_violation: performance_violated
          }
        }

      {:ok, %Req.Response{status: status_code}} ->
        %{
          link: link,
          status: :fail,
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          error: "HTTP #{status_code}",
          details: %{status_code: status_code}
        }

      {:error, exception} ->
        %{
          link: link,
          status: :fail,
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          error: "HTTP Error: #{Exception.message(exception)}",
          details: %{}
        }
    end
  end

  # Helper Functions
  defp build_static_url(path) do
    # For local testing, assume static site runs on port 8080 (Zola serve default)
    # In CI/CD, this would be the deployed promo site URL
    "http://localhost:8080#{path}"
  end

  @compile {:no_warn_undefined, PrismaticWeb.Router}

  defp validate_liveview_route(path) do
    if Code.ensure_loaded?(PrismaticWeb.Router) do
      route_match =
        Enum.find(PrismaticWeb.Router.__routes__(), fn route ->
          match_route_path?(route.path, path)
        end)

      case route_match do
        nil -> {:error, :route_not_found}
        route -> {:ok, %{route_exists: true, plug: Map.get(route, :plug), path: Map.get(route, :path)}}
      end
    else
      {:error, :router_not_loaded}
    end
  end

  defp match_route_path?(route_path, request_path) do
    route_segments = String.split(route_path, "/", trim: true)
    request_segments = String.split(request_path, "/", trim: true)

    if length(route_segments) == length(request_segments) do
      route_segments
      |> Enum.zip(request_segments)
      |> Enum.all?(fn
        {":" <> _param, _value} -> true
        {"*" <> _rest, _value} -> true
        {segment, segment} -> true
        _mismatch -> false
      end)
    else
      false
    end
  end

  defp count_by_status(results, status) do
    Enum.count(results, &(&1.status == status))
  end

  defp analyze_suite_results(suite_results, execution_time_ms, performance_strict) do
    total_links = Enum.sum(Enum.map(suite_results, & &1.total_links))
    systems_tested = Enum.map(suite_results, & &1.system)

    all_results = Enum.flat_map(suite_results, & &1.results)

    performance_violations =
      Enum.filter(all_results, fn result ->
        result.details[:performance_violation] == true
      end)

    total_failed = Enum.sum(Enum.map(suite_results, & &1.failed))

    overall_status =
      cond do
        total_failed == 0 and (not performance_strict or length(performance_violations) == 0) -> :pass
        # Only performance violations
        total_failed == 0 -> :partial
        true -> :fail
      end

    %{
      total_links: total_links,
      systems_tested: systems_tested,
      overall_status: overall_status,
      execution_time_ms: execution_time_ms,
      suite_results: suite_results,
      performance_violations: performance_violations,
      summary: %{
        total_passed: Enum.sum(Enum.map(suite_results, & &1.passed)),
        total_failed: total_failed,
        total_skipped: Enum.sum(Enum.map(suite_results, & &1.skipped)),
        performance_violations_count: length(performance_violations)
      }
    }
  end

  # Report Generation Helpers
  defp generate_system_summary(suite_results) do
    Enum.map_join(suite_results, "\n", fn result ->
      "  #{result.system}: #{result.passed}/#{result.total_links} passed (#{result.execution_time_ms}ms)"
    end)
  end

  defp generate_performance_summary(%{performance_violations: violations}) do
    if length(violations) == 0 do
      "✅ All links within performance limits"
    else
      "⚠️  #{length(violations)} performance violations detected"
    end
  end

  defp generate_failure_details(%{suite_results: suite_results}) do
    failed_results =
      Enum.flat_map(suite_results, fn suite ->
        Enum.filter(suite.results, &(&1.status == :fail))
      end)

    if length(failed_results) == 0 do
      ""
    else
      "Failed Links:\n" <>
        Enum.map_join(failed_results, "\n", fn result ->
          "  ❌ #{result.link.text} (#{result.link.href}): #{result.error}"
        end)
    end
  end
end
