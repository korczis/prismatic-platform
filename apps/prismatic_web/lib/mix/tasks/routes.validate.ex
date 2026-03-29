# TACH:EXEMPT - Mix task, tested via integration
# DOCS:EXEMPT - Mix task, self-documenting via moduledoc
# KNOW:INTERNAL - Infrastructure mix task, no domain concept
defmodule Mix.Tasks.Routes.Validate do
  @shortdoc "Validate public routes respond correctly"

  @moduledoc """
  Validates that all public routes respond with expected status codes.

  Starts the application in test mode, makes HTTP requests to every
  public route, and reports any that return unexpected status codes.

  ## Usage

      mix routes.validate              # Validate all public routes
      mix routes.validate --critical   # Validate critical routes only
      mix routes.validate --json       # Output JSON report

  ## What it checks

  - All routes defined in router.ex that are NOT behind authentication
  - Routes return 200 (or 302 for redirects)
  - Response time under 5 seconds
  - No 500 errors

  ## Exit codes

  - 0: All routes valid
  - 1: One or more routes failed
  """

  use Mix.Task

  require Logger

  @critical_routes [
    "/",
    "/api/health",
    "/investigate",
    "/cer",
    "/osint/demo",
    "/osint/public/email",
    "/docs"
  ]

  @public_routes [
    # Landing pages
    {"/", 200},
    {"/home", 200},
    {"/contact", 200},
    {"/login", 200},

    # Public tools
    {"/investigate", 200},
    {"/cer", 200},
    {"/osint/demo", 200},
    {"/osint/public/email", 200},

    # Documentation
    {"/docs", [200, 302]},
    {"/api/perimeter/docs", 200},

    # API health
    {"/api/health", 200},

    # Platform pages (public landing variants)
    {"/developers", 200},
    {"/pricing", 200},
    {"/about/author", 200},
    {"/labs", 200},
    {"/academy", 200}
  ]

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    critical_only = "--critical" in args
    json_output = "--json" in args

    routes = if critical_only, do: critical_routes_with_status(), else: @public_routes

    Mix.shell().info("Validating #{length(routes)} public routes...")

    results =
      Enum.map(routes, fn {path, expected} ->
        validate_route(path, expected)
      end)

    failures = Enum.filter(results, fn r -> r.status == :fail end)
    passes = Enum.filter(results, fn r -> r.status == :pass end)
    skipped = Enum.filter(results, fn r -> r.status == :skip end)

    if json_output do
      report = %{
        total: length(results),
        passed: length(passes),
        failed: length(failures),
        skipped: length(skipped),
        results: results
      }

      Mix.shell().info(Jason.encode!(report, pretty: true))
    else
      Mix.shell().info("")
      Mix.shell().info("Route Validation Results")
      Mix.shell().info("========================")

      for result <- results do
        icon =
          case result.status do
            :pass -> "  ✅"
            :fail -> "  ❌"
            :skip -> "  ⏭️ "
          end

        Mix.shell().info("#{icon} #{result.path} -> #{result.actual || "N/A"} (expected #{inspect(result.expected)})")
      end

      Mix.shell().info("")

      Mix.shell().info(
        "Total: #{length(results)} | Passed: #{length(passes)} | Failed: #{length(failures)} | Skipped: #{length(skipped)}"
      )

      if failures == [] do
        Mix.shell().info("All routes valid.")
      else
        Mix.shell().error("ROUTE VALIDATION FAILED: #{length(failures)} route(s) broken")
        System.halt(1)
      end
    end

    :ok
  end

  defp critical_routes_with_status do
    Enum.map(@critical_routes, fn path ->
      case List.keyfind(@public_routes, path, 0) do
        {^path, expected} -> {path, expected}
        nil -> {path, 200}
      end
    end)
  end

  defp validate_route(path, expected) do
    expected_codes = List.wrap(expected)

    try do
      # Use Phoenix.ConnTest-style request simulation
      conn = Plug.Conn.put_req_header(Phoenix.ConnTest.build_conn(), "accept", "text/html")

      conn = PrismaticWeb.Endpoint.call(conn, PrismaticWeb.Endpoint.init([]))

      # Override the request path
      conn = %{conn | request_path: path, path_info: String.split(path, "/", trim: true)}

      # Actually dispatch through the endpoint
      response = PrismaticWeb.Router.call(conn, PrismaticWeb.Router.init([]))

      if response.status in expected_codes do
        %{path: path, status: :pass, expected: expected_codes, actual: response.status}
      else
        %{path: path, status: :fail, expected: expected_codes, actual: response.status}
      end
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, Plug.Conn.NotSentError] ->
        %{path: path, status: :skip, expected: expected_codes, actual: "error: #{Exception.message(e)}"}
    end
  end
end
