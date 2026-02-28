# Metrics Integration Quick Start

**Get Started in 5 Minutes** | **Prismatic Platform**

---

## TL;DR

```elixir
# 1. Record metrics
:ok = PrismaticWeb.Metrics.HistoryManager.record_metric(:api_latency, 150.5)

# 2. Get history
{:ok, history} = PrismaticWeb.Metrics.HistoryManager.get_recent_history(:api_latency)

# 3. Analyze trends
{:ok, analysis} = PrismaticWeb.Metrics.HistoryManager.analyze_trends(:api_latency)

# Done! You have persistent, intelligent metrics.
```

---

## Step 1: Verify Setup (30 seconds)

The HistoryManager starts automatically with your application. Verify:

```elixir
# In IEx
Process.whereis(PrismaticWeb.Metrics.HistoryManager)
# => #PID<0.1234.0>  (Success!)
```

If `nil`, start manually:
```elixir
{:ok, _} = PrismaticWeb.Metrics.HistoryManager.start_link([])
```

---

## Step 2: Record Your First Metrics (1 minute)

```elixir
alias PrismaticWeb.Metrics.HistoryManager

# Basic recording
:ok = HistoryManager.record_metric(:page_load_time, 1250)

# With context (recommended)
:ok = HistoryManager.record_metric(:page_load_time, 1250, %{
  page: "/dashboard",
  user_id: 123,
  browser: "Chrome"
})

# Different metric types
:ok = HistoryManager.record_metric(:cpu_percent, 45.5)
:ok = HistoryManager.record_metric(:active_users, 1500)
:ok = HistoryManager.record_metric(:error_rate, 0.02)
```

---

## Step 3: Retrieve and Analyze (2 minutes)

### Get Recent History

```elixir
# Last 100 entries (default)
{:ok, history} = HistoryManager.get_recent_history(:page_load_time)

# Limit results
{:ok, last_10} = HistoryManager.get_recent_history(:page_load_time, limit: 10)

# Each entry contains:
# %{timestamp: ~U[2025-12-28 10:30:00Z], value: 1250, context: %{...}}
```

### Get Summary Statistics

```elixir
{:ok, summary} = HistoryManager.get_all_metrics_summary()

# Returns:
# %{
#   page_load_time: %{
#     current: 1250,
#     count: 45,
#     min: 500,
#     max: 3000,
#     avg: 1100.5,
#     recent_history: [1250, 1100, 1200, 1150, 1300]
#   },
#   cpu_percent: %{...},
#   ...
# }
```

### Analyze Trends

```elixir
{:ok, analysis} = HistoryManager.analyze_trends(:page_load_time)

# Returns:
# %{
#   trend: %{direction: :stable, slope: 0.01, confidence: 0.72},
#   anomalies: [],
#   recommendations: ["Metric shows stable behavior"],
#   nabla_analysis: %{uncertainty: 0.15, ...}
# }
```

---

## Step 4: Common Patterns (1 minute)

### Pattern A: Wrap in a Module

```elixir
defmodule MyApp.Metrics do
  alias PrismaticWeb.Metrics.HistoryManager

  def record_latency(endpoint, ms), do:
    HistoryManager.record_metric(:api_latency, ms, %{endpoint: endpoint})

  def record_error(type), do:
    HistoryManager.record_metric(:errors, 1, %{error_type: type})
end
```

### Pattern B: Plug Middleware

```elixir
defmodule MyAppWeb.MetricsPlug do
  import Plug.Conn
  alias PrismaticWeb.Metrics.HistoryManager

  def init(opts), do: opts

  def call(conn, _) do
    start = System.monotonic_time(:microsecond)
    register_before_send(conn, fn conn ->
      duration = (System.monotonic_time(:microsecond) - start) / 1000
      HistoryManager.record_metric(:request_latency, duration, %{
        path: conn.request_path,
        status: conn.status
      })
      conn
    end)
  end
end

# In router.ex:
plug MyAppWeb.MetricsPlug
```

### Pattern C: LiveView Dashboard

```elixir
def mount(_, _, socket) do
  if connected?(socket), do: :timer.send_interval(5000, :refresh)
  {:ok, load_metrics(socket)}
end

def handle_info(:refresh, socket), do: {:noreply, load_metrics(socket)}

defp load_metrics(socket) do
  {:ok, summary} = HistoryManager.get_all_metrics_summary()
  assign(socket, :metrics, summary)
end
```

---

## Configuration Reference

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.Metrics.HistoryManager,
  buffer_size: 1_000,              # Max entries per metric
  retention_hours: 24,             # Auto-cleanup age
  session_save_interval: 300_000,  # Save every 5 min (ms)
  enable_3nl: true,                # Trend analysis
  enable_nabla: true               # Uncertainty quantification
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| `{:error, :metric_not_found}` | Metric has no recorded values yet |
| `{:error, :insufficient_data}` | Need at least 3 values for analysis |
| HistoryManager not running | Add to supervision tree or call `start_link/1` |
| High memory usage | Reduce `buffer_size` in config |

---

## Best Practices Checklist

- [ ] Use atoms for metric names (`:api_latency` not `"api_latency"`)
- [ ] Include relevant context with each recording
- [ ] Wrap in domain-specific module for consistency
- [ ] Add Plug for automatic request metrics
- [ ] Check `uncertainty` before acting on analysis
- [ ] Use `limit` option for large history queries

---

## Next Steps

- **[Complete Guide](../tutorials/metrics-system-complete-guide.md)** - Deep dive into all features
- **[Architecture](../architecture/metrics-history-architecture.md)** - Design decisions explained
- **[Cookbook](../cookbook/metrics-recipes.md)** - Ready-to-use patterns

---

**Time to Value**: 5 minutes
**Documentation Version**: 1.0.0
**AIAD Compliant**: YES

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
