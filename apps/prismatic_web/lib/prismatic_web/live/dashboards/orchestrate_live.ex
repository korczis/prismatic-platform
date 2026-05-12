defmodule PrismaticWeb.Dashboards.OrchestrateLive do
  @moduledoc """
  `/dashboards/orchestrate` — Phase 2 pilot dashboard.

  End-to-end pilot for the new dashboard system. Demonstrates:
    * KPI strip with DashboardComponents.Sparkline (Phase 2.3)
    * Execution DAG with DashboardComponents.Pipeline (Phase 2.4)
    * Audit trail via Phoenix.LiveView.stream + PubSub (Phase 2.5)
    * Latency distribution Chart.js histogram (Phase 2.6)

  Mounts in `:hub` live_session (auth-required). Subscribes to
  PubSub topics provided by `Prismatic.Orchestration.Dashboard`.

  ## Skeleton-first mount

  Per `feedback_landing_mount_blocking_io.md`: any data-loading happens
  ONLY after `connected?(socket)` — initial dead-render is a skeleton
  to keep TTFB < 100ms.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.Orchestration.Dashboard
  alias PrismaticWeb.DashboardComponents
  alias PrismaticWeb.DashboardTheme

  @refresh_ms 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, Dashboard.topic_global())
      PubSub.subscribe(Prismatic.PubSub, Dashboard.topic_metrics())
      PubSub.subscribe(Prismatic.PubSub, Dashboard.topic_audit())
      Process.send_after(self(), :refresh, @refresh_ms)
      send(self(), :load_initial)
    end

    {:ok,
     socket
     |> assign(:page_title, "Orchestrate")
     |> assign(:kpis, skeleton_kpis())
     |> assign(:latency, %{p50: 0, p95: 0, p99: 0, max: 0})
     |> assign(:pipeline_steps, skeleton_pipeline())
     |> assign(:active_missions, [])
     |> assign(:sparklines, skeleton_sparklines())
     |> stream_configure(:audit_events, dom_id: fn ev -> "ev-#{:erlang.phash2(ev.ts)}" end)
     |> stream(:audit_events, [])}
  end

  @impl true
  def handle_info(:load_initial, socket) do
    {:noreply, refresh_all(socket)}
  end

  def handle_info(:refresh, socket) do
    Process.send_after(self(), :refresh, @refresh_ms)
    {:noreply, refresh_all(socket)}
  end

  def handle_info({:orchestrate_metrics, _payload}, socket) do
    {:noreply, refresh_all(socket)}
  end

  def handle_info({:orchestrate_audit, event}, socket) do
    {:noreply, stream_insert(socket, :audit_events, event, at: 0, limit: 50)}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # ─────────────────────────────────────────────────────────────
  # Render — skeleton-first; full sections build out in 2.3 → 2.6
  # ─────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-dashboard-bg-deep text-gray-100 p-6 space-y-6">
      <.header_strip kpis={@kpis} sparklines={@sparklines} />

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div class="lg:col-span-2 space-y-6">
          <.execution_dag_panel steps={@pipeline_steps} />
          <.active_missions_panel missions={@active_missions} />
        </div>

        <div class="space-y-6">
          <.latency_panel latency={@latency} />
          <.audit_trail_panel events={@streams.audit_events} />
        </div>
      </div>
    </div>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Header KPI strip (Phase 2.3)
  # ─────────────────────────────────────────────────────────────

  attr :kpis, :map, required: true
  attr :sparklines, :map, required: true

  defp header_strip(assigns) do
    ~H"""
    <header class="space-y-3">
      <div class="flex items-baseline justify-between">
        <div>
          <h1 class="text-3xl font-bold">/ORCHESTRATE</h1>
          <p class="text-sm text-gray-400">
            Universal Task Routing + Coordination · live pilot
          </p>
        </div>
        <span class="text-xs font-mono text-dashboard-neon-cyan">
          NO MERCY · NO DOUBTS
        </span>
      </div>

      <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-3">
        <.kpi_card
          label="Total Today"
          value={Integer.to_string(@kpis.total_today)}
          spark_id="kpi-total"
          series={Map.get(@sparklines, :total_today, [])}
          variant={:info}
        />
        <.kpi_card
          label="Success Rate"
          value={format_pct(@kpis.success_rate)}
          spark_id="kpi-success"
          series={Map.get(@sparklines, :success_rate, [])}
          variant={:healthy}
        />
        <.kpi_card
          label="Avg Duration"
          value={"#{@kpis.avg_duration_ms}ms"}
          spark_id="kpi-duration"
          series={Map.get(@sparklines, :avg_duration_ms, [])}
          variant={:info}
        />
        <.kpi_card
          label="Active Agents"
          value={Integer.to_string(@kpis.active_agents)}
          spark_id="kpi-agents"
          series={Map.get(@sparklines, :active_agents, [])}
          variant={:info}
        />
        <.kpi_card
          label="Time Saved"
          value={"#{:erlang.float_to_binary(@kpis.time_saved_pct, decimals: 1)}%"}
          spark_id="kpi-saved"
          series={Map.get(@sparklines, :time_saved_pct, [])}
          variant={:healthy}
        />
        <.kpi_card
          label="Convergence"
          value={"#{:erlang.float_to_binary(@kpis.convergence * 100, decimals: 1)}%"}
          spark_id="kpi-convergence"
          series={Map.get(@sparklines, :convergence, [])}
          variant={:warning}
        />
      </div>
    </header>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :spark_id, :string, required: true
  attr :series, :list, default: []
  attr :variant, :atom, default: :info

  defp kpi_card(assigns) do
    ~H"""
    <div class="dashboard-panel flex items-center justify-between gap-3">
      <div class="min-w-0">
        <div class="text-[10px] text-gray-400 uppercase tracking-wide truncate">
          {@label}
        </div>
        <div class="text-xl font-bold mt-1 truncate">{@value}</div>
      </div>
      <DashboardComponents.sparkline
        id={@spark_id}
        data={@series}
        variant={@variant}
        width={72}
        height={28}
        fill
      />
    </div>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Execution DAG (Phase 2.4)
  # ─────────────────────────────────────────────────────────────

  attr :steps, :list, required: true

  defp execution_dag_panel(assigns) do
    ~H"""
    <section class="dashboard-panel space-y-3">
      <header class="flex items-baseline justify-between">
        <h2 class="text-lg font-semibold">Execution DAG</h2>
        <span class="text-xs text-gray-500">live pipeline state</span>
      </header>
      <DashboardComponents.pipeline_flow id="orchestrate-dag">
        <:step
          :for={step <- @steps}
          status={step.status}
          label={step.label}
          metric={step[:metric]}
        />
      </DashboardComponents.pipeline_flow>
    </section>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Active missions panel
  # ─────────────────────────────────────────────────────────────

  attr :missions, :list, required: true

  defp active_missions_panel(assigns) do
    ~H"""
    <section class="dashboard-panel space-y-2">
      <header class="flex items-baseline justify-between">
        <h2 class="text-lg font-semibold">Active Missions</h2>
        <span class="text-xs text-gray-500">{length(@missions)} running</span>
      </header>

      <div :if={@missions == []} class="text-sm text-gray-500 py-6 text-center">
        No active missions. Telemetry-driven; will populate as jobs start.
      </div>

      <div :for={m <- @missions} class="border-t border-white/5 py-2 flex items-center gap-4">
        <span
          class="dashboard-status-dot"
          style={"background-color: #{priority_color(m.priority)};"}
        />
        <div class="flex-1 min-w-0">
          <div class="text-sm font-medium truncate">{m.label}</div>
          <div class="text-xs text-gray-500">agent: {m.agent || "—"}</div>
        </div>
        <div class="w-24 h-1.5 rounded bg-white/5 overflow-hidden">
          <div
            class="h-full bg-dashboard-neon-cyan"
            style={"width: #{round(m.progress * 100)}%;"}
          >
          </div>
        </div>
        <span class="text-xs font-mono text-gray-400 w-12 text-right">
          {format_eta(m.eta_ms)}
        </span>
      </div>
    </section>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Latency panel (Phase 2.6 — full chart wires in next step)
  # ─────────────────────────────────────────────────────────────

  attr :latency, :map, required: true

  defp latency_panel(assigns) do
    ~H"""
    <section class="dashboard-panel space-y-2">
      <header>
        <h2 class="text-lg font-semibold">Orchestration Latency</h2>
      </header>
      <div class="grid grid-cols-4 gap-2 pt-2">
        <.latency_box label="P50" value={@latency.p50} variant={:healthy} />
        <.latency_box label="P95" value={@latency.p95} variant={:info} />
        <.latency_box label="P99" value={@latency.p99} variant={:warning} />
        <.latency_box label="Max" value={@latency.max} variant={:critical} />
      </div>
    </section>
    """
  end

  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :variant, :atom, default: :info

  defp latency_box(assigns) do
    ~H"""
    <div class="dashboard-panel-elevated p-2 text-center">
      <div class="text-[10px] text-gray-400 uppercase">{@label}</div>
      <div
        class="text-lg font-mono font-bold"
        style={"color: #{DashboardTheme.status_color(@variant)};"}
      >
        {@value}ms
      </div>
    </div>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Audit trail panel (Phase 2.5 — uses LiveView stream)
  # ─────────────────────────────────────────────────────────────

  attr :events, :any, required: true

  defp audit_trail_panel(assigns) do
    ~H"""
    <section class="dashboard-panel space-y-2">
      <header>
        <h2 class="text-lg font-semibold">Audit Trail</h2>
      </header>
      <div id="audit-trail-list" phx-update="stream" class="space-y-1 max-h-80 overflow-y-auto">
        <div
          :for={{dom_id, ev} <- @events}
          id={dom_id}
          class="flex items-start gap-2 text-xs border-b border-white/5 py-1"
        >
          <span
            class="dashboard-status-dot mt-1"
            style={"background-color: #{DashboardTheme.status_color(ev.status)};"}
          />
          <span class="text-gray-500 font-mono w-16 shrink-0">
            {format_ts(ev.ts)}
          </span>
          <div class="flex-1 min-w-0">
            <div class="font-medium truncate">{ev.event}</div>
            <div class="text-gray-500 truncate">{ev.detail}</div>
          </div>
        </div>
      </div>
    </section>
    """
  end

  # ─────────────────────────────────────────────────────────────
  # Helpers
  # ─────────────────────────────────────────────────────────────

  defp refresh_all(socket) do
    socket
    |> assign(:kpis, Dashboard.kpis())
    |> assign(:latency, Dashboard.latency_distribution())
    |> assign(:pipeline_steps, Dashboard.pipeline_state().steps)
    |> assign(:active_missions, Dashboard.active_missions(limit: 8))
    |> assign(:sparklines, %{
      total_today: Dashboard.sparkline(:total_today),
      success_rate: Dashboard.sparkline(:success_rate),
      avg_duration_ms: Dashboard.sparkline(:avg_duration_ms),
      active_agents: Dashboard.sparkline(:active_agents),
      time_saved_pct: Dashboard.sparkline(:time_saved_pct),
      convergence: Dashboard.sparkline(:convergence)
    })
  end

  defp skeleton_kpis do
    %{
      total_today: 0,
      success_rate: 0.0,
      avg_duration_ms: 0,
      active_agents: 0,
      time_saved_pct: 0.0,
      convergence: 0.0
    }
  end

  defp skeleton_pipeline do
    [
      %{status: :pending, label: "Analyze", metric: nil},
      %{status: :pending, label: "Plan", metric: nil},
      %{status: :pending, label: "Execute", metric: nil},
      %{status: :pending, label: "Validate", metric: nil},
      %{status: :pending, label: "Deploy", metric: nil}
    ]
  end

  defp skeleton_sparklines do
    %{
      total_today: [],
      success_rate: [],
      avg_duration_ms: [],
      active_agents: [],
      time_saved_pct: [],
      convergence: []
    }
  end

  defp format_pct(rate) when is_float(rate) do
    "#{:erlang.float_to_binary(rate * 100, decimals: 1)}%"
  end

  defp format_pct(_), do: "—"

  defp format_eta(nil), do: "—"
  defp format_eta(ms) when ms < 60_000, do: "#{div(ms, 1000)}s"
  defp format_eta(ms) when ms < 3_600_000, do: "#{div(ms, 60_000)}m"
  defp format_eta(ms), do: "#{div(ms, 3_600_000)}h"

  defp format_ts(%DateTime{} = dt) do
    %{hour: h, minute: m, second: s} = dt
    :io_lib.format("~2..0B:~2..0B:~2..0B", [h, m, s]) |> to_string()
  end

  defp format_ts(_), do: "--:--:--"

  defp priority_color(:critical), do: DashboardTheme.status_color(:critical)
  defp priority_color(:high), do: DashboardTheme.status_color(:warning)
  defp priority_color(:medium), do: DashboardTheme.status_color(:info)
  defp priority_color(:low), do: DashboardTheme.status_color(:neutral)
  defp priority_color(_), do: DashboardTheme.status_color(:neutral)
end
