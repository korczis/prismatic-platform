defmodule PrismaticWeb.SidebarLinksMountTest do
  @moduledoc """
  Comprehensive sidebar link mount test.

  Verifies that every sidebar link actually mounts a LiveView successfully.
  This catches routes that exist in the router but crash on mount.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 600_000

  setup %{conn: conn} do
    %{conn: conn, user: user} = register_and_log_in_user(%{conn: conn})
    %{conn: conn, user: user}
  end

  # All sidebar links extracted from app.html.heex
  @sidebar_links [
    # === INVESTIGATE ===
    {"/hub/dashboard", "Dashboard"},
    {"/hub/dd/investigate", "New Investigation"},
    {"/hub/cases", "All Cases"},
    {"/hub/dd/cases", "DD Cases"},
    {"/hub/osint/cases", "OSINT Cases"},
    {"/hub/investigations", "Investigations"},
    {"/hub/dd/entities", "Entity Registry"},
    {"/hub/czech-entities", "Czech Entities"},
    {"/hub/dd/graph", "Evidence Graph"},
    {"/hub/osint/tools", "OSINT Tools"},
    {"/hub/osint/eu/providers", "EU Providers"},
    {"/hub/osint/google-dorks", "Google Dorks"},
    {"/hub/osint/reports", "Reports"},
    # === MONITOR ===
    {"/hub/perimeter/assets", "Assets"},
    {"/hub/perimeter/easm", "EASM Dashboard"},
    {"/hub/perimeter/compliance", "Compliance"},
    {"/hub/osint/breach", "Breach Detection"},
    {"/hub/ai-drift/dashboard", "Drift Detection"},
    {"/hub/intelligence/live", "Activity Feed"},
    # === DECIDE ===
    {"/hub/enterprise/risk", "Risk Dashboard"},
    {"/hub/dd/decisions", "Decision Engine"},
    {"/hub/dd/dataroom", "DD Dataroom"},
    {"/hub/dd/capital", "Vendor Assessment"},
    {"/hub/enterprise/market", "Market Intelligence"},
    {"/hub/analytics/dashboard", "Analytics"},
    # === LEARN ===
    {"/hub/academy", "Academy"},
    {"/hub/glossary", "Glossary"},
    {"/hub/crisis/simulation-lab", "Simulation Lab"},
    {"/hub/prompts", "Prompt Library"},
    # === SYSTEM: Overview ===
    {"/hub/health-dashboard", "Health"},
    {"/hub/observability/platform", "Observability"},
    {"/hub/telemetry/dashboard", "Telemetry"},
    {"/hub/system/command-center", "Command Center"},
    # === SYSTEM: Agents ===
    {"/hub/agents", "Agent Registry"},
    {"/hub/agent-builder", "Agent Builder"},
    {"/hub/agent-monitoring", "Agent Monitoring"},
    {"/hub/societies", "Societies"},
    # === SYSTEM: Pipelines ===
    {"/hub/mcp", "MCP"},
    {"/hub/dd/pipeline", "DD Pipeline"},
    {"/hub/dd/bulk", "Bulk Processing"},
    # === SYSTEM: Knowledge ===
    {"/hub/blackboard", "Blackboard"},
    {"/hub/power-graph", "Knowledge Graph"},
    {"/hub/prolog", "Prolog Engine"},
    # === SYSTEM: LLM ===
    {"/hub/llm", "LLM Hub"},
    {"/hub/ide-revamped", "IDE"},
    {"/hub/prompt-ide", "Prompt IDE"},
    # === SYSTEM: Operations ===
    {"/hub/ops/center", "Ops Center"},
    {"/hub/mycelial/dashboard", "Mycelial"},
    {"/hub/autoevolve", "AutoEvolve"},
    {"/hub/autoheal", "AutoHeal"},
    # === SYSTEM: Admin ===
    {"/hub/kernel", "Kernel"},
    {"/hub/adapters", "Adapters"},
    {"/hub/database/performance", "Database"},
    {"/hub/kernel/routes", "Routes"},
    {"/hub/kernel/settings", "Settings"},
    {"/hub/api", "API"},
    {"/hub/quality/reports", "Quality Reports"},
    # === SYSTEM: Developer (dev-only) ===
    {"/hub/commits", "Changelog"}
  ]

  for {path, label} <- @sidebar_links do
    test_name = "sidebar link '#{label}' (#{path}) mounts successfully"

    @tag path: path
    @tag label: label
    test test_name, %{conn: conn} do
      path = unquote(path)
      label = unquote(label)

      case live(conn, path) do
        {:ok, _view, html} ->
          # LiveView mounted successfully
          assert is_binary(html), "#{label} (#{path}) returned non-string HTML"

        {:error, {:live_redirect, %{to: redirect_to}}} ->
          # Redirect is acceptable (e.g., auth redirect, feature guard)
          assert is_binary(redirect_to),
                 "#{label} (#{path}) redirected to non-string path"

        {:error, {:redirect, %{to: redirect_to}}} ->
          # Standard redirect is also acceptable
          assert is_binary(redirect_to),
                 "#{label} (#{path}) redirected to non-string path"
      end
    end
  end
end
