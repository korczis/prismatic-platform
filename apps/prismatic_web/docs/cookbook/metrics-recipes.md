# Metrics Cookbook

**Ready-to-Use Recipes for Common Patterns**

---

## Table of Contents

1. [Basic Recording Patterns](#1-basic-recording-patterns)
2. [Request Tracking](#2-request-tracking)
3. [Business Metrics](#3-business-metrics)
4. [Alerting and Monitoring](#4-alerting-and-monitoring)
5. [Dashboard Integration](#5-dashboard-integration)
6. [Custom Metric Types](#6-custom-metric-types)
7. [Export and Integration](#7-export-and-integration)
8. [Testing Patterns](#8-testing-patterns)

---

## 1. Basic Recording Patterns

### Recipe 1.1: Simple Metric Recording

```elixir
alias PrismaticWeb.Metrics.HistoryManager

# Record a numeric value
:ok = HistoryManager.record_metric(:page_load_time, 1250)

# Record with context
:ok = HistoryManager.record_metric(:page_load_time, 1250, %{
  page: "/dashboard",
  user_id: 123
})
```

### Recipe 1.2: Timing a Function

```elixir
defmodule MyApp.Timer do
  alias PrismaticWeb.Metrics.HistoryManager

  def time(metric_name, context \\ %{}, fun) when is_function(fun, 0) do
    start = System.monotonic_time(:microsecond)
    result = fun.()
    duration_ms = (System.monotonic_time(:microsecond) - start) / 1000

    HistoryManager.record_metric(metric_name, duration_ms, context)

    result
  end
end

# Usage
MyApp.Timer.time(:database_query, %{table: "users"}, fn ->
  Repo.all(User)
end)
```

### Recipe 1.3: Centralized Metrics Module

```elixir
defmodule MyApp.Metrics do
  @moduledoc """
  Centralized metrics recording with consistent naming and context.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  # API Metrics
  def record_api_latency(endpoint, duration_ms, opts \\ []) do
    HistoryManager.record_metric(:api_latency, duration_ms, %{
      endpoint: endpoint,
      method: Keyword.get(opts, :method, "GET"),
      status: Keyword.get(opts, :status),
      recorded_at: DateTime.utc_now()
    })
  end

  def record_api_error(endpoint, error_type, details \\ %{}) do
    HistoryManager.record_metric(:api_errors, 1, Map.merge(%{
      endpoint: endpoint,
      error_type: error_type
    }, details))
  end

  # Business Metrics
  def record_order(amount, currency \\ "USD") do
    HistoryManager.record_metric(:order_amount, amount, %{
      currency: currency,
      recorded_at: DateTime.utc_now()
    })
  end

  def record_signup(source \\ "organic") do
    HistoryManager.record_metric(:signups, 1, %{source: source})
  end

  # System Metrics
  def record_memory_usage(mb) do
    HistoryManager.record_metric(:memory_mb, mb, %{
      node: Node.self()
    })
  end

  def record_cpu_usage(percent) do
    HistoryManager.record_metric(:cpu_percent, percent, %{
      node: Node.self()
    })
  end
end
```

---

## 2. Request Tracking

### Recipe 2.1: Plug for Automatic Request Metrics

```elixir
defmodule MyAppWeb.Plugs.RequestMetrics do
  @moduledoc """
  Automatically records latency for all requests.
  Add to your router: `plug MyAppWeb.Plugs.RequestMetrics`
  """

  import Plug.Conn
  alias PrismaticWeb.Metrics.HistoryManager

  def init(opts), do: opts

  def call(conn, _opts) do
    start_time = System.monotonic_time(:microsecond)

    register_before_send(conn, fn conn ->
      duration_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

      HistoryManager.record_metric(:http_request, duration_ms, %{
        method: conn.method,
        path: normalize_path(conn.request_path),
        status: conn.status,
        content_type: get_resp_header(conn, "content-type") |> List.first()
      })

      conn
    end)
  end

  # Normalize paths like /users/123 to /users/:id
  defp normalize_path(path) do
    path
    |> String.split("/")
    |> Enum.map(fn
      segment when byte_size(segment) > 0 ->
        case Integer.parse(segment) do
          {_, ""} -> ":id"
          _ -> segment
        end
      segment -> segment
    end)
    |> Enum.join("/")
  end
end
```

### Recipe 2.2: LiveView Request Tracking

```elixir
defmodule MyAppWeb.MetricsHooks do
  @moduledoc """
  Phoenix LiveView hooks for metrics tracking.
  """

  import Phoenix.LiveView
  alias PrismaticWeb.Metrics.HistoryManager

  def on_mount(:track_navigation, _params, _session, socket) do
    {:cont,
      socket
      |> attach_hook(:metrics, :handle_params, &track_navigation/3)
      |> attach_hook(:metrics_event, :handle_event, &track_event/3)
    }
  end

  defp track_navigation(_params, uri, socket) do
    HistoryManager.record_metric(:liveview_navigation, 1, %{
      path: URI.parse(uri).path,
      view: socket.view |> to_string()
    })
    {:cont, socket}
  end

  defp track_event(event, _params, socket) do
    HistoryManager.record_metric(:liveview_event, 1, %{
      event: event,
      view: socket.view |> to_string()
    })
    {:cont, socket}
  end
end

# In your LiveView:
# on_mount {MyAppWeb.MetricsHooks, :track_navigation}
```

### Recipe 2.3: GraphQL Request Tracking

```elixir
defmodule MyAppWeb.Absinthe.MetricsMiddleware do
  @behaviour Absinthe.Middleware

  alias PrismaticWeb.Metrics.HistoryManager

  def call(resolution, _config) do
    start_time = System.monotonic_time(:microsecond)

    resolution = Absinthe.Resolution.call(resolution, resolution.middleware)

    duration_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

    HistoryManager.record_metric(:graphql_resolver, duration_ms, %{
      field: resolution.definition.name,
      parent_type: resolution.parent_type.name,
      has_errors: resolution.errors != []
    })

    resolution
  end
end
```

---

## 3. Business Metrics

### Recipe 3.1: E-commerce Metrics

```elixir
defmodule MyApp.Metrics.Ecommerce do
  alias PrismaticWeb.Metrics.HistoryManager

  def record_cart_add(product_id, quantity, price) do
    HistoryManager.record_metric(:cart_add, price * quantity, %{
      product_id: product_id,
      quantity: quantity,
      unit_price: price
    })
  end

  def record_checkout_start(cart_total, item_count) do
    HistoryManager.record_metric(:checkout_start, cart_total, %{
      item_count: item_count
    })
  end

  def record_order_complete(order_id, total, payment_method) do
    HistoryManager.record_metric(:order_complete, total, %{
      order_id: order_id,
      payment_method: payment_method
    })
  end

  def record_abandoned_cart(cart_id, value) do
    HistoryManager.record_metric(:cart_abandoned, value, %{
      cart_id: cart_id
    })
  end

  # Calculate conversion rate
  def conversion_rate do
    with {:ok, checkouts} <- HistoryManager.get_recent_history(:checkout_start, limit: 1000),
         {:ok, completions} <- HistoryManager.get_recent_history(:order_complete, limit: 1000) do
      if length(checkouts) > 0 do
        {:ok, length(completions) / length(checkouts) * 100}
      else
        {:ok, 0.0}
      end
    end
  end
end
```

### Recipe 3.2: SaaS Metrics

```elixir
defmodule MyApp.Metrics.SaaS do
  alias PrismaticWeb.Metrics.HistoryManager

  # User engagement
  def record_login(user_id, plan) do
    HistoryManager.record_metric(:user_login, 1, %{
      user_id: user_id,
      plan: plan
    })
  end

  def record_feature_use(feature_name, user_id) do
    HistoryManager.record_metric(:feature_usage, 1, %{
      feature: feature_name,
      user_id: user_id
    })
  end

  # Revenue
  def record_subscription_revenue(amount, plan, billing_cycle) do
    HistoryManager.record_metric(:subscription_revenue, amount, %{
      plan: plan,
      billing_cycle: billing_cycle
    })
  end

  def record_churn(user_id, plan, mrr_lost) do
    HistoryManager.record_metric(:churn, mrr_lost, %{
      user_id: user_id,
      plan: plan
    })
  end

  # API usage
  def record_api_call(endpoint, user_id, plan) do
    HistoryManager.record_metric(:api_usage, 1, %{
      endpoint: endpoint,
      user_id: user_id,
      plan: plan
    })
  end

  # Usage limits
  def record_quota_usage(resource, current, limit, user_id) do
    usage_percent = if limit > 0, do: current / limit * 100, else: 0
    HistoryManager.record_metric(:quota_usage, usage_percent, %{
      resource: resource,
      user_id: user_id,
      current: current,
      limit: limit
    })
  end
end
```

---

## 4. Alerting and Monitoring

### Recipe 4.1: Threshold-Based Alerter

```elixir
defmodule MyApp.MetricsAlerter do
  use GenServer
  require Logger

  alias PrismaticWeb.Metrics.HistoryManager

  @check_interval 60_000  # 1 minute
  @thresholds %{
    api_latency: %{warning: 500, critical: 1000},
    error_rate: %{warning: 1.0, critical: 5.0},
    memory_mb: %{warning: 1024, critical: 2048}
  }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    schedule_check()
    {:ok, %{last_alerts: %{}}}
  end

  def handle_info(:check, state) do
    new_alerts = check_all_thresholds()
    send_new_alerts(new_alerts, state.last_alerts)
    schedule_check()
    {:noreply, %{state | last_alerts: new_alerts}}
  end

  defp schedule_check, do: Process.send_after(self(), :check, @check_interval)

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
        _ -> acc
      end
    end)
  end

  defp send_new_alerts(current, previous) do
    Enum.each(current, fn {metric, {level, value}} ->
      prev_level = case Map.get(previous, metric) do
        {l, _} -> l
        _ -> :ok
      end

      if level != :ok and level != prev_level do
        send_alert(metric, level, value)
      end
    end)
  end

  defp send_alert(metric, level, value) do
    Logger.warning("[ALERT] #{level}: #{metric} = #{value}")
    # Add: Slack, PagerDuty, email, etc.
  end
end
```

### Recipe 4.2: Trend-Based Alerter

```elixir
defmodule MyApp.TrendAlerter do
  alias PrismaticWeb.Metrics.HistoryManager

  def check_degradation(metric_name, opts \\ []) do
    slope_threshold = Keyword.get(opts, :slope_threshold, 0.1)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    case HistoryManager.analyze_trends(metric_name) do
      {:ok, %{trend: %{direction: :increasing, slope: slope, confidence: conf}}}
      when slope > slope_threshold and conf >= confidence_threshold ->
        {:alert, :degrading, %{slope: slope, confidence: conf}}

      {:ok, %{nabla_analysis: %{uncertainty: unc}}} when unc > 0.5 ->
        {:warn, :high_uncertainty, %{uncertainty: unc}}

      {:ok, _} ->
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  def check_all_critical_metrics do
    critical_metrics = [:api_latency, :error_rate, :response_time]

    Enum.map(critical_metrics, fn metric ->
      {metric, check_degradation(metric)}
    end)
    |> Enum.filter(fn {_, result} -> result != :ok end)
  end
end
```

---

## 5. Dashboard Integration

### Recipe 5.1: Real-Time LiveView Dashboard

```elixir
defmodule MyAppWeb.MetricsDashboardLive do
  use MyAppWeb, :live_view

  alias PrismaticWeb.Metrics.HistoryManager

  @refresh_interval 5_000

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, :refresh)
    end

    {:ok, load_data(socket)}
  end

  def handle_info(:refresh, socket) do
    {:noreply, load_data(socket)}
  end

  defp load_data(socket) do
    {:ok, summary} = HistoryManager.get_all_metrics_summary()
    {:ok, latency_analysis} = HistoryManager.analyze_trends(:api_latency)
    {:ok, latency_history} = HistoryManager.get_recent_history(:api_latency, limit: 50)

    socket
    |> assign(:summary, summary)
    |> assign(:latency_analysis, latency_analysis)
    |> assign(:latency_chart_data, format_chart_data(latency_history))
  end

  defp format_chart_data(history) do
    history
    |> Enum.reverse()
    |> Enum.map(fn entry ->
      %{
        x: DateTime.to_unix(entry.timestamp, :millisecond),
        y: entry.value
      }
    end)
    |> Jason.encode!()
  end

  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <h1 class="text-2xl font-bold">Metrics Dashboard</h1>

      <!-- Summary Cards -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.metric_card
          :for={{name, stats} <- @summary}
          name={name}
          value={stats.current}
          avg={stats.avg}
          trend_class={trend_class(name, @latency_analysis)}
        />
      </div>

      <!-- Latency Chart -->
      <div class="bg-white rounded-lg shadow p-4">
        <h2 class="text-lg font-semibold mb-4">API Latency (Last 50)</h2>
        <div
          id="latency-chart"
          phx-hook="LineChart"
          data-values={@latency_chart_data}
          class="h-64"
        />
      </div>

      <!-- Trend Analysis -->
      <div :if={@latency_analysis} class="bg-white rounded-lg shadow p-4">
        <h2 class="text-lg font-semibold mb-2">Trend Analysis</h2>
        <p>Direction: <strong><%= @latency_analysis.trend.direction %></strong></p>
        <p>Confidence: <%= Float.round(@latency_analysis.trend.confidence * 100, 1) %>%</p>
        <p :if={@latency_analysis[:nabla_analysis]}>
          Uncertainty: <%= Float.round(@latency_analysis.nabla_analysis.uncertainty * 100, 1) %>%
        </p>
      </div>
    </div>
    """
  end

  defp trend_class(name, analysis) when name == :api_latency do
    case analysis[:trend][:direction] do
      :increasing -> "text-red-500"
      :decreasing -> "text-green-500"
      _ -> "text-gray-500"
    end
  end
  defp trend_class(_, _), do: "text-gray-500"

  attr :name, :atom, required: true
  attr :value, :any, required: true
  attr :avg, :float, required: true
  attr :trend_class, :string, default: ""

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <h3 class="text-sm text-gray-500"><%= @name %></h3>
      <p class={"text-2xl font-bold #{@trend_class}"}>
        <%= format_value(@value) %>
      </p>
      <p class="text-sm text-gray-400">Avg: <%= Float.round(@avg || 0.0, 2) %></p>
    </div>
    """
  end

  defp format_value(nil), do: "N/A"
  defp format_value(v) when is_float(v), do: Float.round(v, 2)
  defp format_value(v), do: v
end
```

### Recipe 5.2: Chart.js Integration Hook

```javascript
// assets/js/hooks/line_chart.js
import Chart from 'chart.js/auto';

export const LineChart = {
  mounted() {
    this.chart = null;
    this.renderChart();
  },

  updated() {
    this.renderChart();
  },

  renderChart() {
    const data = JSON.parse(this.el.dataset.values);

    if (this.chart) {
      this.chart.data.datasets[0].data = data;
      this.chart.update('none');
      return;
    }

    const ctx = this.el.getContext('2d');
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        datasets: [{
          label: 'Value',
          data: data,
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          fill: true,
          tension: 0.1
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          x: {
            type: 'time',
            time: { unit: 'minute' }
          },
          y: {
            beginAtZero: true
          }
        }
      }
    });
  }
};
```

---

## 6. Custom Metric Types

### Recipe 6.1: Histogram Metrics

```elixir
defmodule MyApp.Metrics.Histogram do
  alias PrismaticWeb.Metrics.HistoryManager

  @default_buckets [10, 50, 100, 250, 500, 1000, 2500, 5000, 10000]

  def record(name, value, opts \\ []) do
    buckets = Keyword.get(opts, :buckets, @default_buckets)
    context = Keyword.get(opts, :context, %{})

    bucket = Enum.find(buckets, :infinity, &(value <= &1))

    HistoryManager.record_metric(name, value, Map.merge(context, %{
      type: :histogram,
      bucket: bucket
    }))
  end

  def get_distribution(name, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    case HistoryManager.get_recent_history(name, limit: limit) do
      {:ok, history} ->
        distribution = history
        |> Enum.group_by(& &1.context[:bucket])
        |> Enum.map(fn {bucket, entries} ->
          {bucket, length(entries)}
        end)
        |> Enum.sort_by(fn {bucket, _} ->
          if bucket == :infinity, do: Float.max_finite(), else: bucket
        end)

        {:ok, distribution}

      error -> error
    end
  end
end
```

### Recipe 6.2: Rate Metrics

```elixir
defmodule MyApp.Metrics.Rate do
  alias PrismaticWeb.Metrics.HistoryManager

  def record_event(name, context \\ %{}) do
    HistoryManager.record_metric(name, 1, Map.merge(context, %{
      type: :rate_event
    }))
  end

  def get_rate(name, window_seconds \\ 60) do
    since = DateTime.add(DateTime.utc_now(), -window_seconds)

    case HistoryManager.get_recent_history(name, since: since) do
      {:ok, history} ->
        count = length(history)
        rate = count / window_seconds
        {:ok, %{count: count, rate_per_second: rate, window: window_seconds}}

      error -> error
    end
  end

  def get_rate_by_context(name, context_key, window_seconds \\ 60) do
    since = DateTime.add(DateTime.utc_now(), -window_seconds)

    case HistoryManager.get_recent_history(name, since: since) do
      {:ok, history} ->
        rates = history
        |> Enum.group_by(& &1.context[context_key])
        |> Enum.map(fn {key, entries} ->
          {key, length(entries) / window_seconds}
        end)
        |> Enum.into(%{})

        {:ok, rates}

      error -> error
    end
  end
end
```

### Recipe 6.3: Counter Metrics with Delta

```elixir
defmodule MyApp.Metrics.Counter do
  alias PrismaticWeb.Metrics.HistoryManager

  def record(name, absolute_value, context \\ %{}) do
    delta = case HistoryManager.get_recent_history(name, limit: 1) do
      {:ok, [%{value: prev} | _]} -> absolute_value - prev
      _ -> absolute_value
    end

    HistoryManager.record_metric(name, absolute_value, Map.merge(context, %{
      type: :counter,
      delta: delta
    }))
  end

  def get_delta_rate(name, window_seconds \\ 60) do
    since = DateTime.add(DateTime.utc_now(), -window_seconds)

    case HistoryManager.get_recent_history(name, since: since) do
      {:ok, history} when length(history) >= 2 ->
        deltas = history
        |> Enum.map(& &1.context[:delta])
        |> Enum.filter(&is_number/1)

        total_delta = Enum.sum(deltas)
        rate = total_delta / window_seconds

        {:ok, %{total_delta: total_delta, rate_per_second: rate}}

      {:ok, _} -> {:error, :insufficient_data}
      error -> error
    end
  end
end
```

---

## 7. Export and Integration

### Recipe 7.1: Prometheus Exporter

```elixir
defmodule MyApp.Metrics.PrometheusExporter do
  alias PrismaticWeb.Metrics.HistoryManager

  def export do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} ->
        summary
        |> Enum.flat_map(&format_metric/1)
        |> Enum.join("\n")

      {:error, _} -> ""
    end
  end

  defp format_metric({name, stats}) do
    metric_name = Atom.to_string(name) |> String.replace("-", "_")
    [
      "# HELP #{metric_name} Prismatic metric",
      "# TYPE #{metric_name} gauge",
      "#{metric_name}{stat=\"current\"} #{stats.current || 0}",
      "#{metric_name}{stat=\"min\"} #{stats.min || 0}",
      "#{metric_name}{stat=\"max\"} #{stats.max || 0}",
      "#{metric_name}{stat=\"avg\"} #{stats.avg || 0}",
      "#{metric_name}_total #{stats.count || 0}"
    ]
  end
end

# Phoenix endpoint:
defmodule MyAppWeb.PrometheusController do
  use MyAppWeb, :controller

  def metrics(conn, _params) do
    metrics_text = MyApp.Metrics.PrometheusExporter.export()
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, metrics_text)
  end
end
```

### Recipe 7.2: JSON API Export

```elixir
defmodule MyAppWeb.MetricsApiController do
  use MyAppWeb, :controller

  alias PrismaticWeb.Metrics.HistoryManager

  def summary(conn, _params) do
    {:ok, summary} = HistoryManager.get_all_metrics_summary()
    json(conn, %{data: summary, timestamp: DateTime.utc_now()})
  end

  def history(conn, %{"metric" => metric_name, "limit" => limit}) do
    metric = String.to_existing_atom(metric_name)
    limit = String.to_integer(limit)

    case HistoryManager.get_recent_history(metric, limit: limit) do
      {:ok, history} ->
        json(conn, %{data: history, metric: metric_name})
      {:error, reason} ->
        conn |> put_status(404) |> json(%{error: reason})
    end
  end

  def analysis(conn, %{"metric" => metric_name}) do
    metric = String.to_existing_atom(metric_name)

    case HistoryManager.analyze_trends(metric) do
      {:ok, analysis} ->
        json(conn, %{data: analysis, metric: metric_name})
      {:error, reason} ->
        conn |> put_status(400) |> json(%{error: reason})
    end
  end
end
```

### Recipe 7.3: Webhook Push

```elixir
defmodule MyApp.Metrics.WebhookPusher do
  use GenServer
  require Logger

  alias PrismaticWeb.Metrics.HistoryManager

  @push_interval 60_000  # 1 minute

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    webhook_url = Keyword.fetch!(opts, :webhook_url)
    schedule_push()
    {:ok, %{webhook_url: webhook_url}}
  end

  def handle_info(:push, state) do
    push_metrics(state.webhook_url)
    schedule_push()
    {:noreply, state}
  end

  defp schedule_push, do: Process.send_after(self(), :push, @push_interval)

  defp push_metrics(url) do
    {:ok, summary} = HistoryManager.get_all_metrics_summary()

    payload = %{
      timestamp: DateTime.utc_now(),
      source: "prismatic",
      metrics: summary
    }

    case HTTPoison.post(url, Jason.encode!(payload), [{"Content-Type", "application/json"}]) do
      {:ok, %{status_code: 200}} ->
        Logger.debug("Metrics pushed successfully")
      {:error, reason} ->
        Logger.warning("Failed to push metrics: #{inspect(reason)}")
    end
  end
end
```

---

## 8. Testing Patterns

### Recipe 8.1: Test Helpers

```elixir
defmodule MyApp.MetricsTestHelpers do
  alias PrismaticWeb.Metrics.HistoryManager

  @ets_table :metrics_history

  def clear_metrics do
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end
  end

  def seed_metrics(metric_name, values) do
    now = DateTime.utc_now()
    Enum.with_index(values)
    |> Enum.each(fn {value, i} ->
      ts = DateTime.add(now, -i)
      :ets.insert(@ets_table, {
        {metric_name, ts},
        %{timestamp: ts, value: value, context: %{}}
      })
    end)
  end

  def assert_metric_recorded(metric_name, expected_value \\ nil) do
    case HistoryManager.get_recent_history(metric_name, limit: 1) do
      {:ok, [%{value: value} | _]} ->
        if expected_value, do: assert value == expected_value
        :ok
      _ ->
        flunk("Expected metric #{metric_name} to be recorded")
    end
  end

  def wait_for_metric(metric_name, timeout \\ 1000) do
    Task.async(fn ->
      Stream.repeatedly(fn ->
        case HistoryManager.get_recent_history(metric_name, limit: 1) do
          {:ok, [_ | _]} -> :found
          _ ->
            Process.sleep(50)
            :not_found
        end
      end)
      |> Enum.find(&(&1 == :found))
    end)
    |> Task.await(timeout)
  end
end
```

### Recipe 8.2: Testing Metrics Recording

```elixir
defmodule MyApp.MetricsTest do
  use ExUnit.Case, async: false

  import MyApp.MetricsTestHelpers

  alias PrismaticWeb.Metrics.HistoryManager

  setup do
    clear_metrics()
    :ok
  end

  test "records API latency metric" do
    MyApp.Metrics.record_api_latency("/api/users", 150.5)

    assert_metric_recorded(:api_latency, 150.5)
  end

  test "trend analysis works with seeded data" do
    seed_metrics(:test_metric, [1.0, 2.0, 3.0, 4.0, 5.0])

    {:ok, analysis} = HistoryManager.analyze_trends(:test_metric)

    assert analysis.trend.direction in [:increasing, :decreasing, :stable]
    assert is_number(analysis.trend.slope)
  end

  test "handles concurrent metric recording" do
    tasks = for i <- 1..100 do
      Task.async(fn ->
        HistoryManager.record_metric(:concurrent_test, i)
      end)
    end

    results = Task.await_many(tasks, 5000)

    assert Enum.all?(results, &(&1 == :ok))
  end
end
```

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-28
**AIAD Compliant**: YES

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
