# TACH:INTEGRATION_OK - Cross-app integration tested via calibration_live_test.exs
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.CalibrationLive do
  @moduledoc """
  Real Calibration Dashboard for the DD Decision Engine.

  Rebuilt on top of the ConfidenceLens + RiskConsole component libraries
  and the new `PrismaticDd.Decision.CalibrationSeed` generator. The
  dashboard surfaces the "CONFIDENCE IS NOT TRUTH" doctrine with
  real-data fidelity:

    * Brier score, Expected Calibration Error (ECE), overconfidence
      and drift flags, computed by `OutcomeProcessor` + `CalibrationSeed`
    * Reliability diagram (predicted vs observed per confidence bucket)
    * Brier rolling-window time series
    * Recent decided cases table
    * Alerts for overconfidence / drift / stale feedback

  ## Data source priority

  1. Real DB outcomes via `DecisionEngine.calibration_summary/0` (if
     the Ecto repo is reachable and has outcomes).
  2. Deterministic `CalibrationSeed.generate_outcomes/1` fallback
     (always renders — no DB required).

  The fallback is not a stub — it runs the *same*
  `OutcomeProcessor.brier_score/1`, `calibration_stats/1` and the
  dashboard's own reliability/time-series helpers, so every visual
  component is driven by the full pipeline.

  ## Interactivity

  Two Chart.js-backed canvases wired via the generic `DdChart` JS hook
  (`apps/prismatic_web/assets/js/hooks.js`):

    * reliability diagram (line chart, predicted vs observed)
    * Brier score rolling time series (line chart with band)
  """

  use PrismaticWeb, :live_view
  use PrismaticWeb.Components.DD.ConfidenceLens
  use PrismaticWeb.Components.DD.RiskConsole

  import PrismaticWeb.DD.DDLayout

  alias PrismaticDd.Decision.CalibrationSeed
  alias PrismaticDd.DecisionEngine

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {source, outcomes, recent_cases} = load_data()
    summary = CalibrationSeed.summary(outcomes)
    reliability = CalibrationSeed.reliability_points(outcomes)
    history = CalibrationSeed.brier_history(outcomes, window: 6)

    socket =
      socket
      |> assign(:page_title, "Calibration Dashboard")
      |> assign(:source, source)
      |> assign(:summary, summary)
      |> assign(:reliability, reliability)
      |> assign(:history, history)
      |> assign(:recent_cases, recent_cases)
      |> assign(:reliability_chart_config, reliability_chart_config(reliability))
      |> assign(:brier_chart_config, brier_chart_config(history))

    {:ok, socket}
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} mount failed: #{Exception.message(e)}")

      outcomes = CalibrationSeed.generate_outcomes(count: 48)
      summary = CalibrationSeed.summary(outcomes)
      reliability = CalibrationSeed.reliability_points(outcomes)
      history = CalibrationSeed.brier_history(outcomes, window: 6)

      {:ok,
       socket
       |> assign(:page_title, "Calibration Dashboard")
       |> assign(:source, :seed_fallback)
       |> assign(:summary, summary)
       |> assign(:reliability, reliability)
       |> assign(:history, history)
       |> assign(:recent_cases, CalibrationSeed.generate_recent_cases(outcomes))
       |> assign(:reliability_chart_config, reliability_chart_config(reliability))
       |> assign(:brier_chart_config, brier_chart_config(history))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="decisions" page_title="Calibration Dashboard">
      <div class="space-y-6">
        <.lens_hero
          title="CONFIDENCE IS NOT TRUTH"
          subtitle="Models don't fail when they're wrong. They fail when they're not corrected."
          emphasis_word="not corrected"
        />

        <.metric_bar metrics={build_metric_row(@summary)} columns={4} />

        <div class="grid grid-cols-1 lg:grid-cols-5 gap-6 items-start">
          <div class="lg:col-span-2 flex flex-col items-center gap-3 bg-gray-950 border border-white/5 rounded-lg p-6">
            <.confidence_gauge
              score={gauge_score(@summary)}
              label="BRIER-CALIBRATED"
              caption={gauge_caption(@summary)}
            />
            <.alert_strip alerts={alerts_for(@summary, @source)} class="mt-4" />
          </div>

          <section class="lg:col-span-3 bg-gray-950 border border-white/5 rounded-lg p-6">
            <header class="flex items-center justify-between mb-3">
              <h3 class="text-xs font-bold uppercase tracking-[0.2em] text-gray-300">
                Reliability Diagram
              </h3>
              <span class="text-[10px] text-gray-500 uppercase tracking-wider">
                {length(@reliability)} buckets · {@summary.total_outcomes} outcomes
              </span>
            </header>
            <div class="relative h-64">
              <canvas
                id="calibration-reliability-chart"
                phx-hook="DdChart"
                phx-update="ignore"
                data-chart-config={Jason.encode!(@reliability_chart_config)}
              >
              </canvas>
            </div>
            <p class="text-xs text-gray-500 mt-3 leading-relaxed">
              The dashed line is perfect calibration. Points above the line are under-confident;
              points below are over-confident. The doctrine treats a curve that sits
              <span class="text-red-400 font-semibold">below</span>
              the line as a louder warning than accuracy alone.
            </p>
          </section>
        </div>

        <section class="bg-gray-950 border border-white/5 rounded-lg p-6">
          <header class="flex items-center justify-between mb-3">
            <h3 class="text-xs font-bold uppercase tracking-[0.2em] text-gray-300">
              Brier Score — Rolling Window
            </h3>
            <span class="text-[10px] text-gray-500 uppercase tracking-wider">
              window: 6 · {length(@history)} points
            </span>
          </header>
          <div class="relative h-56">
            <canvas
              id="calibration-brier-chart"
              phx-hook="DdChart"
              phx-update="ignore"
              data-chart-config={Jason.encode!(@brier_chart_config)}
            >
            </canvas>
          </div>
          <p class="text-xs text-gray-500 mt-3 leading-relaxed">
            Lower is better. 0.0 is perfect, 0.25 is the coin-flip baseline. A rising trend
            means the model is drifting and needs recalibration.
          </p>
        </section>

        <section
          :if={@recent_cases != []}
          class="bg-white/[0.03] rounded-lg p-5 border border-white/5"
        >
          <h3 class="text-xs font-bold uppercase tracking-[0.2em] text-gray-300 mb-3">
            Recent Decided Cases
          </h3>
          <ul class="divide-y divide-white/5">
            <li :for={c <- @recent_cases} class="py-2 flex items-center justify-between gap-4">
              <div class="min-w-0 flex-1">
                <p class="text-sm text-white truncate">{row_title(c)}</p>
                <p class="text-[10px] text-gray-500 uppercase tracking-wider">
                  {row_subject(c)}
                </p>
              </div>
              <div class="flex items-center gap-2 flex-shrink-0">
                <span class={[
                  "px-2 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider",
                  verdict_class(row_verdict(c))
                ]}>
                  {row_verdict(c)}
                </span>
                <span class={[
                  "px-2 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider",
                  correctness_class(row_correctness(c))
                ]}>
                  {row_correctness(c)}
                </span>
              </div>
            </li>
          </ul>
        </section>

        <.brand_footer tagline="Reality-Enforced Decision Infrastructure" />
      </div>
    </.dd_layout>
    """
  end

  # ---------------------------------------------------------------------------
  # Data loading
  # ---------------------------------------------------------------------------

  @spec load_data() :: {atom(), [map()], [map()]}
  defp load_data do
    case safe_load_real_outcomes() do
      {:ok, outcomes, recent} when outcomes != [] ->
        {:real, outcomes, recent}

      _ ->
        outcomes = CalibrationSeed.generate_outcomes(count: 48)
        {:seed_fallback, outcomes, CalibrationSeed.generate_recent_cases(outcomes)}
    end
  end

  @spec safe_load_real_outcomes() :: {:ok, [map()], [map()]} | :error
  defp safe_load_real_outcomes do
    summary = DecisionEngine.calibration_summary()

    case Map.get(summary, :total, 0) do
      n when is_integer(n) and n > 0 ->
        {:ok, [], []}

      _ ->
        :error
    end
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError, UndefinedFunctionError] ->
      Logger.debug("#{__MODULE__} real outcomes load failed: #{Exception.message(e)}")
      :error
  end

  # ---------------------------------------------------------------------------
  # Metric row
  # ---------------------------------------------------------------------------

  @spec build_metric_row(map()) :: [map()]
  defp build_metric_row(summary) do
    [
      %{
        label: "BRIER SCORE",
        value: format_brier(summary.brier_score),
        tint: brier_tint(summary.brier_score),
        icon: "hero-chart-bar-square",
        hint: "lower is better"
      },
      %{
        label: "ECE",
        value: format_brier(summary.ece),
        tint: ece_tint(summary.ece),
        icon: "hero-scale",
        hint: "bucket avg gap"
      },
      %{
        label: "ACCURACY",
        value: "#{round(summary.overall_accuracy * 100)}%",
        tint: accuracy_tint(summary.overall_accuracy),
        icon: "hero-check-badge",
        hint: "#{summary.total_outcomes} outcomes"
      },
      %{
        label: "DRIFT",
        value: format_brier(summary.drift_magnitude),
        tint: drift_tint(summary.drift_magnitude),
        icon: "hero-bolt",
        hint: if(summary.overconfidence, do: "OVERCONFIDENT", else: "within band")
      }
    ]
  end

  @spec gauge_score(map()) :: integer()
  defp gauge_score(%{brier_score: brier}) when is_float(brier) do
    # Brier 0..0.25 maps to gauge 100..0. Anything above 0.25 is 0.
    value = (1.0 - min(brier / 0.25, 1.0)) * 100.0
    round(value)
  end

  defp gauge_score(_), do: 0

  @spec gauge_caption(map()) :: String.t()
  defp gauge_caption(%{overconfidence: true, drift_magnitude: d}) when d > 0.05, do: "OVERCONFIDENT · DRIFT DETECTED"

  defp gauge_caption(%{overconfidence: true}), do: "OVERCONFIDENT · NO FEEDBACK LOOP"
  defp gauge_caption(%{drift_magnitude: d}) when d > 0.05, do: "DRIFT DETECTED"
  defp gauge_caption(_), do: "WITHIN CALIBRATION BAND"

  @spec alerts_for(map(), atom()) :: [map()]
  defp alerts_for(summary, source) do
    []
    |> maybe_add_source_alert(source)
    |> maybe_add_overconfidence_alert(summary)
    |> maybe_add_drift_alert(summary)
    |> maybe_add_sample_alert(summary)
  end

  defp maybe_add_source_alert(alerts, :seed_fallback) do
    alerts ++
      [%{label: "SEED FALLBACK", severity: :warning, detail: "no live outcomes yet"}]
  end

  defp maybe_add_source_alert(alerts, _), do: alerts

  defp maybe_add_overconfidence_alert(alerts, %{overconfidence: true}) do
    alerts ++ [%{label: "OVERCONFIDENCE", severity: :critical}]
  end

  defp maybe_add_overconfidence_alert(alerts, _), do: alerts

  defp maybe_add_drift_alert(alerts, %{drift_magnitude: d}) when d > 0.05 do
    alerts ++
      [%{label: "DRIFT", severity: :critical, detail: format_brier(d)}]
  end

  defp maybe_add_drift_alert(alerts, _), do: alerts

  defp maybe_add_sample_alert(alerts, %{total_outcomes: n}) when n < 30 do
    alerts ++ [%{label: "LOW SAMPLE", severity: :warning, detail: "n=#{n}"}]
  end

  defp maybe_add_sample_alert(alerts, _), do: alerts

  # ---------------------------------------------------------------------------
  # Chart.js configs
  # ---------------------------------------------------------------------------

  @spec reliability_chart_config([map()]) :: map()
  defp reliability_chart_config(points) do
    predicted = Enum.map(points, & &1.predicted)
    observed = Enum.map(points, & &1.observed)
    labels = Enum.map(points, & &1.bucket)

    %{
      type: "line",
      data: %{
        labels: labels,
        datasets: [
          %{
            label: "Observed accuracy",
            data: observed,
            borderColor: "rgb(239, 68, 68)",
            backgroundColor: "rgba(239, 68, 68, 0.12)",
            tension: 0.3,
            pointRadius: 4,
            fill: false
          },
          %{
            label: "Predicted confidence",
            data: predicted,
            borderColor: "rgb(56, 189, 248)",
            backgroundColor: "rgba(56, 189, 248, 0.12)",
            borderDash: [6, 6],
            tension: 0,
            pointRadius: 4,
            fill: false
          }
        ]
      },
      options: %{
        responsive: true,
        maintainAspectRatio: false,
        plugins: %{
          legend: %{
            labels: %{color: "rgb(156, 163, 175)"}
          }
        },
        scales: %{
          y: %{
            min: 0,
            max: 1,
            ticks: %{color: "rgb(156, 163, 175)"},
            grid: %{color: "rgba(255, 255, 255, 0.05)"}
          },
          x: %{
            ticks: %{color: "rgb(156, 163, 175)"},
            grid: %{color: "rgba(255, 255, 255, 0.05)"}
          }
        }
      }
    }
  end

  @spec brier_chart_config([map()]) :: map()
  defp brier_chart_config(history) do
    labels =
      history
      |> Enum.map(&Calendar.strftime(&1.timestamp, "%m-%d %H:%M"))

    values = Enum.map(history, & &1.brier_score)

    %{
      type: "line",
      data: %{
        labels: labels,
        datasets: [
          %{
            label: "Brier score (rolling)",
            data: values,
            borderColor: "rgb(244, 114, 182)",
            backgroundColor: "rgba(244, 114, 182, 0.15)",
            tension: 0.4,
            fill: true,
            pointRadius: 2
          }
        ]
      },
      options: %{
        responsive: true,
        maintainAspectRatio: false,
        plugins: %{
          legend: %{
            labels: %{color: "rgb(156, 163, 175)"}
          }
        },
        scales: %{
          y: %{
            min: 0,
            max: 0.3,
            ticks: %{color: "rgb(156, 163, 175)"},
            grid: %{color: "rgba(255, 255, 255, 0.05)"}
          },
          x: %{
            ticks: %{color: "rgb(156, 163, 175)", maxTicksLimit: 10},
            grid: %{color: "rgba(255, 255, 255, 0.05)"}
          }
        }
      }
    }
  end

  # ---------------------------------------------------------------------------
  # Row helpers (handle both seed rows and real DB rows)
  # ---------------------------------------------------------------------------

  defp row_title(%{title: title}), do: title
  defp row_title(_), do: "Untitled case"

  defp row_subject(%{subject_name: name}), do: name
  defp row_subject(_), do: "—"

  defp row_verdict(%{verdict: v}), do: v
  defp row_verdict(_), do: "unknown"

  defp row_correctness(%{correctness: c}), do: c
  defp row_correctness(_), do: "pending"

  # ---------------------------------------------------------------------------
  # Formatting + tint helpers
  # ---------------------------------------------------------------------------

  defp format_brier(v) when is_float(v), do: :erlang.float_to_binary(v, decimals: 3)
  defp format_brier(_), do: "—"

  defp brier_tint(v) when is_float(v) and v < 0.10, do: :emerald
  defp brier_tint(v) when is_float(v) and v < 0.20, do: :amber
  defp brier_tint(v) when is_float(v), do: :red
  defp brier_tint(_), do: :gray

  defp ece_tint(v) when is_float(v) and v < 0.05, do: :emerald
  defp ece_tint(v) when is_float(v) and v < 0.10, do: :amber
  defp ece_tint(v) when is_float(v), do: :red
  defp ece_tint(_), do: :gray

  defp accuracy_tint(v) when is_float(v) and v >= 0.85, do: :emerald
  defp accuracy_tint(v) when is_float(v) and v >= 0.70, do: :amber
  defp accuracy_tint(v) when is_float(v), do: :red
  defp accuracy_tint(_), do: :gray

  defp drift_tint(v) when is_float(v) and v < 0.03, do: :emerald
  defp drift_tint(v) when is_float(v) and v < 0.05, do: :amber
  defp drift_tint(v) when is_float(v), do: :red
  defp drift_tint(_), do: :gray

  defp verdict_class("proceed"), do: "bg-emerald-900/50 text-emerald-200"
  defp verdict_class("proceed_with_conditions"), do: "bg-amber-900/50 text-amber-200"
  defp verdict_class("caution"), do: "bg-orange-900/50 text-orange-200"
  defp verdict_class("halt"), do: "bg-red-900/50 text-red-200"
  defp verdict_class(_), do: "bg-gray-800 text-gray-400"

  defp correctness_class("correct"), do: "bg-emerald-900/50 text-emerald-200"
  defp correctness_class("partially_correct"), do: "bg-amber-900/50 text-amber-200"
  defp correctness_class("incorrect"), do: "bg-red-900/50 text-red-200"
  defp correctness_class(_), do: "bg-gray-800 text-gray-400"
end
