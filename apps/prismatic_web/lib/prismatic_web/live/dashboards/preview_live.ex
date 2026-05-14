defmodule PrismaticWeb.Dashboards.PreviewLive do
  @moduledoc """
  Dashboard component stylebook — renders Phase 1 components in isolation.

  Accessible at `/dev/dashboards/_preview` (dev-only, dev_routes flag).

  Purpose:
    * Visually inspect DashboardTheme tokens (palette, status, spacing)
    * Verify components render correctly without dashboard data wiring
    * Catch token regressions during refactor

  Per D8: lives under `:dev_tools` live_session, no auth, dev-only.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.DashboardComponents
  alias PrismaticWeb.DashboardTheme

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Dashboard Component Preview")
     |> assign(:tokens, DashboardTheme.to_map())
     |> assign(:sparkline_data, sample_series())
     |> assign(:pipeline_steps, sample_pipeline())}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-dashboard-bg-deep text-gray-100 p-8 space-y-12">
      <header class="space-y-2">
        <h1 class="text-3xl font-bold">Dashboard Component Preview</h1>
        <p class="text-sm text-gray-400">
          Phase 1 stylebook — tokens, sparklines, pipelines.
          Per <code class="text-dashboard-neon-cyan">docs/dashboard-build-plan.md</code>.
        </p>
      </header>

      <section class="space-y-4">
        <h2 class="text-xl font-semibold border-b border-white/10 pb-2">
          Theme tokens
        </h2>
        <div class="grid grid-cols-3 md:grid-cols-6 gap-4">
          <%= for {key, hex} <- @tokens.colors do %>
            <div class="dashboard-panel space-y-2 text-center" data-color={key}>
              <div
                class="w-full h-12 rounded"
                style={"background-color: #{hex};"}
                title={"#{key}: #{hex}"}
                role="img"
                aria-label={"Color swatch for #{key}"}
              />
              <div class="text-xs font-mono text-gray-400">{key}</div>
              <div class="text-[10px] text-gray-500">{hex}</div>
            </div>
          <% end %>
        </div>

        <h3 class="text-sm font-semibold mt-6 text-gray-300">Status mapping</h3>
        <div class="flex flex-wrap gap-4">
          <%= for {status, hex} <- @tokens.status do %>
            <div class="flex items-center gap-2 dashboard-panel" data-status={status}>
              <span
                class="dashboard-status-dot"
                style={"background-color: #{hex};"}
                title={"Status: #{status}"}
                role="img"
                aria-label={"Status indicator: #{status}"}
              />
              <span class="text-sm font-mono">{status}</span>
              <span class="text-xs text-gray-500">{hex}</span>
            </div>
          <% end %>
        </div>
      </section>

      <section class="space-y-4">
        <h2 class="text-xl font-semibold border-b border-white/10 pb-2">
          Sparkline (Chart.js mini)
        </h2>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
          <%= for variant <- [:info, :healthy, :warning, :critical] do %>
            <div class="dashboard-panel flex items-center justify-between gap-4" data-sparkline={variant}>
              <div>
                <div class="text-xs text-gray-400 uppercase tracking-wide">
                  {variant}
                </div>
                <div class="text-2xl font-bold mt-1">
                  {List.last(@sparkline_data)}
                </div>
              </div>
              <DashboardComponents.sparkline
                id={"sparkline-#{variant}"}
                data={@sparkline_data}
                variant={variant}
                width={120}
                height={32}
                fill
                aria-label={"Trend chart showing #{variant} status"}
              />
            </div>
          <% end %>
        </div>
      </section>

      <section class="space-y-4">
        <h2 class="text-xl font-semibold border-b border-white/10 pb-2">
          Pipeline flow (SVG)
        </h2>
        <div class="dashboard-panel" role="region" aria-label="Pipeline flow demonstration">
          <DashboardComponents.pipeline_flow id="pipeline-demo">
            <:step
              :for={step <- @pipeline_steps}
              status={step.status}
              label={step.label}
              metric={step.metric}
            />
          </DashboardComponents.pipeline_flow>
        </div>

        <h3 class="text-sm font-semibold mt-6 text-gray-300">All status variants</h3>
        <div class="dashboard-panel flex gap-6 flex-wrap" role="list">
          <%= for status <- [:pending, :running, :success, :error, :skipped] do %>
            <div data-pipeline-status={status} role="listitem">
              <DashboardComponents.pipeline_step
                status={status}
                label={Atom.to_string(status)}
                metric={"#{status}"}
              />
            </div>
          <% end %>
        </div>
      </section>

      <footer class="pt-8 border-t border-white/10 text-xs text-gray-500">
        Preview generated at runtime from PrismaticWeb.DashboardTheme tokens.
        Edit tokens in <code>apps/prismatic_web/lib/prismatic_web/dashboard_theme.ex</code>
        and CSS variables in <code>assets/css/dashboard-theme.css</code>.
      </footer>
    </div>
    """
  end

  defp sample_series do
    [22, 35, 28, 42, 38, 51, 47, 55, 62, 58, 65, 71, 68, 74, 70, 80, 76, 82, 78, 85]
  end

  defp sample_pipeline do
    [
      %{status: :success, label: "Plan", metric: "42ms"},
      %{status: :success, label: "Execute", metric: "218ms"},
      %{status: :running, label: "Validate", metric: "..."},
      %{status: :pending, label: "Report", metric: nil}
    ]
  end
end
