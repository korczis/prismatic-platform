# TACH:EXEMPT - Smoke test covering all simulation/demo routes
defmodule PrismaticWeb.RouteSmokeTest do
  @moduledoc """
  Smoke tests for all public and hub routes.
  Tests that routes return non-500 HTTP status codes.
  """
  use PrismaticWeb.ConnCase, async: false

  @moduletag :smoke

  @public_routes [
    "/",
    "/home",
    "/health",
    "/health/live",
    "/health/ready",
    "/api/version",
    "/sitemap.xml",
    "/metrics",
    "/glossary",
    "/blog",
    "/developers",
    "/sdk",
    "/commands",
    "/contact",
    "/executive",
    "/osint-dossier",
    "/corporate-dd",
    "/hr-screening",
    "/login",
    "/labs",
    "/labs/experiments",
    "/labs/glossary",
    "/investigate",
    "/osint/demo",
    "/osint/public/email",
    "/cer"
  ]

  @hub_routes [
    "/hub/academy",
    "/hub/dd",
    "/hub/dashboard",
    "/hub/intelligence",
    "/hub/observability",
    "/hub/blackboard",
    "/hub/blackboard/frames",
    "/hub/blackboard/docs",
    "/hub/llm",
    "/hub/llm/models",
    "/hub/llm/prompts",
    "/hub/adapters",
    "/hub/billing",
    "/hub/releases",
    "/hub/perimeter",
    "/hub/perimeter/easm",
    "/hub/visitor-intelligence",
    "/hub/mycelial/dashboard",
    "/hub/mycelial/living",
    "/hub/mycelial/network",
    "/hub/mycelial/bridge",
    "/hub/telemetry/dashboard",
    "/hub/orchestrator/dashboard",
    "/hub/core/adaptive-system",
    "/hub/core/evolution-control",
    "/hub/core/quantum-optimizer",
    "/hub/core/system-control",
    "/hub/evo_stats",
    "/hub/analytics/dashboard",
    "/hub/analytics/golden-path",
    "/hub/customer-discovery",
    "/hub/knowledge/search",
    "/hub/demo-run",
    "/hub/singularity",
    "/hub/voice-test",
    "/hub/audio/live",
    "/hub/chat",
    "/hub/prompt-ide",
    "/hub/ide",
    "/hub/flowbite-ai",
    "/hub/llm/dashboard",
    "/hub/llm/control",
    "/hub/llm/manager",
    "/hub/llm/hub",
    "/hub/prompts",
    "/hub/queue/dashboard",
    "/hub/intelligence/fusion",
    "/hub/investigation-pipeline",
    "/hub/cer/dashboard",
    "/hub/ai-sales-acceleration",
    "/hub/manipulation/dashboard",
    "/hub/demo/end-to-end",
    "/hub/labs/executor"
  ]

  describe "public routes return 200" do
    for route <- @public_routes do
      @tag :smoke
      test "GET #{route}", %{conn: conn} do
        conn = get(conn, unquote(route))
        assert conn.status == 200, "#{unquote(route)} returned #{conn.status}"
      end
    end
  end

  describe "hub routes return non-500" do
    for route <- @hub_routes do
      @tag :smoke
      test "GET #{route}", %{conn: conn} do
        conn = get(conn, unquote(route))
        assert conn.status != 500, "#{unquote(route)} returned 500"
      end
    end
  end
end
