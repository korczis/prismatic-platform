# Metrics System Complete Guide

**The Definitive Tutorial for Prismatic Platform Metrics** | **Version 1.0.0**

---

## Introduction

Welcome to the complete guide for the Prismatic Platform Metrics System. This tutorial takes you from zero to expert, teaching not just *how* to use the system, but *why* it was designed this way and how to extend it for your specific needs.

The metrics system is a reference implementation showcasing the platform's core architectural principles:
- **3NL Framework Integration** - Logic, Neural, and Linguistic layer processing
- **NABLA Epistemic Processing** - Uncertainty quantification and gradient analysis
- **AIAD Compliance** - Comprehensive testing, documentation, and quality standards
- **NO MERCY / NO DOUBTS** - Zero tolerance for incomplete implementations

### What You Will Learn

| Section | Topics | Time |
|---------|--------|------|
| **Part 1: Foundations** | Core concepts, architecture, mental models | 15 min |
| **Part 2: Getting Started** | Setup, first metrics, basic operations | 20 min |
| **Part 3: Deep Dive** | Advanced features, analysis, integration | 30 min |
| **Part 4: Production Patterns** | Best practices, optimization, monitoring | 25 min |
| **Part 5: Extension Guide** | Custom metrics, analyzers, dashboards | 20 min |

### Prerequisites

- Elixir 1.19+ and basic GenServer understanding
- Phoenix LiveView familiarity (for dashboard integration)
- Understanding of ETS tables (helpful but not required)

---

## Part 1: Foundations

### 1.1 What is the Metrics System?

The metrics system provides **intelligent, persistent metrics collection** with three unique capabilities:

1. **Persistent History** - Metrics survive application restarts via session context
2. **Intelligent Analysis** - 3NL framework provides trend detection, anomaly identification, and natural language insights
3. **Epistemic Honesty** - NABLA processing quantifies uncertainty, preventing overconfident conclusions

```
Traditional Metrics:         Prismatic Metrics:
┌──────────────┐            ┌──────────────────────────────────────┐
│ Record Value │            │ Record Value + Context               │
│      ↓       │            │      ↓                               │
│ Store in DB  │            │ Store in ETS (O(1) access)           │
│      ↓       │            │      ↓                               │
│ Query Later  │            │ Real-time 3NL Analysis               │
└──────────────┘            │      ↓                               │
                            │ NABLA Uncertainty Quantification     │
                            │      ↓                               │
                            │ Session Context Persistence          │
                            │      ↓                               │
                            │ Natural Language Recommendations     │
                            └──────────────────────────────────────┘
```

### 1.2 Architecture Overview

The metrics system consists of three core components:

#### HistoryManager (GenServer)

The brain of the metrics system. Manages:
- **ETS-backed storage** for O(1) read/write operations
- **Circular buffer** with configurable size (default: 1,000 entries per metric)
- **Session context persistence** for cross-session continuity
- **3NL analysis** for intelligent insights
- **NABLA processing** for uncertainty quantification

```elixir
# Architecture diagram
HistoryManager GenServer
├── ETS Table (:metrics_history)
│   ├── Circular buffer (default: 1000 entries)
│   ├── Timestamp-indexed storage
│   └── Fast O(1) read/write operations
├── Session Context Integration
│   ├── Save: .claude/session-context/metrics-history-{timestamp}.json
│   ├── Load: Restore from last session on startup
│   └── Compression: Remove old entries, preserve trends
├── 3NL Framework Bridge
│   ├── L1 Logic: Pattern detection (spikes, trends, anomalies)
│   ├── L2 Neural: Adaptive threshold learning
│   └── L3 Linguistic: Natural language metric insights
└── NABLA Processing
    ├── Uncertainty quantification for metric confidence
    ├── Epistemic honesty in trend analysis
    └── Gradient-based improvement recommendations
```

#### Collector (GenServer)

Real-time metrics aggregation from telemetry events:
- **Latency tracking** with percentile calculations (p50, p95, p99)
- **Throughput monitoring** with requests-per-second calculations
- **Error tracking** with breakdown by error type
- **Circuit breaker status** monitoring
- **Integration with HistoryManager** for persistent storage

#### Telemetry Integration

Automatic capture of Phoenix and application events:
- Request duration and status
- Custom application events
- Threshold violation detection
- Alert generation

### 1.3 Mental Model: The Metric Lifecycle

Understanding how a metric flows through the system:

```
1. CAPTURE                    2. STORE                     3. ANALYZE
   ┌─────────────┐               ┌──────────────┐             ┌──────────────┐
   │ record_     │  ────────►    │ ETS Table    │  ────────►  │ 3NL Engine   │
   │ metric()    │               │ (timestamp,  │             │ L1: Logic    │
   │             │               │  value,      │             │ L2: Neural   │
   │ - name      │               │  context)    │             │ L3: Linguistic│
   │ - value     │               │              │             │              │
   │ - context   │               │ Buffer limit │             │ NABLA ∇∞     │
   └─────────────┘               │ enforcement  │             │ Uncertainty  │
                                 └──────────────┘             └──────────────┘
                                        │                            │
                                        ▼                            ▼
                               4. PERSIST                    5. INSIGHT
                               ┌──────────────┐             ┌──────────────┐
                               │ Session      │             │ Trend        │
                               │ Context      │             │ Anomalies    │
                               │ JSON export  │             │ Patterns     │
                               │              │             │ Confidence   │
                               │ Cross-       │             │ Uncertainty  │
                               │ session      │             │ Recommend-   │
                               │ continuity   │             │ ations       │
                               └──────────────┘             └──────────────┘
```

### 1.4 Why This Design?

**Problem**: Traditional metrics systems lose context between sessions and provide raw data without intelligent analysis.

**Solution**: The Prismatic metrics system addresses this with:

| Challenge | Traditional Approach | Prismatic Approach |
|-----------|---------------------|-------------------|
| Session persistence | Metrics lost on restart | Session context saves/restores |
| Analysis | Manual threshold checking | Automated 3NL pattern detection |
| Confidence | Binary "good/bad" | NABLA uncertainty quantification |
| Insights | Dashboard numbers | Natural language recommendations |
| Performance | Database writes | ETS O(1) operations |

---

## Part 2: Getting Started

### 2.1 Quick Setup (5 Minutes)

The HistoryManager starts automatically with the application. Verify it's running:

```elixir
# In IEx or your application
alias PrismaticWeb.Metrics.HistoryManager

# Check if running
Process.whereis(HistoryManager)
# => #PID<0.1234.0>  (if running)

# Or start manually if needed
{:ok, _pid} = HistoryManager.start_link([])
```

### 2.2 Recording Your First Metric

```elixir
alias PrismaticWeb.Metrics.HistoryManager

# Simple metric recording
:ok = HistoryManager.record_metric(:api_latency, 150.5)

# With context for richer analysis
:ok = HistoryManager.record_metric(:api_latency, 150.5, %{
  endpoint: "/api/users",
  method: "GET",
  status: 200,
  user_tier: "enterprise"
})

# Different value types
:ok = HistoryManager.record_metric(:request_count, 42)           # Integer
:ok = HistoryManager.record_metric(:cpu_usage, 0.75)             # Float
:ok = HistoryManager.record_metric(:memory_mb, 1024.5)           # Large float
:ok = HistoryManager.record_metric(:error_rate, 0.001)           # Small float
```

### 2.3 Retrieving Metric History

```elixir
# Get recent history (newest first)
{:ok, history} = HistoryManager.get_recent_history(:api_latency)
# => {:ok, [%{timestamp: ~U[...], value: 150.5, context: %{...}}, ...]}

# Limit results
{:ok, last_10} = HistoryManager.get_recent_history(:api_latency, limit: 10)

# Time-based filtering
since = DateTime.add(DateTime.utc_now(), -3600)  # Last hour
{:ok, last_hour} = HistoryManager.get_recent_history(:api_latency, since: since)

# Handle non-existent metrics gracefully
{:error, :metric_not_found} = HistoryManager.get_recent_history(:nonexistent)
```

### 2.4 Getting Metrics Summary

```elixir
# Get summary of all metrics
{:ok, summary} = HistoryManager.get_all_metrics_summary()

# Example output:
# %{
#   api_latency: %{
#     current: 150.5,      # Most recent value
#     count: 245,          # Total entries
#     min: 50.0,           # Minimum value
#     max: 500.0,          # Maximum value
#     avg: 125.5,          # Average
#     recent_history: [150.5, 145.0, 160.0, 155.0, 140.0]  # Last 5
#   },
#   cpu_usage: %{...},
#   memory_mb: %{...}
# }

# Access specific metric
summary.api_latency.avg
# => 125.5
```

### 2.5 Your First Analysis

```elixir
# Perform trend analysis with 3NL and NABLA
{:ok, analysis} = HistoryManager.analyze_trends(:api_latency)

# Example output:
# %{
#   trend: %{
#     direction: :increasing,
#     slope: 0.05,
#     confidence: 0.85
#   },
#   anomalies: [
#     %{timestamp: ~U[...], value: 500.0, deviation: 375.0, severity: :critical}
#   ],
#   patterns: [],
#   neural_insights: %{
#     adaptive_threshold: nil,
#     prediction: nil,
#     learning_rate: 0.01
#   },
#   recommendations: [
#     "Metric api_latency shows stable behavior",
#     "Consider monitoring for seasonal patterns"
#   ],
#   nabla_analysis: %{
#     uncertainty: 0.15,
#     gradient: %{direction: [0.1, -0.05], magnitude: 0.112},
#     optimization: "Insufficient data for optimization recommendations"
#   }
# }
```

---

## Part 3: Deep Dive

### 3.1 Understanding 3NL Analysis

The 3NL (Three-Nested-Loops) framework provides three layers of analysis:

#### L1: Logic Layer

Rule-based pattern detection using statistical analysis:

```elixir
# Trend detection uses linear regression
# Values: [1, 2, 3, 4, 5] => direction: :increasing, slope: 1.0

# Anomaly detection uses standard deviations
# Values: [5, 5, 5, 100, 5] => anomaly at 100 (deviation > 2 std devs)

# Pattern detection identifies cycles (placeholder for future)
```

**How it works**:
1. Collect window of recent values (configurable, default: 50)
2. Calculate linear regression slope
3. Determine direction based on slope magnitude
4. Calculate confidence based on R-squared approximation
5. Detect anomalies using 2-sigma threshold

```elixir
# Configure analysis
{:ok, analysis} = HistoryManager.analyze_trends(:api_latency,
  window_size: 100,           # More data for analysis
  analysis_types: [:trend],   # Only trend, skip anomaly/pattern
  confidence_threshold: 0.9   # Only high-confidence results
)
```

#### L2: Neural Layer (Adaptive)

Future-focused adaptive analysis:

```elixir
# Current implementation provides structure for:
neural_insights: %{
  adaptive_threshold: nil,    # Will learn optimal thresholds
  prediction: nil,            # Will predict future values
  learning_rate: 0.01         # Adaptation speed
}
```

#### L3: Linguistic Layer

Natural language insights based on analysis results:

```elixir
# Recommendations are generated based on analysis state
recommendations: [
  "Metric api_latency shows stable behavior",
  "Consider monitoring for seasonal patterns",
  "No immediate action required"
]
```

### 3.2 NABLA Epistemic Processing

NABLA (symbolized as the gradient operator) provides epistemic honesty:

```elixir
nabla_analysis: %{
  # Uncertainty: normalized variance (0.0 = certain, 1.0 = completely uncertain)
  uncertainty: 0.15,

  # Gradient: direction and magnitude of metric improvement
  gradient: %{
    direction: [0.1, -0.05],  # Multi-dimensional optimization direction
    magnitude: 0.112           # Strength of improvement signal
  },

  # Human-readable optimization suggestion
  optimization: "Increase buffer size by 20% to reduce latency spikes"
}
```

**Key Principle**: The system acknowledges what it doesn't know. High uncertainty means "don't act on this analysis" - an honest system prevents overconfident decisions.

### 3.3 Session Context Persistence

Metrics survive application restarts:

```elixir
# Manual save (automatic every 5 minutes)
:ok = HistoryManager.save_to_session_context()
# Saves to: .claude/session-context/metrics-history-{timestamp}.json

# Manual load (automatic on startup)
{:ok, restored_count} = HistoryManager.load_from_session_context()
# => {:ok, 1532}  # Restored 1532 metric entries

# Session files contain:
# {
#   "metrics": [...],           # All ETS entries
#   "config": {...},            # Current configuration
#   "exported_at": "2025-...",  # Export timestamp
#   "version": "1.0.0"          # Format version
# }
```

### 3.4 Collector Integration

The Collector captures telemetry events and forwards to HistoryManager:

```elixir
alias PrismaticWeb.Metrics.Collector

# Start collector (usually done by application supervisor)
{:ok, _pid} = Collector.start_link([])

# Record latency (also records to HistoryManager)
Collector.record_latency("GET /api/users", 150, %{status: 200})

# Record throughput
Collector.record_throughput("http_requests", 1, %{method: "POST"})

# Record error
Collector.record_error("api_calls", "http_500", %{endpoint: "/api/users"})

# Update circuit breaker
Collector.update_circuit_breaker("database_breaker", "open", %{reason: "high_error_rate"})

# Get aggregated metrics
{:ok, metrics} = Collector.get_all_metrics()
# %{
#   latency: %{avg: 120.5, p50: 100, p95: 250, p99: 450, history: [...]},
#   throughput: %{current: 150.5, total: 10000, history: [...]},
#   errors: %{rate: 0.5, total: 50, breakdown: [...]},
#   circuit_breakers: %{healthy_count: 3, total_count: 4, breakers: [...]}
# }
```

### 3.5 Configuration Options

```elixir
# In config/config.exs
config :prismatic_web, PrismaticWeb.Metrics.HistoryManager,
  buffer_size: 1_000,              # Max entries per metric
  retention_hours: 24,             # Automatic cleanup
  session_save_interval: 300_000,  # Save every 5 minutes (ms)
  enable_3nl: true,                # Enable 3NL framework
  enable_nabla: true               # Enable NABLA processing

# Or via start_link options
{:ok, _pid} = HistoryManager.start_link(
  buffer_size: 5_000,
  retention_hours: 48
)
```

---

## Part 4: Production Patterns

### 4.1 Pattern: Structured Metric Recording

```elixir
defmodule MyApp.Metrics do
  @moduledoc """
  Centralized metrics module with structured recording.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  @spec record_api_latency(String.t(), number(), map()) :: :ok | {:error, term()}
  def record_api_latency(endpoint, duration_ms, context \\ %{}) do
    HistoryManager.record_metric(:api_latency, duration_ms, Map.merge(%{
      endpoint: endpoint,
      recorded_at: DateTime.utc_now()
    }, context))
  end

  @spec record_business_event(atom(), number(), map()) :: :ok | {:error, term()}
  def record_business_event(event_type, value, context \\ %{}) do
    metric_name = :"business_#{event_type}"
    HistoryManager.record_metric(metric_name, value, Map.merge(%{
      event_type: event_type,
      source: "business_logic"
    }, context))
  end

  @spec get_api_health :: {:ok, map()} | {:error, term()}
  def get_api_health do
    with {:ok, latency_analysis} <- HistoryManager.analyze_trends(:api_latency),
         {:ok, summary} <- HistoryManager.get_all_metrics_summary() do
      {:ok, %{
        latency_trend: latency_analysis.trend,
        current_latency: Map.get(summary, :api_latency, %{}).current,
        health_status: determine_health(latency_analysis)
      }}
    end
  end

  defp determine_health(analysis) do
    cond do
      analysis.trend.direction == :increasing and analysis.trend.slope > 0.1 ->
        :degraded
      length(analysis.anomalies) > 5 ->
        :warning
      true ->
        :healthy
    end
  end
end
```

### 4.2 Pattern: Plug Middleware Integration

```elixir
defmodule MyAppWeb.Plugs.MetricsRecorder do
  @moduledoc """
  Plug for automatic request metrics recording.
  """

  import Plug.Conn
  alias PrismaticWeb.Metrics.HistoryManager

  def init(opts), do: opts

  def call(conn, _opts) do
    start_time = System.monotonic_time(:microsecond)

    register_before_send(conn, fn conn ->
      duration_us = System.monotonic_time(:microsecond) - start_time
      duration_ms = duration_us / 1000

      HistoryManager.record_metric(:request_latency, duration_ms, %{
        method: conn.method,
        path: conn.request_path,
        status: conn.status,
        content_length: get_resp_header(conn, "content-length") |> List.first()
      })

      conn
    end)
  end
end
```

### 4.3 Pattern: LiveView Dashboard Component

```elixir
defmodule MyAppWeb.MetricsDashboardLive do
  use MyAppWeb, :live_view

  alias PrismaticWeb.Metrics.HistoryManager

  @refresh_interval 5_000

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, self(), :refresh_metrics)
    end

    {:ok, assign(socket, metrics: load_metrics(), analysis: nil)}
  end

  def handle_info(:refresh_metrics, socket) do
    {:noreply, assign(socket,
      metrics: load_metrics(),
      analysis: load_analysis()
    )}
  end

  defp load_metrics do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} -> summary
      {:error, _} -> %{}
    end
  end

  defp load_analysis do
    case HistoryManager.analyze_trends(:request_latency) do
      {:ok, analysis} -> analysis
      {:error, _} -> nil
    end
  end

  def render(assigns) do
    ~H"""
    <div class="metrics-dashboard">
      <.metric_card :for={{name, stats} <- @metrics} name={name} stats={stats} />

      <.analysis_panel :if={@analysis} analysis={@analysis} />
    </div>
    """
  end
end
```

### 4.4 Pattern: Alerting on Threshold Violations

```elixir
defmodule MyApp.MetricsAlerter do
  @moduledoc """
  Monitors metrics and triggers alerts on threshold violations.
  """

  use GenServer
  require Logger

  alias PrismaticWeb.Metrics.HistoryManager

  @check_interval 60_000  # 1 minute

  @thresholds %{
    api_latency: %{warning: 500, critical: 1000},
    error_rate: %{warning: 0.01, critical: 0.05},
    memory_mb: %{warning: 1024, critical: 2048}
  }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    :timer.send_interval(@check_interval, :check_thresholds)
    {:ok, %{last_alerts: %{}}}
  end

  def handle_info(:check_thresholds, state) do
    new_alerts = check_all_thresholds()
    notify_new_alerts(new_alerts, state.last_alerts)
    {:noreply, %{state | last_alerts: new_alerts}}
  end

  defp check_all_thresholds do
    Enum.reduce(@thresholds, %{}, fn {metric, thresholds}, acc ->
      case HistoryManager.get_recent_history(metric, limit: 1) do
        {:ok, [%{value: value} | _]} ->
          level = cond do
            value >= thresholds.critical -> :critical
            value >= thresholds.warning -> :warning
            true -> :ok
          end
          Map.put(acc, metric, {level, value})

        _ ->
          acc
      end
    end)
  end

  defp notify_new_alerts(current, previous) do
    Enum.each(current, fn {metric, {level, value}} ->
      previous_level = case Map.get(previous, metric) do
        {l, _} -> l
        _ -> :ok
      end

      if level != :ok and level != previous_level do
        Logger.warning("[ALERT] #{metric}: #{level} - value: #{value}")
        # Send to alerting system (PagerDuty, Slack, etc.)
      end
    end)
  end
end
```

### 4.5 Performance Optimization Tips

```elixir
# 1. Batch recordings when possible
def record_batch(metrics) do
  Enum.each(metrics, fn {name, value, context} ->
    HistoryManager.record_metric(name, value, context)
  end)
end

# 2. Use appropriate buffer sizes
# Small buffers for high-frequency, transient metrics
# Large buffers for important, historical metrics
config :prismatic_web, PrismaticWeb.Metrics.HistoryManager,
  buffer_size: 500  # Reduce for memory-constrained environments

# 3. Limit analysis window for real-time dashboards
{:ok, analysis} = HistoryManager.analyze_trends(:api_latency,
  window_size: 50,  # Faster analysis
  analysis_types: [:trend]  # Skip expensive operations
)

# 4. Use async recording for non-critical metrics
Task.start(fn ->
  HistoryManager.record_metric(:background_job_duration, duration)
end)

# 5. Cache summary results
defmodule MyApp.MetricsCache do
  use GenServer

  @cache_ttl 5_000  # 5 seconds

  def get_cached_summary do
    GenServer.call(__MODULE__, :get_summary)
  end

  def handle_call(:get_summary, _from, state) do
    now = System.monotonic_time(:millisecond)

    if now - state.last_fetch > @cache_ttl do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      {:reply, summary, %{state | summary: summary, last_fetch: now}}
    else
      {:reply, state.summary, state}
    end
  end
end
```

---

## Part 5: Extension Guide

### 5.1 Creating Custom Metric Types

```elixir
defmodule MyApp.Metrics.CustomTypes do
  @moduledoc """
  Custom metric types with specialized handling.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  # Histogram-style metric with bucket tracking
  def record_histogram(name, value, buckets \\ [10, 50, 100, 500, 1000]) do
    bucket = Enum.find(buckets, List.last(buckets), &(value <= &1))

    HistoryManager.record_metric(name, value, %{
      type: :histogram,
      bucket: bucket,
      buckets: buckets
    })
  end

  # Counter with automatic delta calculation
  def record_counter(name, absolute_value) do
    case HistoryManager.get_recent_history(name, limit: 1) do
      {:ok, [%{value: previous} | _]} ->
        delta = absolute_value - previous
        HistoryManager.record_metric(name, absolute_value, %{
          type: :counter,
          delta: delta
        })

      _ ->
        HistoryManager.record_metric(name, absolute_value, %{
          type: :counter,
          delta: absolute_value  # First value is its own delta
        })
    end
  end

  # Gauge with moving average
  def record_gauge_with_ma(name, value, window_size \\ 10) do
    case HistoryManager.get_recent_history(name, limit: window_size) do
      {:ok, history} ->
        values = Enum.map(history, & &1.value) ++ [value]
        moving_avg = Enum.sum(values) / length(values)

        HistoryManager.record_metric(name, value, %{
          type: :gauge,
          moving_average: moving_avg,
          window_size: window_size
        })

      _ ->
        HistoryManager.record_metric(name, value, %{
          type: :gauge,
          moving_average: value,
          window_size: window_size
        })
    end
  end
end
```

### 5.2 Building Custom Analyzers

```elixir
defmodule MyApp.Metrics.Analyzers.SeasonalAnalyzer do
  @moduledoc """
  Detects seasonal patterns in metrics (hourly, daily, weekly).
  """

  alias PrismaticWeb.Metrics.HistoryManager

  @spec analyze(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(metric_name, opts \\ []) do
    window_hours = Keyword.get(opts, :window_hours, 168)  # 1 week default

    since = DateTime.add(DateTime.utc_now(), -window_hours * 3600)

    case HistoryManager.get_recent_history(metric_name, since: since) do
      {:ok, history} when length(history) >= 24 ->
        hourly_patterns = detect_hourly_pattern(history)
        daily_patterns = detect_daily_pattern(history)
        weekly_patterns = detect_weekly_pattern(history)

        {:ok, %{
          hourly: hourly_patterns,
          daily: daily_patterns,
          weekly: weekly_patterns,
          strongest_pattern: find_strongest(hourly_patterns, daily_patterns, weekly_patterns),
          data_coverage: length(history)
        }}

      {:ok, _} ->
        {:error, :insufficient_data}

      error ->
        error
    end
  end

  defp detect_hourly_pattern(history) do
    # Group by hour of day
    by_hour = Enum.group_by(history, &(&1.timestamp.hour))

    Enum.map(0..23, fn hour ->
      values = Map.get(by_hour, hour, []) |> Enum.map(& &1.value)
      {hour, calculate_stats(values)}
    end)
    |> Enum.into(%{})
  end

  defp detect_daily_pattern(history) do
    # Group by day of week (1 = Monday, 7 = Sunday)
    by_day = Enum.group_by(history, &Date.day_of_week(DateTime.to_date(&1.timestamp)))

    Enum.map(1..7, fn day ->
      values = Map.get(by_day, day, []) |> Enum.map(& &1.value)
      {day, calculate_stats(values)}
    end)
    |> Enum.into(%{})
  end

  defp detect_weekly_pattern(history) do
    # Simple week-over-week comparison
    now = DateTime.utc_now()
    this_week = Enum.filter(history, &(DateTime.diff(&1.timestamp, now) > -7 * 24 * 3600))
    last_week = Enum.filter(history, fn entry ->
      diff = DateTime.diff(entry.timestamp, now)
      diff <= -7 * 24 * 3600 and diff > -14 * 24 * 3600
    end)

    this_week_avg = calculate_avg(Enum.map(this_week, & &1.value))
    last_week_avg = calculate_avg(Enum.map(last_week, & &1.value))

    %{
      this_week_avg: this_week_avg,
      last_week_avg: last_week_avg,
      week_over_week_change: if(last_week_avg > 0, do: (this_week_avg - last_week_avg) / last_week_avg, else: 0)
    }
  end

  defp calculate_stats([]), do: %{avg: 0, min: 0, max: 0, count: 0}
  defp calculate_stats(values) do
    %{
      avg: calculate_avg(values),
      min: Enum.min(values),
      max: Enum.max(values),
      count: length(values)
    }
  end

  defp calculate_avg([]), do: 0
  defp calculate_avg(values), do: Enum.sum(values) / length(values)

  defp find_strongest(hourly, daily, weekly) do
    # Simplified: return pattern with highest variance
    hourly_variance = calculate_variance(Map.values(hourly) |> Enum.map(& &1.avg))
    daily_variance = calculate_variance(Map.values(daily) |> Enum.map(& &1.avg))

    cond do
      hourly_variance > daily_variance -> :hourly
      daily_variance > hourly_variance -> :daily
      true -> :none
    end
  end

  defp calculate_variance([]), do: 0
  defp calculate_variance(values) do
    avg = calculate_avg(values)
    values |> Enum.map(&:math.pow(&1 - avg, 2)) |> calculate_avg()
  end
end
```

### 5.3 Custom Dashboard Integration

```elixir
defmodule MyAppWeb.CustomMetricsDashboard do
  @moduledoc """
  Custom real-time metrics dashboard with Chart.js integration.
  """

  use MyAppWeb, :live_view

  alias PrismaticWeb.Metrics.HistoryManager
  alias MyApp.Metrics.Analyzers.SeasonalAnalyzer

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(5_000, self(), :refresh)
    end

    {:ok,
      socket
      |> assign(metrics: %{}, analysis: %{}, seasonal: nil)
      |> load_all_data()
    }
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, load_all_data(socket)}
  end

  defp load_all_data(socket) do
    socket
    |> load_metrics()
    |> load_analysis()
    |> load_seasonal()
  end

  defp load_metrics(socket) do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, metrics} -> assign(socket, :metrics, metrics)
      _ -> socket
    end
  end

  defp load_analysis(socket) do
    # Load analysis for key metrics
    analyses = [:api_latency, :request_count, :error_rate]
    |> Enum.map(fn metric ->
      case HistoryManager.analyze_trends(metric) do
        {:ok, analysis} -> {metric, analysis}
        _ -> {metric, nil}
      end
    end)
    |> Enum.into(%{})

    assign(socket, :analysis, analyses)
  end

  defp load_seasonal(socket) do
    case SeasonalAnalyzer.analyze(:api_latency, window_hours: 168) do
      {:ok, seasonal} -> assign(socket, :seasonal, seasonal)
      _ -> socket
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 p-6">
      <!-- Summary Cards -->
      <.summary_card :for={{name, stats} <- @metrics} name={name} stats={stats} />

      <!-- Trend Analysis -->
      <div class="col-span-full">
        <h2 class="text-xl font-bold mb-4">Trend Analysis</h2>
        <div class="grid grid-cols-3 gap-4">
          <.trend_card :for={{metric, analysis} <- @analysis}
            :if={analysis}
            metric={metric}
            analysis={analysis} />
        </div>
      </div>

      <!-- Seasonal Patterns -->
      <div :if={@seasonal} class="col-span-full">
        <h2 class="text-xl font-bold mb-4">Seasonal Patterns</h2>
        <.seasonal_chart seasonal={@seasonal} />
      </div>
    </div>
    """
  end

  defp summary_card(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <h3 class="text-lg font-semibold text-gray-700"><%= @name %></h3>
      <p class="text-3xl font-bold text-blue-600"><%= @stats.current %></p>
      <div class="flex justify-between text-sm text-gray-500 mt-2">
        <span>Min: <%= @stats.min %></span>
        <span>Avg: <%= Float.round(@stats.avg, 2) %></span>
        <span>Max: <%= @stats.max %></span>
      </div>
    </div>
    """
  end

  defp trend_card(assigns) do
    direction_color = case assigns.analysis.trend.direction do
      :increasing -> "text-red-500"
      :decreasing -> "text-green-500"
      :stable -> "text-gray-500"
    end

    assigns = assign(assigns, :direction_color, direction_color)

    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <h4 class="font-semibold"><%= @metric %></h4>
      <p class={"text-lg font-bold #{@direction_color}"}>
        <%= @analysis.trend.direction %>
      </p>
      <p class="text-sm text-gray-500">
        Confidence: <%= Float.round(@analysis.trend.confidence * 100, 1) %>%
      </p>
      <p :if={@analysis.nabla_analysis} class="text-sm text-gray-500">
        Uncertainty: <%= Float.round(@analysis.nabla_analysis.uncertainty * 100, 1) %>%
      </p>
    </div>
    """
  end

  defp seasonal_chart(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <p class="text-gray-700">
        Strongest pattern: <strong><%= @seasonal.strongest_pattern %></strong>
      </p>
      <div id="seasonal-chart"
           phx-hook="SeasonalChart"
           data-hourly={Jason.encode!(@seasonal.hourly)} />
    </div>
    """
  end
end
```

### 5.4 Exporting Metrics to External Systems

```elixir
defmodule MyApp.Metrics.Exporters.Prometheus do
  @moduledoc """
  Export metrics in Prometheus format.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  @spec export :: String.t()
  def export do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} ->
        summary
        |> Enum.map(&format_metric/1)
        |> Enum.join("\n")

      {:error, _} ->
        ""
    end
  end

  defp format_metric({name, stats}) do
    """
    # HELP #{name} Collected metric
    # TYPE #{name} gauge
    #{name}_current #{stats.current}
    #{name}_min #{stats.min}
    #{name}_max #{stats.max}
    #{name}_avg #{stats.avg}
    #{name}_count #{stats.count}
    """
  end
end

defmodule MyApp.Metrics.Exporters.StatsD do
  @moduledoc """
  Export metrics to StatsD.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  @statsd_host "localhost"
  @statsd_port 8125

  def push_all do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} ->
        Enum.each(summary, &push_metric/1)
        :ok

      error ->
        error
    end
  end

  defp push_metric({name, stats}) do
    send_gauge("#{name}.current", stats.current)
    send_gauge("#{name}.avg", stats.avg)
    send_counter("#{name}.count", stats.count)
  end

  defp send_gauge(name, value) do
    send_to_statsd("#{name}:#{value}|g")
  end

  defp send_counter(name, value) do
    send_to_statsd("#{name}:#{value}|c")
  end

  defp send_to_statsd(message) do
    {:ok, socket} = :gen_udp.open(0)
    :gen_udp.send(socket, @statsd_host, @statsd_port, message)
    :gen_udp.close(socket)
  end
end
```

---

## Appendix A: Troubleshooting Guide

### Problem: Metrics Not Recording

```elixir
# 1. Verify HistoryManager is running
Process.whereis(PrismaticWeb.Metrics.HistoryManager)
# Should return a PID

# 2. Check ETS table exists
:ets.whereis(:metrics_history)
# Should return reference (not :undefined)

# 3. Check for errors in recording
case HistoryManager.record_metric(:test, 1.0) do
  :ok -> IO.puts("Recording works")
  {:error, reason} -> IO.puts("Error: #{inspect(reason)}")
end
```

### Problem: Analysis Returns Insufficient Data

```elixir
# Check how many entries exist
{:ok, history} = HistoryManager.get_recent_history(:my_metric, limit: 1000)
IO.puts("Entries: #{length(history)}")
# Need at least 3 entries for analysis

# Lower the window size
{:ok, analysis} = HistoryManager.analyze_trends(:my_metric, window_size: 10)
```

### Problem: Session Context Not Saving

```elixir
# 1. Check directory exists
File.mkdir_p!(".claude/session-context")

# 2. Try manual save
case HistoryManager.save_to_session_context() do
  :ok -> IO.puts("Saved successfully")
  {:error, reason} -> IO.puts("Error: #{inspect(reason)}")
end

# 3. Check for JSON serialization issues (tuple keys)
# ETS entries have tuple keys which may not serialize well
```

### Problem: Memory Growing Unbounded

```elixir
# 1. Check current buffer configuration
# Default is 1000 entries per metric

# 2. Reduce buffer size
# In config/config.exs:
config :prismatic_web, PrismaticWeb.Metrics.HistoryManager,
  buffer_size: 500

# 3. Force garbage collection
:erlang.garbage_collect()

# 4. Check ETS table size
:ets.info(:metrics_history, :size)
```

---

## Appendix B: Performance Reference

### Benchmarking Results

Run benchmarks with:
```bash
mix run apps/prismatic_web/benchmarks/metrics_history_benchmark.exs
```

Typical results on modern hardware:

| Operation | Target | Typical Result |
|-----------|--------|----------------|
| Single record | >10,000/sec | 50,000+/sec |
| Batch record (100) | >1,000/sec | 5,000+/sec |
| Retrieval (100 entries) | <10ms | 1-2ms |
| Retrieval (1000 entries) | <50ms | 5-10ms |
| Trend analysis (100 points) | <50ms | 10-20ms |
| Trend analysis (1000 points) | <100ms | 30-50ms |
| Full analysis | <200ms | 50-100ms |

### Memory Usage

| Entries per Metric | Approximate Memory |
|--------------------|-------------------|
| 100 | ~50 KB |
| 1,000 | ~500 KB |
| 10,000 | ~5 MB |

---

## Appendix C: API Reference

### HistoryManager

| Function | Parameters | Return |
|----------|------------|--------|
| `start_link/1` | `opts :: keyword()` | `{:ok, pid} \| {:error, term}` |
| `record_metric/3` | `name, value, context` | `:ok \| {:error, term}` |
| `get_recent_history/2` | `name, opts` | `{:ok, [entry]} \| {:error, term}` |
| `analyze_trends/2` | `name, opts` | `{:ok, analysis} \| {:error, term}` |
| `get_all_metrics_summary/0` | - | `{:ok, summary}` |
| `save_to_session_context/0` | - | `:ok \| {:error, term}` |
| `load_from_session_context/0` | - | `{:ok, count} \| {:error, term}` |

### Collector

| Function | Parameters | Return |
|----------|------------|--------|
| `start_link/1` | `opts :: keyword()` | `{:ok, pid}` |
| `record_latency/3` | `operation, duration_ms, metadata` | `:ok` |
| `record_throughput/3` | `operation, count, metadata` | `:ok` |
| `record_error/3` | `operation, error_type, metadata` | `:ok` |
| `update_circuit_breaker/3` | `name, state, metadata` | `:ok` |
| `get_all_metrics/0` | - | `{:ok, metrics}` |

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-28
**Maintained by**: Prismatic Platform Team
**AIAD Compliant**: YES
**NO MERCY / NO DOUBTS**: ENFORCED

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
