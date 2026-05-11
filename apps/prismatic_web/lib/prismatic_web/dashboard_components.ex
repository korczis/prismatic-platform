defmodule PrismaticWeb.DashboardComponents do
  @moduledoc """
  Umbrella module for `/dashboards/*` Phoenix Components.

  Per `docs/dashboard-build-plan.md` D3 decision, components are organized
  into per-domain submodules under this namespace:

    * `PrismaticWeb.DashboardComponents.Sparkline` — Chart.js mini sparkline (P1.3)
    * `PrismaticWeb.DashboardComponents.Pipeline` — SVG pipeline_step + pipeline_flow (P1.4)
    * `PrismaticWeb.DashboardComponents.Kpi` — KPI strip (Phase 2.3)
    * `PrismaticWeb.DashboardComponents.AuditTrail` — recent events stream (Phase 2.5)

  This module re-exports common components for convenience. Prefer
  importing the specific submodule when only one component is needed.

  ## Distinction from existing modules

  This is NOT the same as `PrismaticWeb.Components.DashboardComponents`
  (the legacy MCP Auto-Loader extraction at
  `apps/prismatic_web/lib/prismatic_web/components/dashboard_components.ex`).
  That module's components (`stat_card`, `health_badge`) are drop-in reused
  via `PrismaticWeb.DashboardCards.*` for the new dashboards.

  ## Token usage

  All components in this namespace MUST consume tokens via
  `PrismaticWeb.DashboardTheme`. Inline hex literals (`#xxxxxx`)
  and `rgb(...)` strings will be rejected by the pre-commit guard added
  in Phase 1.7 (`scripts/check_dashboard_hex_literals.sh`).
  """

  defdelegate sparkline(assigns), to: __MODULE__.Sparkline
  defdelegate pipeline_step(assigns), to: __MODULE__.Pipeline
  defdelegate pipeline_flow(assigns), to: __MODULE__.Pipeline
end
