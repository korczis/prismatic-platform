defmodule PrismaticClaude.SessionContext.IntelligenceReports do
  @moduledoc """
  Automated intelligence report generation with AI-powered insights.

  ## Overview

  Generates comprehensive intelligence reports combining analytics data,
  predictive forecasts, and AI-generated insights for platform decision-making.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │              Intelligence Reports                            │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │  ┌──────────────────────────────────────────────────────┐   │
  │  │           Data Collection                            │   │
  │  │   • Platform health                                  │   │
  │  │   • Session analytics                                │   │
  │  │   • Agent performance                                │   │
  │  │   • Quality debt trends                              │   │
  │  └──────────────────────────────────────────────────────┘   │
  │                         │                                    │
  │                         ▼                                    │
  │  ┌──────────────────────────────────────────────────────┐   │
  │  │         Insight Generation (AI)                      │   │
  │  │   • Pattern detection                                │   │
  │  │   • Anomaly identification                           │   │
  │  │   • Trend analysis                                   │   │
  │  │   • Performance optimization                         │   │
  │  └──────────────────────────────────────────────────────┘   │
  │                         │                                    │
  │                         ▼                                    │
  │  ┌──────────────────────────────────────────────────────┐   │
  │  │      Recommendation Engine                           │   │
  │  │   • Resource scaling                                 │   │
  │  │   • Quality improvements                             │   │
  │  │   • Agent optimization                               │   │
  │  │   • Cost reduction                                   │   │
  │  └──────────────────────────────────────────────────────┘   │
  │                         │                                    │
  │                         ▼                                    │
  │  ┌──────────────────────────────────────────────────────┐   │
  │  │         Report Formatting                            │   │
  │  │   • HTML export                                      │   │
  │  │   • PDF generation                                   │   │
  │  │   • JSON/CSV data                                    │   │
  │  │   • Email delivery                                   │   │
  │  └──────────────────────────────────────────────────────┘   │
  │                                                              │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Report Types

  ### Executive Summary
  High-level overview for stakeholders:
  - Platform health score
  - Key metrics snapshot
  - Top 3 insights
  - Critical recommendations

  ### Detailed Analytics
  Comprehensive analysis for technical teams:
  - Complete metrics breakdown
  - Trend analysis
  - Performance deep-dive
  - Detailed recommendations

  ### Predictive Report
  Forward-looking analysis:
  - Forecasts (7d, 30d, 90d)
  - Capacity planning
  - Resource scaling predictions
  - Risk assessment

  ### Quality Report
  Quality-focused analysis:
  - Debt trends and projections
  - Category breakdown
  - Velocity tracking
  - Improvement roadmap

  ## Usage

      # Generate executive summary
      {:ok, report} = IntelligenceReports.generate_executive_summary()

      # Generate detailed analytics report
      {:ok, report} = IntelligenceReports.generate_detailed_report(
        period: :last_30d,
        include_forecasts: true
      )

      # Generate quality-focused report
      {:ok, report} = IntelligenceReports.generate_quality_report()

      # Export to PDF
      {:ok, path} = IntelligenceReports.export_to_pdf(report)

      # Export to HTML
      {:ok, html} = IntelligenceReports.export_to_html(report)

      # Schedule automated reports
      IntelligenceReports.schedule_report(
        type: :executive_summary,
        frequency: :weekly,
        recipients: ["admin@example.com"]
      )
  """

  require Logger

  # CLAUDE-24000: Intelligence reports (forecasts, predictive, exports, scheduling) [priority:low]
  # Deferred: Full implementation when business intelligence dashboards are prioritized.
  # Current: Stub implementations return sample report structures.

  alias PrismaticClaude.SessionContext.{AnalyticsEngine, DataAggregator}

  @type report_type :: :executive_summary | :detailed_analytics | :predictive | :quality
  @type export_format :: :html | :pdf | :json | :csv
  @type time_period :: :last_24h | :last_7d | :last_30d | :last_90d

  @type report :: %{
          type: report_type(),
          generated_at: DateTime.t(),
          period: time_period(),
          summary: map(),
          insights: list(String.t()),
          recommendations: list(map()),
          data: map(),
          metadata: map()
        }

  ## Public API

  @doc """
  Generate executive summary report.
  """
  @spec generate_executive_summary(keyword()) :: {:ok, report()} | {:error, term()}
  @doc """
  Executes generate executive summary.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_executive_summary(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_executive_summary(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_executive_summary(arg_3)
    result
  """
  def generate_executive_summary(opts \\ []) do
    period = Keyword.get(opts, :period, :last_24h)

    with {:ok, health} <- AnalyticsEngine.get_platform_health(),
         {:ok, sessions} <- DataAggregator.aggregate_sessions(time_range: period),
         {:ok, debt} <- DataAggregator.aggregate_quality_debt() do
      report = %{
        type: :executive_summary,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        period: period,
        summary: build_executive_summary(health, sessions, debt),
        insights: generate_executive_insights(health, sessions, debt),
        recommendations: generate_executive_recommendations(health, sessions, debt),
        data: %{
          health: health,
          sessions: sessions,
          quality_debt: debt
        },
        metadata: %{
          version: "1.0",
          generator: "IntelligenceReports"
        }
      }

      {:ok, report}
    end
  end

  @doc """
  Generate detailed analytics report.
  """
  @spec generate_detailed_report(keyword()) :: {:ok, report()} | {:error, term()}
  @doc """
  Executes generate detailed report.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_detailed_report(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_detailed_report(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_detailed_report(arg_3)
    result
  """
  def generate_detailed_report(opts \\ []) do
    period = Keyword.get(opts, :period, :last_30d)
    include_forecasts = Keyword.get(opts, :include_forecasts, true)

    with {:ok, health} <- AnalyticsEngine.get_platform_health(),
         {:ok, sessions} <- DataAggregator.aggregate_sessions(time_range: period),
         {:ok, agents} <- DataAggregator.aggregate_agents(time_range: period),
         {:ok, debt} <- DataAggregator.aggregate_quality_debt(),
         {:ok, anomalies} <- AnalyticsEngine.detect_anomalies() do
      forecasts =
        if include_forecasts do
          # See module-level TODO(CLAUDE-24000) for forecast generation
          %{}
        else
          %{}
        end

      report = %{
        type: :detailed_analytics,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        period: period,
        summary: build_detailed_summary(health, sessions, agents, debt),
        insights: generate_detailed_insights(health, sessions, agents, debt, anomalies),
        recommendations: generate_detailed_recommendations(health, sessions, agents, debt),
        data: %{
          health: health,
          sessions: sessions,
          agents: agents,
          quality_debt: debt,
          anomalies: anomalies,
          forecasts: forecasts
        },
        metadata: %{
          version: "1.0",
          generator: "IntelligenceReports",
          include_forecasts: include_forecasts
        }
      }

      {:ok, report}
    end
  end

  @doc """
  Generate predictive analysis report.
  """
  @spec generate_predictive_report(keyword()) :: {:ok, report()} | {:error, term()}
  @doc """
  Executes generate predictive report.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_predictive_report(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_predictive_report(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_predictive_report(arg_3)
    result
  """
  def generate_predictive_report(opts \\ []) do
    horizon = Keyword.get(opts, :horizon, :next_30d)

    # See module-level TODO(CLAUDE-24000) for predictive report generation

    report = %{
      type: :predictive,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      period: horizon,
      summary: %{},
      insights: [],
      recommendations: [],
      data: %{},
      metadata: %{version: "1.0", generator: "IntelligenceReports"}
    }

    {:ok, report}
  end

  @doc """
  Generate quality-focused report.
  """
  @spec generate_quality_report(keyword()) :: {:ok, report()} | {:error, term()}
  @doc """
  Executes generate quality report.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_quality_report(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_quality_report(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.generate_quality_report(arg_3)
    result
  """
  def generate_quality_report(_opts \\ []) do
    with {:ok, debt} <- DataAggregator.aggregate_quality_debt() do
      report = %{
        type: :quality,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        period: :current,
        summary: build_quality_summary(debt),
        insights: generate_quality_insights(debt),
        recommendations: generate_quality_recommendations(debt),
        data: %{quality_debt: debt},
        metadata: %{version: "1.0", generator: "IntelligenceReports"}
      }

      {:ok, report}
    end
  end

  @doc """
  Export report to specified format.
  """
  @spec export_report(report(), export_format()) :: {:ok, String.t() | binary()} | {:error, term()}
  @doc """
  Executes export report.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_report(arg_1, :value)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_report(arg_2, :value)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_report(arg_3, :value)
    result
  """
  def export_report(report, :html) do
    export_to_html(report)
  end

  def export_report(report, :pdf) do
    export_to_pdf(report)
  end

  def export_report(report, :json) do
    {:ok, Jason.encode!(report, pretty: true)}
  end

  def export_report(report, :csv) do
    export_to_csv(report)
  end

  @doc """
  Export report to HTML format.
  """
  @spec export_to_html(report()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes export to html.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_html(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_html(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_html(arg_3)
    result
  """
  def export_to_html(report) do
    # See module-level TODO(CLAUDE-24000) for full HTML export implementation

    html = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Intelligence Report - #{report.type}</title>
      <style>
        body { font-family: Arial, sans-serif; max-width: 1200px; margin: 0 auto; padding: 20px; }
        h1 { color: #2563eb; }
        .summary { background: #f3f4f6; padding: 20px; border-radius: 8px; margin: 20px 0; }
        .insight { background: #dbeafe; padding: 15px; margin: 10px 0; border-left: 4px solid #2563eb; }
        .recommendation { background: #fef3c7; padding: 15px; margin: 10px 0; border-left: 4px solid #f59e0b; }
      </style>
    </head>
    <body>
      <h1>Intelligence Report: #{report.type}</h1>
      <p>Generated: #{report.generated_at}</p>

      <div class="summary">
        <h2>Summary</h2>
        <pre>#{Jason.encode!(report.summary, pretty: true)}</pre>
      </div>

      <h2>Insights</h2>
      #{Enum.map(report.insights, fn insight -> "<div class='insight'>#{insight}</div>" end) |> Enum.join("\n")}

      <h2>Recommendations</h2>
      #{Enum.map(report.recommendations, fn rec -> "<div class='recommendation'>#{rec.description || inspect(rec)}</div>" end) |> Enum.join("\n")}
    </body>
    </html>
    """

    {:ok, html}
  end

  @doc """
  Export report to PDF format.
  """
  @spec export_to_pdf(report()) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes export to pdf.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_pdf(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_pdf(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_pdf(arg_3)
    result
  """
  def export_to_pdf(report) do
    # See module-level TODO(CLAUDE-24000) for PDF export using Puppeteer

    with {:ok, html} <- export_to_html(report) do
      # For now, return HTML wrapped in error
      {:error, {:not_implemented, "PDF export requires Puppeteer integration", html}}
    end
  end

  @doc """
  Export report data to CSV format.
  """
  @spec export_to_csv(report()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes export to csv.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_csv(arg_1)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_csv(arg_2)
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.export_to_csv(arg_3)
    result
  """
  def export_to_csv(report) do
    # See module-level TODO(CLAUDE-24000) for CSV export implementation

    csv = """
    Report Type,#{report.type}
    Generated At,#{report.generated_at}
    Period,#{report.period}

    Insights
    #{Enum.map_join(report.insights, "\n", fn insight -> inspect(insight) end)}

    Recommendations
    #{Enum.map_join(report.recommendations, "\n", fn rec -> inspect(rec) end)}
    """

    {:ok, csv}
  end

  @doc """
  Schedule automated report generation.
  """
  @spec schedule_report(keyword()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes schedule report.

    iex> PrismaticClaude.SessionContext.IntelligenceReports.schedule_report([])
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.schedule_report([])
    result

    iex> PrismaticClaude.SessionContext.IntelligenceReports.schedule_report([])
    result
  """
  def schedule_report(opts) do
    # See module-level TODO(CLAUDE-24000) for Oban-based report scheduling

    type = Keyword.fetch!(opts, :type)
    frequency = Keyword.fetch!(opts, :frequency)
    _recipients = Keyword.get(opts, :recipients, [])

    Logger.info("[IntelligenceReports] Scheduling #{type} report with frequency: #{frequency}")

    {:ok, :scheduled}
  end

  ## Private Functions - Summary Builders

  defp build_executive_summary(health, sessions, debt) do
    %{
      platform_health_score: health.score,
      platform_status: health.status,
      total_sessions: sessions.total_sessions,
      session_success_rate: sessions.success_rate,
      quality_debt_total: debt.current_total,
      quality_debt_velocity: debt.velocity_daily,
      key_metrics: %{
        active_sessions: health.active_sessions,
        agent_utilization: health.agent_utilization,
        resource_cpu: Map.get(health.resource_usage, :cpu),
        resource_memory: Map.get(health.resource_usage, :memory)
      }
    }
  end

  defp build_detailed_summary(health, sessions, agents, debt) do
    %{
      platform_health: health,
      session_analytics: sessions,
      agent_count: length(agents),
      top_agent: if(agents != [], do: List.first(agents).agent_id, else: nil),
      quality_debt: debt,
      anomaly_count: 0
    }
  end

  defp build_quality_summary(debt) do
    %{
      total_debt_points: debt.current_total,
      todo_points: debt.todo_points,
      credo_points: debt.credo_points,
      trend_7d: debt.trend_7d,
      trend_30d: debt.trend_30d,
      velocity: debt.velocity_daily,
      projected_zero_date: calculate_zero_date(debt),
      top_categories: Enum.take(Enum.sort_by(debt.categories, fn {_k, v} -> -v end), 3)
    }
  end

  ## Private Functions - Insight Generators

  defp generate_executive_insights(health, sessions, debt) do
    insights = []

    insights = [
      "Platform health: #{health.score}/100 (#{health.status})" | insights
    ]

    insights =
      if sessions.success_rate >= 0.95 do
        ["Excellent session success rate: #{Float.round(sessions.success_rate * 100, 1)}%" | insights]
      else
        insights
      end

    insights =
      if debt.velocity_daily < 0 do
        [
          "Quality debt improving: #{abs(debt.velocity_daily)} points/day reduction"
          | insights
        ]
      else
        insights
      end

    Enum.reverse(insights)
  end

  defp generate_detailed_insights(health, sessions, agents, debt, anomalies) do
    insights = generate_executive_insights(health, sessions, debt)

    insights = insights ++ [
      "#{length(agents)} agents active with avg performance: #{calculate_avg_performance(agents)}",
      "#{length(anomalies)} anomalies detected requiring attention"
    ]

    insights
  end

  defp generate_quality_insights(debt) do
    [
      "Total quality debt: #{debt.current_total} points",
      "7-day trend: #{debt.trend_7d} points (#{if debt.trend_7d < 0, do: "improving", else: "worsening"})",
      "30-day trend: #{debt.trend_30d} points",
      "Current velocity: #{debt.velocity_daily} points/day",
      "Top category: #{get_top_category(debt.categories)}"
    ]
  end

  ## Private Functions - Recommendation Generators

  defp generate_executive_recommendations(health, _sessions, debt) do
    recommendations = []

    recommendations =
      if health.score < 70 do
        [
          %{
            priority: :high,
            category: :platform_health,
            description: "Platform health below threshold - immediate investigation required"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if debt.current_total > 200 do
        [
          %{
            priority: :medium,
            category: :quality_debt,
            description: "High quality debt - accelerate elimination efforts"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp generate_detailed_recommendations(health, sessions, _agents, debt) do
    recommendations = generate_executive_recommendations(health, sessions, debt)

    # Add more granular recommendations
    recommendations
  end

  defp generate_quality_recommendations(debt) do
    [
      %{
        priority: :high,
        category: :timing_patterns,
        description: "Focus on timing pattern violations (#{Map.get(debt.categories, "timing_patterns", 0)} points)",
        estimated_effort: "2-3 days"
      },
      %{
        priority: :medium,
        category: :todo_format,
        description: "Clean up TODO format violations (#{Map.get(debt.categories, "todo_format", 0)} points)",
        estimated_effort: "1 day"
      }
    ]
  end

  ## Private Functions - Utilities

  defp calculate_zero_date(debt) do
    if debt.velocity_daily < 0 do
      days_remaining = ceil(debt.current_total / abs(debt.velocity_daily))
      DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), days_remaining, :day)
    else
      nil
    end
  end

  defp calculate_avg_performance(agents) when is_list(agents) and agents != [] do
    total = Enum.reduce(agents, 0, fn agent, acc -> acc + agent.performance_score end)
    Float.round(total / length(agents), 1)
  end

  defp calculate_avg_performance(_agents), do: 0

  defp get_top_category(categories) do
    case Enum.max_by(categories, fn {_k, v} -> v end, fn -> nil end) do
      {category, _count} -> category
      nil -> "none"
    end
  end
end
