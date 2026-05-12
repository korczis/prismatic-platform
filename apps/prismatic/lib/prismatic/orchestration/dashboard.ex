defmodule Prismatic.Orchestration.Dashboard do
  @moduledoc """
  Query API for the `/dashboards/orchestrate` LiveView.

  Wraps existing `Prismatic.Orchestration.{Job, Artifact}` data plus the
  rolling-window metrics computed by `Prismatic.Orchestration.Dashboard.MetricsCollector`.

  ## Surface

      iex> Dashboard.kpis()
      %{
        total_today: 47,
        success_rate: 0.992,
        avg_duration_ms: 137,
        active_agents: 247,
        time_saved_pct: 73.4,
        convergence: 21.4
      }

      iex> Dashboard.latency_distribution()
      %{p50: 42, p95: 212, p99: 812, max: 2410}

      iex> Dashboard.pipeline_state()
      %{steps: [%{status: :success, label: "Plan", metric: "42ms"}, ...]}

      iex> Dashboard.active_missions(limit: 5)
      [%{id: ..., priority: :high, progress: 0.92, eta_ms: 72_000, agent: "..."}]

      iex> Dashboard.audit_trail(limit: 20)
      [%{ts: ~U[...], event: :pipeline_started, detail: "..."}]

  All functions are **safe to call with empty backend state** — they return
  zero-valued shapes (`%{...}` with 0/[] defaults) rather than crashing. This
  follows D7 (backend partial-data display) from the dashboard build plan:
  show real data where available, defaults elsewhere, never fake values.

  ## PubSub topics

  The LiveView consuming this context should subscribe to:

    * `"dashboards:orchestrate:global"` — KPI refresh ticks (every 5s)
    * `"dashboards:orchestrate:metrics"` — latency/success window updates
    * `"dashboards:orchestrate:audit"` — per-event audit trail entries

  See `Prismatic.Orchestration.Dashboard.MetricsCollector` for broadcast logic.
  """

  alias Prismatic.Orchestration.Dashboard.MetricsCollector

  @type kpis_map :: %{
          total_today: non_neg_integer(),
          success_rate: float(),
          avg_duration_ms: non_neg_integer(),
          active_agents: non_neg_integer(),
          time_saved_pct: float(),
          convergence: float()
        }

  @type latency_map :: %{
          p50: non_neg_integer(),
          p95: non_neg_integer(),
          p99: non_neg_integer(),
          max: non_neg_integer()
        }

  @type pipeline_step :: %{
          status: :pending | :running | :success | :error | :skipped,
          label: String.t(),
          metric: String.t() | nil
        }

  @type mission :: %{
          id: String.t(),
          label: String.t(),
          priority: :low | :medium | :high | :critical,
          progress: float(),
          eta_ms: non_neg_integer() | nil,
          agent: String.t() | nil
        }

  @type audit_event :: %{
          ts: DateTime.t(),
          event: atom(),
          detail: String.t(),
          status: :success | :info | :warning | :critical
        }

  # ─────────────────────────────────────────────────────────────
  # KPI strip — top of dashboard
  # ─────────────────────────────────────────────────────────────

  @spec kpis() :: kpis_map()
  def kpis do
    snapshot = MetricsCollector.snapshot()

    %{
      total_today: Map.get(snapshot, :total_today, 0),
      success_rate: Map.get(snapshot, :success_rate, 0.0),
      avg_duration_ms: Map.get(snapshot, :avg_duration_ms, 0),
      active_agents: Map.get(snapshot, :active_agents, 0),
      time_saved_pct: Map.get(snapshot, :time_saved_pct, 0.0),
      convergence: Map.get(snapshot, :convergence, 0.0)
    }
  end

  # ─────────────────────────────────────────────────────────────
  # Latency distribution chart
  # ─────────────────────────────────────────────────────────────

  @spec latency_distribution() :: latency_map()
  def latency_distribution do
    case MetricsCollector.percentiles() do
      %{p50: _} = m -> Map.take(m, [:p50, :p95, :p99, :max])
      _ -> %{p50: 0, p95: 0, p99: 0, max: 0}
    end
  end

  @doc "Returns the raw latency sample buffer (for histogram rendering)."
  @spec latency_samples() :: [non_neg_integer()]
  def latency_samples, do: MetricsCollector.samples()

  # ─────────────────────────────────────────────────────────────
  # Execution DAG (current pipeline)
  # ─────────────────────────────────────────────────────────────

  @spec pipeline_state() :: %{steps: [pipeline_step()]}
  def pipeline_state do
    %{steps: MetricsCollector.current_pipeline_steps()}
  end

  # ─────────────────────────────────────────────────────────────
  # Active missions — what's running right now
  # ─────────────────────────────────────────────────────────────

  @spec active_missions(keyword()) :: [mission()]
  def active_missions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    MetricsCollector.active_missions(limit)
  end

  # ─────────────────────────────────────────────────────────────
  # Audit trail
  # ─────────────────────────────────────────────────────────────

  @spec audit_trail(keyword()) :: [audit_event()]
  def audit_trail(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    MetricsCollector.recent_events(limit)
  end

  # ─────────────────────────────────────────────────────────────
  # Sparkline data for individual KPI cards (last 60 points)
  # ─────────────────────────────────────────────────────────────

  @spec sparkline(atom()) :: [number()]
  def sparkline(kpi_key) do
    MetricsCollector.sparkline_series(kpi_key)
  end

  # ─────────────────────────────────────────────────────────────
  # PubSub topic constants
  # ─────────────────────────────────────────────────────────────

  @doc "PubSub topic for global KPI/state refresh."
  @spec topic_global() :: String.t()
  def topic_global, do: "dashboards:orchestrate:global"

  @doc "PubSub topic for latency/success metric updates."
  @spec topic_metrics() :: String.t()
  def topic_metrics, do: "dashboards:orchestrate:metrics"

  @doc "PubSub topic for per-event audit trail entries."
  @spec topic_audit() :: String.t()
  def topic_audit, do: "dashboards:orchestrate:audit"
end
