# Interactive Components Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-23
**Focus**: Kino library integration with Prismatic platform

---

## Overview

Interactive components transform static notebooks into dynamic, interactive applications using the Kino library. This guide covers all available interactive widgets, their integration with Prismatic platform components, and practical examples.

## Core Kino Libraries

### Essential Dependencies

```elixir
Mix.install([
  # Core Kino library
  {:kino, "~> 0.12"},

  # Database integration
  {:kino_db, "~> 0.2"},

  # Data visualization
  {:kino_vega_lite, "~> 0.1"},

  # HTTP requests
  {:kino_req, "~> 0.1"},

  # Explorer dataframes
  {:kino_explorer, "~> 0.1"},

  # Custom Prismatic widgets
  {:kino_prismatic, path: "lib/kino_prismatic"}
])
```

## Input Widgets

### Text Inputs

```elixir
# Basic text input
hostname = Kino.Input.text("Database Hostname", default: "localhost")
port = Kino.Input.number("Port", default: 5432)
database = Kino.Input.text("Database Name", default: "prismatic_dev")

# Password input (hidden)
password = Kino.Input.password("Database Password")

# Multi-line text
query = Kino.Input.textarea("SQL Query", default: """
SELECT adapter_type, COUNT(*) as operations,
       AVG(response_time_ms) as avg_response_time
FROM storage_operations
WHERE created_at >= NOW() - INTERVAL '1 hour'
GROUP BY adapter_type
ORDER BY operations DESC;
""")

# URL input with validation
api_endpoint = Kino.Input.url("API Endpoint",
  default: "https://prismatic-platform.com/api/v1")
```

### Selection Widgets

```elixir
# Dropdown selection
storage_adapter = Kino.Input.select("Storage Adapter", [
  {"ETS (In-Memory)", :ets},
  {"PostgreSQL", :ecto},
  {"Meilisearch", :meilisearch},
  {"KuzuDB", :kuzudb}
])

# Multi-select
osint_categories = Kino.Input.select("OSINT Categories", [
  {"Czech Sources", :czech},
  {"Global Sources", :global},
  {"Sanctions", :sanctions},
  {"EU Sources", :eu}
], multi: true)

# Radio buttons
log_level = Kino.Input.radio("Log Level", [
  {"Debug", :debug},
  {"Info", :info},
  {"Warning", :warning},
  {"Error", :error}
])
```

### Range & Numeric Inputs

```elixir
# Range slider
connection_pool_size = Kino.Input.range("Connection Pool Size",
  min: 1, max: 50, default: 10, step: 1)

# Number input with validation
timeout_ms = Kino.Input.number("Timeout (ms)",
  min: 1000, max: 30000, default: 5000)

# Date/time inputs
start_date = Kino.Input.date("Analysis Start Date")
end_date = Kino.Input.date("Analysis End Date")
```

### File & Data Inputs

```elixir
# File upload
csv_file = Kino.Input.file("Upload CSV Data")

# Color picker (useful for dashboard theming)
chart_color = Kino.Input.color("Chart Color", default: "#3b82f6")

# Checkbox
enable_caching = Kino.Input.checkbox("Enable Caching", default: true)
```

## Interactive Controls

### Buttons & Actions

```elixir
# Action buttons
refresh_btn = Kino.Control.button("Refresh Data")
export_btn = Kino.Control.button("Export Results")
clear_cache_btn = Kino.Control.button("Clear Cache", variant: :danger)

# Button with custom styling
analyze_btn = Kino.Control.button("Run Analysis",
  variant: :primary,
  disabled: false)

# Event handling
refresh_btn
|> Kino.Control.stream()
|> Stream.each(fn _event ->
  # Refresh logic here
  IO.puts("Refreshing data...")
  new_data = fetch_latest_metrics()
  update_dashboard(new_data)
end)
|> Stream.run()
```

### Form Composition

```elixir
# Combine multiple inputs into a form
connection_form = Kino.Control.form([
  hostname: Kino.Input.text("Hostname", default: "localhost"),
  port: Kino.Input.number("Port", default: 5432),
  database: Kino.Input.text("Database", default: "prismatic_dev"),
  ssl: Kino.Input.checkbox("Use SSL", default: true)
], submit: "Connect")

# Handle form submission
connection_form
|> Kino.Control.stream()
|> Stream.each(fn %{data: config} ->
  case connect_to_database(config) do
    {:ok, conn} ->
      Kino.render("✅ Connected successfully!")
    {:error, reason} ->
      Kino.render("❌ Connection failed: #{reason}")
  end
end)
|> Stream.run()
```

## Data Visualization

### Charts with VegaLite

```elixir
# Real-time system metrics chart
system_chart = Kino.VegaLite.new(%{
  "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
  "width" => 600,
  "height" => 400,
  "mark" => %{
    "type" => "line",
    "point" => true,
    "tooltip" => true
  },
  "encoding" => %{
    "x" => %{
      "field" => "timestamp",
      "type" => "temporal",
      "title" => "Time"
    },
    "y" => %{
      "field" => "cpu_usage",
      "type" => "quantitative",
      "title" => "CPU Usage (%)"
    },
    "color" => %{
      "field" => "node",
      "type" => "nominal",
      "title" => "Node"
    }
  }
})

# Stream real-time data
Task.start(fn ->
  Stream.interval(1000)
  |> Stream.each(fn _ ->
    metrics = collect_system_metrics()
    Kino.VegaLite.push(system_chart, metrics)
  end)
  |> Stream.run()
end)

system_chart
```

### Performance Heatmap

```elixir
# Storage adapter performance heatmap
performance_heatmap = Kino.VegaLite.new(%{
  "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
  "mark" => "rect",
  "encoding" => %{
    "x" => %{"field" => "adapter", "type" => "nominal", "title" => "Storage Adapter"},
    "y" => %{"field" => "operation", "type" => "nominal", "title" => "Operation"},
    "color" => %{
      "field" => "response_time",
      "type" => "quantitative",
      "title" => "Response Time (ms)",
      "scale" => %{"scheme" => "viridis"}
    }
  }
})

# Load performance data
performance_data = [
  %{adapter: "ETS", operation: "get", response_time: 0.1},
  %{adapter: "ETS", operation: "put", response_time: 0.2},
  %{adapter: "PostgreSQL", operation: "get", response_time: 15.5},
  %{adapter: "PostgreSQL", operation: "put", response_time: 25.8},
  %{adapter: "Meilisearch", operation: "search", response_time: 45.2},
  %{adapter: "KuzuDB", operation: "query", response_time: 120.3}
]

Kino.VegaLite.push_many(performance_heatmap, performance_data)
performance_heatmap
```

### Multi-Series Dashboard

```elixir
# Comprehensive system dashboard
dashboard_chart = Kino.VegaLite.new(%{
  "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
  "vconcat" => [
    # CPU Usage
    %{
      "width" => 600,
      "height" => 150,
      "mark" => "area",
      "encoding" => %{
        "x" => %{"field" => "time", "type" => "temporal"},
        "y" => %{"field" => "cpu", "type" => "quantitative", "scale" => %{"domain" => [0, 100]}}
      },
      "title" => "CPU Usage (%)"
    },
    # Memory Usage
    %{
      "width" => 600,
      "height" => 150,
      "mark" => "area",
      "encoding" => %{
        "x" => %{"field" => "time", "type" => "temporal"},
        "y" => %{"field" => "memory", "type" => "quantitative"}
      },
      "title" => "Memory Usage (MB)"
    },
    # Network I/O
    %{
      "width" => 600,
      "height" => 150,
      "mark" => "line",
      "encoding" => %{
        "x" => %{"field" => "time", "type" => "temporal"},
        "y" => %{"field" => "network_io", "type" => "quantitative"},
        "color" => %{"field" => "direction", "type" => "nominal"}
      },
      "title" => "Network I/O (KB/s)"
    }
  ]
})
```

## Data Display Widgets

### Tables & Grids

```elixir
# Interactive data table
storage_stats = Prismatic.Storage.get_all_adapter_stats()

# Create sortable, filterable table
Kino.DataTable.new(storage_stats,
  keys: [:adapter, :operations_count, :avg_response_time, :error_rate],
  sorting_enabled: true)

# Tree view for hierarchical data
system_config = Application.get_all_env(:prismatic)
Kino.Tree.new(system_config)

# Markdown with dynamic content
status_markdown = """
# Prismatic Platform Status

**Current Time**: #{DateTime.utc_now() |> DateTime.to_string()}
**Active Adapters**: #{length(Prismatic.Storage.active_adapters())}
**System Health**: #{Prismatic.health_status()}

## Recent Operations
#{render_recent_operations()}
"""

Kino.Markdown.new(status_markdown)
```

### Progress & Status Indicators

```elixir
# Progress bar for long operations
progress = Kino.Control.interval(100)

progress
|> Kino.Control.stream()
|> Stream.scan(0, fn _event, acc -> min(acc + 1, 100) end)
|> Stream.each(fn value ->
  Kino.render("Progress: #{value}%")
end)
|> Stream.take(100)
|> Stream.run()

# Status indicators
health_status = case Prismatic.health_check() do
  :healthy -> "🟢 System Healthy"
  :degraded -> "🟡 System Degraded"
  :unhealthy -> "🔴 System Unhealthy"
end

Kino.Markdown.new("## System Status\n\n#{health_status}")
```

## Database Integration

### PostgreSQL Analysis

```elixir
# Database connection setup
{:ok, conn} = Kino.start_child({Postgrex, [
  hostname: "localhost",
  database: "prismatic_dev",
  username: "prismatic"
]})

# Interactive query builder
query_builder = Kino.Control.form([
  table: Kino.Input.select("Table", [
    {"Storage Operations", "storage_operations"},
    {"Agents", "agents"},
    {"OSINT Results", "osint_results"}
  ]),
  limit: Kino.Input.number("Limit", default: 100),
  order_by: Kino.Input.text("Order By", default: "created_at DESC")
], submit: "Execute Query")

results_frame = Kino.Frame.new()

query_builder
|> Kino.Control.stream()
|> Stream.each(fn %{data: %{table: table, limit: limit, order_by: order_by}} ->
  query = "SELECT * FROM #{table} ORDER BY #{order_by} LIMIT $1"

  case Postgrex.query(conn, query, [limit]) do
    {:ok, result} ->
      data = Enum.zip(result.columns, result.rows)
      |> Enum.map(&Map.new(Enum.zip(result.columns, &1)))

      Kino.Frame.render(results_frame, Kino.DataTable.new(data))

    {:error, error} ->
      Kino.Frame.render(results_frame,
        Kino.Markdown.new("**Error**: #{error.message}"))
  end
end)
|> Stream.run()

Kino.Layout.grid([
  [query_builder],
  [results_frame]
])
```

### Performance Analysis

```elixir
# Query performance analyzer
perf_query = """
SELECT
  schemaname,
  tablename,
  attname,
  n_distinct,
  correlation
FROM pg_stats
WHERE tablename IN ('storage_operations', 'agents', 'osint_results')
ORDER BY schemaname, tablename, attname
"""

{:ok, stats_result} = Postgrex.query(conn, perf_query, [])

# Create performance chart
perf_chart = Kino.VegaLite.new(%{
  "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
  "mark" => "point",
  "encoding" => %{
    "x" => %{"field" => "n_distinct", "type" => "quantitative", "title" => "Distinct Values"},
    "y" => %{"field" => "correlation", "type" => "quantitative", "title" => "Correlation"},
    "color" => %{"field" => "tablename", "type" => "nominal", "title" => "Table"},
    "tooltip" => [
      %{"field" => "tablename", "type" => "nominal"},
      %{"field" => "attname", "type" => "nominal"},
      %{"field" => "n_distinct", "type" => "quantitative"},
      %{"field" => "correlation", "type" => "quantitative"}
    ]
  }
})

perf_data = stats_result.rows
|> Enum.map(fn [schema, table, column, n_distinct, correlation] ->
  %{
    schemaname: schema,
    tablename: table,
    attname: column,
    n_distinct: n_distinct || 0,
    correlation: correlation || 0
  }
end)

Kino.VegaLite.push_many(perf_chart, perf_data)
perf_chart
```

## Custom Prismatic Widgets

### OSINT Tool Interface

```elixir
defmodule PrismaticKino.OsintWidget do
  def create_tool_interface() do
    # Get available tools
    tools = PrismaticOsintCore.ToolRegistry.list_tools()

    # Tool selection
    tool_select = Kino.Input.select("OSINT Tool",
      tools |> Enum.map(&{&1.name, &1.slug}))

    # Dynamic input generation based on selected tool
    inputs_frame = Kino.Frame.new()
    results_frame = Kino.Frame.new()

    # Update inputs when tool changes
    Kino.Control.stream(tool_select)
    |> Stream.each(fn slug ->
      tool = PrismaticOsintCore.ToolRegistry.get_tool(slug)

      input_widgets = tool.input_fields
      |> Enum.map(fn field ->
        case field.type do
          :text -> Kino.Input.text(field.label, default: field[:default])
          :email -> Kino.Input.text(field.label <> " (Email)")
          :domain -> Kino.Input.text(field.label <> " (Domain)")
          :url -> Kino.Input.url(field.label)
          :ip -> Kino.Input.text(field.label <> " (IP Address)")
          :hash -> Kino.Input.text(field.label <> " (Hash)")
        end
      end)

      execute_btn = Kino.Control.button("Execute Tool")

      Kino.Frame.render(inputs_frame,
        Kino.Layout.grid([
          input_widgets,
          [execute_btn]
        ])
      )

      # Handle tool execution
      execute_btn
      |> Kino.Control.stream()
      |> Stream.each(fn _ ->
        inputs = input_widgets
        |> Enum.zip(tool.input_fields)
        |> Enum.into(%{}, fn {widget, field} ->
          {field.name, Kino.Input.read(widget)}
        end)

        case PrismaticOsintCore.execute_tool(slug, inputs) do
          {:ok, result} ->
            Kino.Frame.render(results_frame,
              Kino.Layout.grid([
                [Kino.Markdown.new("## Results")],
                [Kino.Tree.new(result)]
              ])
            )

          {:error, error} ->
            Kino.Frame.render(results_frame,
              Kino.Markdown.new("**Error**: #{inspect(error)}")
            )
        end
      end)
      |> Stream.run()
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [tool_select],
      [inputs_frame],
      [results_frame]
    ])
  end
end

# Use the widget
PrismaticKino.OsintWidget.create_tool_interface()
```

### Agent Performance Monitor

```elixir
defmodule PrismaticKino.AgentMonitor do
  def create_monitor() do
    # Real-time agent metrics
    metrics_chart = Kino.VegaLite.new(%{
      "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
      "width" => 800,
      "height" => 400,
      "mark" => %{
        "type" => "point",
        "size" => 100,
        "opacity" => 0.8
      },
      "encoding" => %{
        "x" => %{
          "field" => "response_time_ms",
          "type" => "quantitative",
          "title" => "Response Time (ms)"
        },
        "y" => %{
          "field" => "success_rate",
          "type" => "quantitative",
          "title" => "Success Rate (%)"
        },
        "color" => %{
          "field" => "agent_type",
          "type" => "nominal",
          "title" => "Agent Type"
        },
        "size" => %{
          "field" => "requests_per_minute",
          "type" => "quantitative",
          "title" => "Requests/Min"
        }
      }
    })

    # Control panel
    refresh_btn = Kino.Control.button("Refresh Metrics")
    auto_refresh = Kino.Input.checkbox("Auto-refresh", default: false)
    refresh_interval = Kino.Input.range("Refresh Interval (s)",
      min: 1, max: 30, default: 5)

    # Update metrics
    update_metrics = fn ->
      agents = PrismaticAgents.list_active_agents()

      metrics = agents
      |> Enum.map(fn agent ->
        stats = PrismaticAgents.get_agent_stats(agent.id)

        %{
          agent_id: agent.id,
          agent_type: agent.type,
          response_time_ms: stats.avg_response_time,
          success_rate: stats.success_rate * 100,
          requests_per_minute: stats.requests_per_minute
        }
      end)

      Kino.VegaLite.clear(metrics_chart)
      Kino.VegaLite.push_many(metrics_chart, metrics)

      # Also show table
      Kino.DataTable.new(metrics)
    end

    # Manual refresh
    refresh_btn
    |> Kino.Control.stream()
    |> Stream.each(fn _ -> update_metrics.() end)
    |> Stream.run()

    # Auto refresh
    Task.start(fn ->
      Stream.repeatedly(fn ->
        if Kino.Input.read(auto_refresh) do
          update_metrics.()
          :timer.sleep(Kino.Input.read(refresh_interval) * 1000)
        else
          :timer.sleep(1000)
        end
      end)
      |> Stream.run()
    end)

    # Initial load
    update_metrics.()

    Kino.Layout.grid([
      [refresh_btn, auto_refresh, refresh_interval],
      [metrics_chart]
    ])
  end
end

# Use the monitor
PrismaticKino.AgentMonitor.create_monitor()
```

### Storage Adapter Benchmarking

```elixir
defmodule PrismaticKino.StorageBenchmark do
  def create_benchmark_suite() do
    # Benchmark configuration
    config_form = Kino.Control.form([
      adapters: Kino.Input.select("Storage Adapters", [
        {"ETS", :ets},
        {"PostgreSQL", :ecto},
        {"Meilisearch", :meilisearch},
        {"KuzuDB", :kuzudb}
      ], multi: true, default: [:ets, :ecto]),

      operations: Kino.Input.select("Operations to Test", [
        {"Read Operations", :read},
        {"Write Operations", :write},
        {"Search Operations", :search},
        {"Query Operations", :query}
      ], multi: true, default: [:read, :write]),

      data_size: Kino.Input.range("Data Size (KB)", min: 1, max: 1000, default: 10),
      iterations: Kino.Input.range("Iterations", min: 10, max: 10000, default: 1000)
    ], submit: "Run Benchmark")

    results_frame = Kino.Frame.new()

    config_form
    |> Kino.Control.stream()
    |> Stream.each(fn %{data: config} ->
      # Show progress
      Kino.Frame.render(results_frame,
        Kino.Markdown.new("🔄 Running benchmark..."))

      # Execute benchmark
      results = run_storage_benchmark(config)

      # Create results visualization
      results_chart = Kino.VegaLite.new(%{
        "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
        "mark" => "bar",
        "encoding" => %{
          "x" => %{"field" => "adapter", "type" => "nominal"},
          "y" => %{"field" => "ops_per_second", "type" => "quantitative"},
          "color" => %{"field" => "operation", "type" => "nominal"}
        }
      })

      Kino.VegaLite.push_many(results_chart, results)

      # Show results
      Kino.Frame.render(results_frame,
        Kino.Layout.grid([
          [Kino.Markdown.new("## Benchmark Results")],
          [results_chart],
          [Kino.DataTable.new(results)]
        ])
      )
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [config_form],
      [results_frame]
    ])
  end

  defp run_storage_benchmark(config) do
    config.adapters
    |> Enum.flat_map(fn adapter ->
      config.operations
      |> Enum.map(fn operation ->
        # Run actual benchmark
        {time_us, _result} = :timer.tc(fn ->
          case operation do
            :read -> benchmark_read_operations(adapter, config)
            :write -> benchmark_write_operations(adapter, config)
            :search -> benchmark_search_operations(adapter, config)
            :query -> benchmark_query_operations(adapter, config)
          end
        end)

        ops_per_second = config.iterations / (time_us / 1_000_000)

        %{
          adapter: to_string(adapter),
          operation: to_string(operation),
          ops_per_second: Float.round(ops_per_second, 2),
          avg_latency_ms: Float.round(time_us / config.iterations / 1000, 3)
        }
      end)
    end)
  end

  # Benchmark implementation functions would go here...
end

# Use the benchmark suite
PrismaticKino.StorageBenchmark.create_benchmark_suite()
```

## Layout & Composition

### Advanced Layouts

```elixir
# Complex dashboard layout
left_panel = Kino.Layout.grid([
  [Kino.Markdown.new("## System Controls")],
  [Kino.Input.select("Environment", [{"Dev", :dev}, {"Prod", :prod}])],
  [Kino.Control.button("Refresh")],
  [Kino.Control.button("Export Data")]
])

main_content = Kino.Layout.tabs([
  {"Overview", system_overview_chart},
  {"Performance", performance_metrics},
  {"Logs", log_viewer},
  {"Config", configuration_editor}
])

# Two-column layout
Kino.Layout.grid([
  [left_panel, main_content]
], columns: 2)
```

### Responsive Design

```elixir
# Adaptive layout based on screen size
defmodule ResponsiveLayout do
  def create(content) do
    # Mobile layout
    mobile_layout = Kino.Layout.grid(content, columns: 1)

    # Desktop layout
    desktop_layout = Kino.Layout.grid(content, columns: 3)

    # Would need browser detection in real implementation
    desktop_layout
  end
end
```

## Performance Optimization

### Efficient Data Streaming

```elixir
# Throttled updates to prevent overwhelming the UI
defmodule ThrottledUpdates do
  def start_stream(chart, data_source, interval \\ 1000) do
    Task.start(fn ->
      data_source
      |> Stream.chunk_every(10)  # Batch updates
      |> Stream.each(fn batch ->
        # Process batch
        processed = Enum.map(batch, &process_data_point/1)

        # Update chart with batch
        Kino.VegaLite.push_many(chart, processed)

        # Throttle
        :timer.sleep(interval)
      end)
      |> Stream.run()
    end)
  end
end
```

### Memory Management

```elixir
# Limit data retention in charts
defmodule BoundedChart do
  def create(max_points \\ 100) do
    chart = Kino.VegaLite.new(chart_spec)

    Agent.start_link(fn -> [] end, name: :chart_data)

    fn new_point ->
      current_data = Agent.get(:chart_data, & &1)

      updated_data = [new_point | current_data]
      |> Enum.take(max_points)

      Agent.update(:chart_data, fn _ -> updated_data end)

      # Clear and repopulate chart
      Kino.VegaLite.clear(chart)
      Kino.VegaLite.push_many(chart, updated_data)
    end
  end
end
```

## Troubleshooting

### Common Issues

#### Widget Not Updating

```elixir
# Force widget refresh
Kino.render(widget)

# Check if streams are running
Task.list() |> length()

# Restart streams
for pid <- Task.list(), do: Process.exit(pid, :kill)
```

#### Performance Problems

```elixir
# Monitor memory usage
:erlang.memory()

# Check process count
length(Process.list())

# Profile widget performance
:eprof.start()
:eprof.start_profiling([self()])
# ... run widget code ...
:eprof.stop_profiling()
:eprof.analyze()
```

#### Chart Rendering Issues

```elixir
# Validate data structure
data = [%{x: 1, y: 2}, %{x: 2, y: 4}]
Jason.encode!(data)  # Should not crash

# Check VegaLite specification
spec = %{"mark" => "point", "encoding" => %{}}
Kino.VegaLite.new(spec)
```

---

## Next Steps

1. Explore [notebook templates](../notebooks/templates/) for ready-to-use examples
2. Create custom widgets for your specific use cases
3. Integrate with external data sources
4. Set up automated notebook execution
5. Share interactive dashboards with your team

---

**Links**: [Main Guide](README.md) | [Templates](../notebooks/templates/) | [Examples](../notebooks/examples/)