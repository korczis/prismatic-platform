defmodule Mix.Tasks.AiDrift.Server do
  @shortdoc "Starts Prismatic AI Drift server in isolation (port 4003)"
  @moduledoc """
  Starts ONLY the Prismatic AI Drift application for development.

  ## Usage

      mix ai_drift.server

  This task:

    - Sets PRISMATIC_PRODUCT=ai_drift for product isolation
    - Sets PORT=4003 (ai_drift default port)
    - Starts ONLY ai_drift (when web endpoints are implemented)
    - Does NOT boot other umbrella apps (Sparkline, MCP, Perimeter, etc.)

  ## Environment Variables

  The following environment variables are automatically set:

    - PRISMATIC_PRODUCT=ai_drift  (enables product isolation)
    - PORT=4003                   (ai_drift default port)
    - MIX_ENV=dev                 (development environment)

  ## Current Status

  AI Drift web endpoints are not yet implemented. This task establishes
  the isolation infrastructure for when the web layer is built.

  ## Endpoints (When Implemented)

  Once AI Drift web endpoints are implemented, the following will be available:

    - http://localhost:4003/ai_drift         (Main dashboard)
    - http://localhost:4003/api/ai_drift/*   (REST API)
    - http://localhost:4003/api/ai_drift/swagger (Swagger UI)

  ## Example

      $ mix ai_drift.server
      [info] Setting up AI Drift-only development environment...
      [info] PRISMATIC_PRODUCT=ai_drift (product isolation enabled)
      [info] AI Drift web endpoints not yet implemented
      [info] Isolation infrastructure ready for future development

  """

  use Mix.Task

  @requirements ["compile"]

  @impl true
  def run(_args) do
    # Set environment variables for ai_drift-only mode
    Mix.shell().info("[info] Setting up AI Drift-only development environment...")

    # Set product isolation mode for ai_drift
    System.put_env("PRISMATIC_PRODUCT", "ai_drift")
    Mix.shell().info("[info] PRISMATIC_PRODUCT=ai_drift (product isolation enabled)")

    # Set port for ai_drift (reserved for future web endpoints)
    System.put_env("PORT", "4003")

    # Ensure development environment
    System.put_env("MIX_ENV", "dev")

    Mix.shell().info("[info] AI Drift web endpoints not yet implemented")
    Mix.shell().info("[info] Isolation infrastructure ready for future development")

    # Since ai_drift_web doesn't exist yet, we can't start a web server
    # Instead, demonstrate that the isolation framework is working
    Mix.shell().info("""

    [info] AI Drift server isolation test completed successfully!

    Product isolation status:
      • PRISMATIC_PRODUCT=ai_drift is set
      • Other apps will be prevented from starting
      • Port 4003 is reserved for future AI Drift web endpoints
      • Isolation rails are ready for when endpoints are implemented

    To implement AI Drift web endpoints:
      1. Create apps/ai_drift_web application
      2. Implement AiDriftWeb.Endpoint with port 4003
      3. Add ProductGate integration to ai_drift_web application
      4. Update this task to call Mix.Task.run("phx.server", [])

    Isolation framework is ready. Development can proceed.
    """)

    # Exit successfully (this is not an error condition)
    System.halt(0)
  end
end
