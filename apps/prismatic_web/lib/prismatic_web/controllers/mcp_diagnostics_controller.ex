defmodule PrismaticWeb.MCPDiagnosticsController do
  @moduledoc """
  MCP Diagnostics Controller - System health and diagnostics endpoints.

  Provides endpoints for:
  - Compilation diagnostics
  - Credo static analysis
  - Test execution
  - Route introspection and coverage
  - Health checks

  All endpoints emit telemetry events and save diagnostic results to disk.
  """

  use PrismaticWeb, :controller

  import PrismaticWeb.MCP.Auth
  import PrismaticWeb.MCP.Helpers
  import PrismaticWeb.MCP.Telemetry

  alias Prismatic.Healing.Planner
  alias Prismatic.McpRunner

  require Logger

  # Plugs from shared Auth module
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp

  @doc """
  Runs compilation diagnostics on the entire codebase.

  Returns compilation warnings, errors, and overall status.
  Results are ingested into the Healing Planner for self-healing.

  ## Example Response

      {
        "status": "success",
        "data": {
          "warnings": [...],
          "errors": [...],
          "duration_ms": 2341
        }
      }
  """
  @spec compile_scan(term(), term()) :: term()
  def compile_scan(conn, _params) do
    with_telemetry(:compile_scan, %{caller: get_caller_info(conn)}, fn ->
      case McpRunner.run_command(:compile, timeout: 30_000) do
        {:ok, data} = result ->
          save_diag("compile", data)
          Planner.ingest_compile(result)
          json(conn, success_response(data))

        {:error, error} ->
          save_diag("compile", %{error: error})

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("execution_error", "Compilation scan failed", %{error: error}))
      end
    end)
  end

  @doc """
  Runs Credo static analysis on the codebase.

  Returns code quality issues, suggestions, and overall score.
  Results are ingested into the Healing Planner for automated fixes.

  ## Example Response

      {
        "status": "success",
        "data": {
          "issues": [...],
          "score": 92,
          "categories": {...}
        }
      }
  """
  @spec credo_scan(term(), term()) :: term()
  def credo_scan(conn, _params) do
    with_telemetry(:credo_scan, %{caller: get_caller_info(conn)}, fn ->
      case McpRunner.run_command(:credo, timeout: 30_000) do
        {:ok, data} = result ->
          save_diag("credo", data)
          Planner.ingest_credo(result)
          json(conn, success_response(data))

        {:error, error} ->
          save_diag("credo", %{error: error})

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("execution_error", "Credo scan failed", %{error: error}))
      end
    end)
  end

  @doc """
  Executes the test suite and returns results.

  Runs all tests and provides detailed failure information.
  Results are ingested into the Healing Planner for test fixes.

  ## Example Response

      {
        "status": "success",
        "data": {
          "total": 1523,
          "passed": 1518,
          "failed": 5,
          "failures": [...]
        }
      }
  """
  @spec tests_run(term(), term()) :: term()
  def tests_run(conn, _params) do
    with_telemetry(:tests_run, %{caller: get_caller_info(conn)}, fn ->
      case McpRunner.run_command(:tests, timeout: 30_000) do
        {:ok, data} = result ->
          save_diag("tests", data)
          Planner.ingest_tests(result)
          json(conn, success_response(data))

        {:error, error} ->
          save_diag("tests", %{error: error})

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("execution_error", "Test execution failed", %{error: error}))
      end
    end)
  end

  @doc """
  Returns a snapshot of all routes in the application.

  Uses Phoenix Router introspection for instant response.

  ## Example Response

      {
        "status": "success",
        "data": {
          "generated_at": "2025-10-24T12:00:00Z",
          "total_routes": 147,
          "routes": [
            {
              "verb": "GET",
              "path": "/api/health",
              "controller": "HealthController",
              "action": "index",
              "helper": "health_path"
            }
          ]
        }
      }
  """
  @spec routes_snapshot(term(), term()) :: term()
  def routes_snapshot(conn, _params) do
    with_telemetry(:routes_snapshot, %{caller: get_caller_info(conn)}, fn ->
      routes =
        PrismaticWeb.Router
        |> Phoenix.Router.routes()
        |> Enum.map(fn route ->
          %{
            verb: route.verb |> to_string() |> String.upcase(),
            path: route.path,
            controller: route.plug |> inspect() |> String.replace("Elixir.", ""),
            action: to_string(route.plug_opts),
            helper: to_string(route.helper)
          }
        end)
        |> Enum.sort_by(& &1.path)

      snapshot = %{
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime(),
        total_routes: length(routes),
        routes: routes
      }

      save_diag("routes_snapshot", snapshot)
      json(conn, success_response(snapshot))
    end)
  end

  @doc """
  Analyzes test coverage for all routes.

  Scans test files to determine which routes have test coverage.

  ## Example Response

      {
        "status": "success",
        "data": {
          "total_routes": 147,
          "covered_routes": 132,
          "uncovered_routes": 15,
          "coverage_percentage": 89.8,
          "missing_tests": [...]
        }
      }
  """
  @spec routes_coverage(term(), term()) :: term()
  def routes_coverage(conn, _params) do
    with_telemetry(:routes_coverage, %{caller: get_caller_info(conn)}, fn ->
      routes = get_all_routes()
      test_files = find_all_test_files()
      coverage_data = analyze_coverage(routes, test_files)

      save_diag("routes_coverage", coverage_data)
      json(conn, success_response(coverage_data))
    end)
  end

  @doc """
  Provides route scaffolding analysis.

  Identifies uncovered routes and provides guidance for test generation.
  Actual file generation should use the CLI task `mix routes.scaffold`.

  ## Example Response

      {
        "status": "success",
        "data": {
          "message": "Use 'mix routes.scaffold' CLI task for file generation",
          "uncovered_routes": 15,
          "missing_tests": [...],
          "note": "HTTP endpoint provides analysis only, CLI generates files"
        }
      }
  """
  @spec routes_scaffold(term(), term()) :: term()
  def routes_scaffold(conn, _params) do
    with_telemetry(:routes_scaffold, %{caller: get_caller_info(conn)}, fn ->
      routes = get_all_routes()
      test_files = find_all_test_files()
      coverage_data = analyze_coverage(routes, test_files)

      scaffold_info = %{
        message: "Use 'mix routes.scaffold' CLI task for file generation",
        uncovered_routes: coverage_data.uncovered_routes,
        missing_tests: coverage_data.missing_tests,
        note: "HTTP endpoint provides analysis only, CLI generates files"
      }

      save_diag("routes_scaffold", scaffold_info)
      json(conn, success_response(scaffold_info))
    end)
  end

  @doc """
  Simple health check endpoint.

  Returns healthy status with current timestamp.

  ## Example Response

      {
        "status": "healthy",
        "timestamp": "2025-10-24T12:00:00Z"
      }
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    json(conn, %{
      status: "healthy",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
    })
  end

  # Private helper functions for route analysis

  defp get_all_routes do
    PrismaticWeb.Router
    |> Phoenix.Router.routes()
    |> Enum.filter(fn route ->
      not is_nil(route.plug_opts) and route.plug_opts != :not_found
    end)
    |> Enum.map(fn route ->
      controller = route.plug |> inspect() |> String.replace("Elixir.", "")
      action = to_string(route.plug_opts)

      %{
        verb: route.verb |> to_string() |> String.upcase(),
        path: route.path,
        controller: controller,
        action: action,
        test_key: "#{controller}##{action}"
      }
    end)
  end

  defp find_all_test_files do
    test_dirs = [
      "apps/prismatic_web/test",
      "test"
    ]

    test_dirs
    |> Enum.flat_map(fn dir ->
      if File.dir?(dir) do
        list_test_files_via_git(dir)
      else
        []
      end
    end)
    |> Enum.map(&File.read!/1)
  end

  defp list_test_files_via_git(base_path) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path <> "/"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, "_test.exs"))

      _ ->
        []
    end
  end

  defp analyze_coverage(routes, test_files) do
    test_content = Enum.join(test_files, "\n")

    routes_with_coverage =
      Enum.map(routes, fn route ->
        has_test =
          test_content =~ route.controller or
            test_content =~ route.action or
            test_content =~ route.path

        Map.put(route, :has_test, has_test)
      end)

    covered = Enum.count(routes_with_coverage, & &1.has_test)
    total = length(routes_with_coverage)
    percentage = if total > 0, do: Float.round(covered / total * 100, 2), else: 0.0

    missing_tests = Enum.reject(routes_with_coverage, & &1.has_test)

    %{
      total_routes: total,
      covered_routes: covered,
      uncovered_routes: total - covered,
      coverage_percentage: percentage,
      routes: routes_with_coverage,
      missing_tests: missing_tests,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
    }
  end
end
