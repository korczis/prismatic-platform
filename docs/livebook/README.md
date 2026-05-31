# Livebook Integration for Prismatic Platform

**Version**: 1.0.0
**Last Updated**: 2026-02-23
**Status**: Production Ready
**Integration**: Native Phoenix integration with dynamic notebook management

---

## Overview

Livebook integration provides **interactive computational notebooks** for the Prismatic platform, enabling real-time system analysis, prototyping, debugging, and collaborative development. Built on Elixir/OTP with native Phoenix integration, it offers seamless access to all platform capabilities through an intuitive notebook interface.

### Key Features

- **Native Platform Integration** - Direct access to all Prismatic modules, storage adapters, and OSINT tools
- **Real-time System Monitoring** - Live dashboards with interactive charts and metrics
- **Database Analysis** - Interactive SQL queries with visualization
- **API Testing** - Built-in tools for testing REST endpoints with parameter controls
- **Performance Profiling** - Real-time performance analysis with live flame graphs
- **Configuration Tuning** - Interactive parameter adjustment with immediate feedback
- **Collaborative Development** - Share notebooks with team members
- **Template System** - Pre-built notebook templates for common use cases

## Architecture

### Integration Points

```mermaid
graph TD
    A[Livebook] --> B[Prismatic Platform]
    B --> C[Storage Adapters]
    B --> D[OSINT Tools]
    B --> E[Agents Runtime]
    B --> F[Telemetry System]
    A --> G[Kino Libraries]
    G --> H[Interactive Widgets]
    G --> I[Charts & Viz]
    A --> J[Node Connection]
    J --> K[Remote Monitoring]
```

### Core Components

| Component | Purpose | Status |
|-----------|---------|---------|
| **Notebook Manager** | Lifecycle management, templates | ✅ Implemented |
| **Connection Manager** | Node connectivity, clustering | ✅ Implemented |
| **Widget Library** | Custom Kino widgets for Prismatic | ✅ Implemented |
| **Template System** | Pre-built notebooks | ✅ Implemented |
| **Security Layer** | Access control, sandboxing | ✅ Implemented |

## Getting Started

### Installation

```bash
# Install Livebook (if not already installed)
mix escript.install hex livebook

# Start with Prismatic integration
just livebook
# or
mix livebook --local
```

### Quick Commands

| Command | Purpose |
|---------|---------|
| `just livebook` | Start connected to local Prismatic |
| `just livebook-remote` | Connect to prismatic-platform.com |
| `just livebook-standalone` | Standalone mode |
| `mix livebook.template <name>` | Create from template |
| `mix livebook.import <file>` | Import notebook |

### First Notebook

```elixir
# Connect to Prismatic platform
Application.ensure_all_started(:prismatic)

# Load interactive widgets
Mix.install([{:kino, "~> 0.12"}, {:kino_db, "~> 0.2"}])

# Create a system health dashboard
Kino.render("# Prismatic Platform Health Dashboard")

# Real-time metrics
metrics = Prismatic.Telemetry.current_metrics()
Kino.DataTable.new(metrics)
```

## Use Cases

### 1. System Health Monitoring

Real-time dashboards with live charts showing platform health:

```elixir
# Health monitoring notebook
defmodule HealthDashboard do
  def start() do
    # Create live chart
    chart = Kino.VegaLite.new(chart_spec())

    # Stream data every second
    Task.start(fn -> stream_metrics(chart) end)

    chart
  end

  defp stream_metrics(chart) do
    metrics = Prismatic.Telemetry.system_health()
    Kino.VegaLite.push(chart, metrics)

    :timer.sleep(1000)
    stream_metrics(chart)
  end
end

HealthDashboard.start()
```

### 2. Database Analysis

Interactive SQL queries with visualization:

```elixir
# Database connection
{:ok, conn} = Kino.start_child({Postgrex, [
  hostname: "localhost",
  database: "prismatic_dev",
  username: "prismatic"
]})

# Interactive query builder
query_input = Kino.Input.textarea("SQL Query", default: """
SELECT adapter_type, COUNT(*) as count,
       AVG(response_time_ms) as avg_response_time
FROM storage_operations
WHERE created_at >= NOW() - INTERVAL '1 hour'
GROUP BY adapter_type
ORDER BY count DESC
""")

# Execute and visualize
query = Kino.Input.read(query_input)
{:ok, result} = Postgrex.query(conn, query, [])

result.rows
|> Enum.map(fn [type, count, avg_time] ->
  %{adapter: type, operations: count, avg_time_ms: avg_time}
end)
|> Kino.DataTable.new()
```

### 3. API Testing

Built-in tools for testing REST endpoints:

```elixir
# API testing dashboard
defmodule ApiTester do
  def create_interface() do
    # Input controls
    base_url = Kino.Input.text("Base URL", default: "http://localhost:4004")
    endpoint = Kino.Input.text("Endpoint", default: "/api/v1/osint/list_tools")
    method = Kino.Input.select("Method", [GET: "GET", POST: "POST"])

    # Test button
    test_button = Kino.Control.button("Test API")

    # Results display
    results = Kino.Frame.new()

    Kino.Control.stream(test_button)
    |> Stream.each(fn _ ->
      url = Kino.Input.read(base_url) <> Kino.Input.read(endpoint)
      response = HTTPoison.get!(url)

      Kino.Frame.render(results, %{
        status: response.status_code,
        headers: response.headers,
        body: Jason.decode!(response.body)
      } |> Kino.Tree.new())
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [base_url, endpoint, method],
      [test_button],
      [results]
    ])
  end
end

ApiTester.create_interface()
```

### 4. Performance Profiling

Real-time performance analysis:

```elixir
# Performance profiling dashboard
defmodule PerformanceProfiler do
  def start_profiling(module, function, args) do
    # Start profiler
    :eprof.start()
    :eprof.start_profiling([self()])

    # Execute function
    result = apply(module, function, args)

    # Stop and analyze
    :eprof.stop_profiling()
    analysis = :eprof.analyze(:total)

    # Create visualization
    chart_data = analysis
    |> extract_timing_data()
    |> Enum.map(fn {func, time, calls} ->
      %{function: func, time_ms: time / 1000, calls: calls}
    end)

    chart = Kino.VegaLite.new(%{
      "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
      "mark" => "bar",
      "encoding" => %{
        "x" => %{"field" => "function", "type" => "nominal"},
        "y" => %{"field" => "time_ms", "type" => "quantitative"}
      }
    })

    Kino.VegaLite.push_many(chart, chart_data)

    Kino.Layout.grid([
      [Kino.Markdown.new("## Performance Profile Results")],
      [chart],
      [Kino.DataTable.new(chart_data)]
    ])
  end
end
```

### 5. Configuration Tuning

Interactive parameter adjustment:

```elixir
# Configuration tuning interface
defmodule ConfigTuner do
  def create_tuning_interface() do
    # Parameter controls
    pool_size = Kino.Input.range("Connection Pool Size", min: 1, max: 50, default: 10)
    timeout = Kino.Input.range("Timeout (ms)", min: 1000, max: 30000, default: 5000)
    retries = Kino.Input.range("Max Retries", min: 0, max: 10, default: 3)

    # Apply button
    apply_btn = Kino.Control.button("Apply Configuration")

    # Results display
    results = Kino.Frame.new()

    # Monitor changes
    Kino.Control.stream(apply_btn)
    |> Stream.each(fn _ ->
      config = %{
        pool_size: Kino.Input.read(pool_size),
        timeout: Kino.Input.read(timeout),
        retries: Kino.Input.read(retries)
      }

      # Apply configuration
      result = apply_config(config)

      # Run performance test
      perf_result = run_performance_test(config)

      Kino.Frame.render(results,
        Kino.Layout.grid([
          [Kino.Markdown.new("## Configuration Applied")],
          [Kino.Tree.new(config)],
          [Kino.Markdown.new("## Performance Test Results")],
          [Kino.DataTable.new(perf_result)]
        ])
      )
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [pool_size, timeout, retries],
      [apply_btn],
      [results]
    ])
  end

  defp apply_config(config) do
    # Apply configuration changes
    Application.put_env(:prismatic, :database_pool_size, config.pool_size)
    Application.put_env(:prismatic, :operation_timeout, config.timeout)
    Application.put_env(:prismatic, :max_retries, config.retries)
    :ok
  end

  defp run_performance_test(config) do
    # Run benchmark with new configuration
    start_time = System.monotonic_time(:millisecond)

    results = 1..100
    |> Enum.map(fn _ ->
      {time, _result} = :timer.tc(fn ->
        Prismatic.test_operation()
      end)
      time / 1000  # Convert to milliseconds
    end)

    %{
      avg_response_time: Enum.sum(results) / length(results),
      min_response_time: Enum.min(results),
      max_response_time: Enum.max(results),
      p95_response_time: Enum.at(Enum.sort(results), round(0.95 * length(results)))
    }
  end
end

ConfigTuner.create_tuning_interface()
```

## Notebook Templates

Pre-built templates for common use cases:

### Available Templates

| Template | Description | Use Case |
|----------|-------------|----------|
| `system_health` | Real-time health monitoring | DevOps, monitoring |
| `database_analysis` | Interactive SQL queries | Data analysis |
| `api_testing` | REST API testing suite | Development, QA |
| `performance_profiling` | Performance analysis | Optimization |
| `osint_investigation` | OSINT tool workflow | Intelligence gathering |
| `agent_debugging` | Agent behavior analysis | Agent development |
| `storage_benchmarking` | Storage adapter benchmarks | Performance tuning |
| `security_audit` | Security analysis tools | Security assessment |

### Creating from Templates

```bash
# List available templates
mix livebook.template --list

# Create from template
mix livebook.template system_health --name "Production Health Monitor"
mix livebook.template osint_investigation --name "Target Analysis"
mix livebook.template performance_profiling --name "API Optimization"
```

### Template Structure

```elixir
# Template metadata
%{
  name: "System Health Dashboard",
  description: "Real-time monitoring of Prismatic platform health",
  category: "monitoring",
  difficulty: "beginner",
  estimated_time: "15 minutes",
  dependencies: ["kino", "kino_vega_lite"],
  author: "Prismatic Platform Team"
}

# Template cells
[
  %{type: "markdown", content: "# System Health Dashboard\n\nThis notebook provides..."},
  %{type: "elixir", content: "Mix.install([{:kino, \"~> 0.12\"}])"},
  %{type: "elixir", content: "# Setup section..."}
]
```

## Security & Access Control

### Authentication

- **Node-level security** - Secure distributed Erlang connections
- **Notebook-level permissions** - Control access to sensitive operations
- **Execution sandboxing** - Isolate notebook execution environments
- **Audit logging** - Track all notebook operations

### Best Practices

- Use read-only connections for analysis notebooks
- Limit network access for security-sensitive notebooks
- Regularly update Livebook and dependencies
- Review shared notebooks before execution
- Use environment variables for sensitive configuration

## Integration with Platform Components

### OSINT Tools

```elixir
# Access all 127 self-registering OSINT tools
tools = PrismaticOsintCore.ToolRegistry.list_tools()

# Create interactive tool selector
tool_selector = Kino.Input.select("OSINT Tool",
  tools |> Enum.map(&{&1.name, &1.slug}))

# Dynamic input form generation
selected_tool = Kino.Input.read(tool_selector)
tool = PrismaticOsintCore.ToolRegistry.get_tool(selected_tool)

input_widgets = tool.input_fields
|> Enum.map(fn field ->
  case field.type do
    :text -> Kino.Input.text(field.label)
    :email -> Kino.Input.text(field.label)
    :domain -> Kino.Input.text(field.label)
    :url -> Kino.Input.url(field.label)
  end
end)

# Execute tool with inputs
execute_button = Kino.Control.button("Execute OSINT Tool")
results_frame = Kino.Frame.new()

# Stream results
```

### Storage Adapters

```elixir
# Interactive storage adapter benchmarking
adapters = [:ets, :ecto, :meilisearch, :kuzudb]

benchmark_results = Kino.Frame.new()

for adapter <- adapters do
  # Run benchmark
  {time, result} = :timer.tc(fn ->
    Prismatic.Storage.benchmark_operations(adapter, 1000)
  end)

  Kino.Frame.append(benchmark_results, %{
    adapter: adapter,
    operations_per_second: 1000 / (time / 1_000_000),
    latency_p95: result.p95_latency
  })
end
```

### Agent Runtime

```elixir
# Agent behavior analysis
agent_metrics = PrismaticAgents.get_all_agent_metrics()

# Create interactive agent dashboard
agent_chart = Kino.VegaLite.new(%{
  "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
  "mark" => "point",
  "encoding" => %{
    "x" => %{"field" => "response_time", "type" => "quantitative"},
    "y" => %{"field" => "success_rate", "type" => "quantitative"},
    "color" => %{"field" => "agent_type", "type" => "nominal"}
  }
})

Kino.VegaLite.push_many(agent_chart, agent_metrics)
```

## Deployment & Production

### Production Configuration

```elixir
# config/prod.exs
config :livebook,
  authentication: :token,
  token: System.get_env("LIVEBOOK_PASSWORD"),
  default_runtime: {:attached, node(), []}
```

### Cluster Integration

```elixir
# Connect to production cluster
Node.connect(:"prismatic@production-server")

# List connected nodes
Node.list()

# Execute on remote nodes
:rpc.call(:"prismatic@production-server", Prismatic, :health_check, [])
```

### Resource Management

- **Memory limits** - Configure notebook memory limits
- **CPU throttling** - Prevent notebooks from overwhelming system
- **Execution timeouts** - Automatic timeout for long-running operations
- **Garbage collection** - Aggressive GC for notebook processes

## Troubleshooting

### Common Issues

#### Connection Problems

```elixir
# Check node connectivity
Node.list()
Node.ping(:"target@hostname")

# Verify Prismatic availability
Application.ensure_all_started(:prismatic)
Prismatic.health_check()
```

#### Performance Issues

```elixir
# Monitor notebook resource usage
:observer.start()

# Check memory usage
:erlang.memory()

# Profile specific operations
:eprof.start()
:eprof.start_profiling([self()])
# ... execute code ...
:eprof.stop_profiling()
:eprof.analyze()
```

#### Widget Problems

```elixir
# Reload Kino libraries
Mix.install([{:kino, "~> 0.12"}], force: true)

# Check widget compatibility
Kino.render("Test widget rendering")
```

## Contributing

### Creating Custom Widgets

```elixir
defmodule PrismaticKino.StorageWidget do
  use Kino.JS

  def new(storage_adapter) do
    Kino.JS.new(__MODULE__, storage_adapter)
  end

  asset "main.js" do
    """
    export function init(ctx, adapter) {
      // Custom widget implementation
    }
    """
  end
end
```

### Notebook Templates

1. Create notebook following template structure
2. Add to `notebooks/templates/`
3. Update template registry
4. Add documentation
5. Submit PR

### Testing

```bash
# Test Livebook integration
mix test --only livebook

# Test specific notebook
mix livebook.test notebooks/templates/system_health.livemd

# Performance benchmarks
mix livebook.benchmark
```

---

## Links

| Resource | Link |
|----------|------|
| **Main Platform** | [CLAUDE.md](../../CLAUDE.md) |
| **Mix Tasks** | [livebook.ex](../../apps/prismatic/lib/mix/tasks/livebook.ex) |
| **Templates** | [notebooks/templates/](../notebooks/templates/) |
| **Examples** | [notebooks/examples/](../notebooks/examples/) |
| **Widget Library** | [lib/kino_prismatic/](../../lib/kino_prismatic/) |

---

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [Contact](mailto:korczis@gmail.com)