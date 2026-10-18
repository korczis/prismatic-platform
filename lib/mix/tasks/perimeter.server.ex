defmodule Mix.Tasks.Perimeter.Server do
  @shortdoc "Starts Prismatic Perimeter Web server in isolation (port 4001)"
  @moduledoc """
  Starts ONLY the Prismatic Perimeter Web application for development.

  ## Usage

      mix perimeter.server

  This task:

    - Sets PRISMATIC_PRODUCT=perimeter for product isolation
    - Sets PORT=4001 (perimeter default port)
    - Starts ONLY prismatic_perimeter_web
    - Does NOT boot other umbrella apps (Sparkline, MCP, etc.)

  ## Environment Variables

  The following environment variables are automatically set:

    - PRISMATIC_PRODUCT=perimeter (enables product isolation)
    - PORT=4001                   (perimeter default port)
    - MIX_ENV=dev                 (development environment)

  ## Endpoints

  Once started, the following endpoints are available:

    - http://localhost:4001/perimeter         (Main dashboard)
    - http://localhost:4001/api/perimeter/*   (REST API)
    - http://localhost:4001/api/perimeter/swagger (Swagger UI)

  ## Example

      $ mix perimeter.server
      [info] Setting up Perimeter-only development environment...
      [info] Prismatic MCP disabled for development
      [info] Starting Prismatic Perimeter Web on http://localhost:4001
      [info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.10.0 at 127.0.0.1:4001 (http)

  """

  use Mix.Task

  @requirements ["compile"]

  @impl true
  def run(_args) do
    # Mark that we're running through a product task
    System.put_env("_PRODUCT_TASK_RUNNING", "true")

    # Use the helper to set up the environment
    # SEAL:CODE_INJECTION_OK - fixed, repository-local helper path; developer-invoked mix task
    Code.require_file("lib/mix/tasks/helpers/product_isolation_helper.ex")
    Mix.Tasks.Helpers.ProductIsolationHelper.setup_product_environment(:perimeter, 4001)

    Mix.shell().info("[info] Starting Prismatic Perimeter Web on http://localhost:4001")
    Mix.shell().info("[info] Using ProductGate isolation to prevent other apps from starting")

    # Use mix phx.server task - ProductGate and endpoint config handle isolation
    Mix.Task.run("phx.server", [])

    Mix.shell().info("""

    [info] Perimeter server started successfully!

    Available endpoints:
      • Dashboard:  http://localhost:4001/perimeter
      • REST API:   http://localhost:4001/api/perimeter/openapi.json
      • Swagger UI: http://localhost:4001/api/perimeter/swagger

    Press Ctrl+C twice to stop the server.
    """)

    # Keep the process running indefinitely
    receive do
    end
  end
end
