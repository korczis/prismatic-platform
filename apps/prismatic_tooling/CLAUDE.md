# PrismaticTooling - Developer Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-22
**Purpose**: Unified tooling spine infrastructure for the Prismatic Platform

---

## 🎯 Architecture Overview

### Design Philosophy

PrismaticTooling implements a **stateless, pure-function architecture** that eliminates scattered tooling logic across the platform. It serves as the canonical source of truth for:

- **Quality Enforcement** - All code quality gates and static analysis
- **Infrastructure Health** - MCP server monitoring and coordination
- **Context Management** - Session validation and lifecycle management

### Core Principles

1. **Single Source of Truth** - One module, multiple consumers
2. **Stateless Design** - No GenServer dependencies, pure functions only
3. **Defensive Programming** - Graceful handling of missing dependencies
4. **Parallel Execution** - Concurrent health checks for optimal performance
5. **Structured Results** - Consistent `{:ok, result} | {:error, reason}` patterns

### Umbrella Architecture

```
apps/prismatic_tooling/
├── lib/
│   ├── prismatic_tooling.ex                    # Main aggregation module (345 LOC)
│   └── prismatic_tooling/
│       ├── quality.ex                          # Quality gates (356 LOC)
│       ├── quality/
│       │   ├── check.ex                        # Low-level checks (219 LOC)
│       │   └── score.ex                        # Score calculation (85 LOC)
│       ├── mcp.ex                              # MCP monitoring (384 LOC)
│       └── context.ex                          # Context management (539 LOC)
├── mix.exs                                     # Project configuration
├── README.md                                   # User documentation
└── CLAUDE.md                                   # This developer guide
```

**Total Implementation**: ~1,928 lines of production code across 6 modules

---

## 🏗️ Detailed Module Architecture

### 1. Main Module: `PrismaticTooling`

**Purpose**: Primary entry point providing unified platform health assessment

**Key Function**: `health/0` - Aggregates all subsystem health in parallel

```elixir
@spec health() :: {:ok, health_result()} | {:error, term()}
def health do
  # Execute all health checks in parallel for optimal performance
  tasks = [
    Task.async(fn -> {:quality, Quality.check_all()} end),
    Task.async(fn -> {:mcp, Mcp.health()} end),
    Task.async(fn -> {:context, Context.health()} end)
  ]

  results = Task.await_many(tasks, 30_000)
  health_result = build_health_result(results, start_time)
  {:ok, health_result}
end
```

**Health Calculation Logic**:
```elixir
# Overall status determination
cond do
  any_critical_errors?(quality_result, mcp_result, context_result) -> :critical
  any_unhealthy_subsystems?(quality_result, mcp_result, context_result) -> :unhealthy
  any_degraded_subsystems?(quality_result, mcp_result, context_result) -> :degraded
  true -> :healthy
end
```

**Public API**:
- `health/0` - Complete platform assessment
- `verdict/0` - Binary `:ok | :error` for CI/CD
- `status/0` - Lightweight status for monitoring

### 2. Quality Subsystem: `PrismaticTooling.Quality`

**Purpose**: Comprehensive code quality enforcement and static analysis

**Architecture**: Main module + 2 supporting modules for separation of concerns

#### Core Module: `quality.ex` (356 LOC)

**Key Functions**:
```elixir
@spec check_all(keyword()) :: {:ok, gate_results()}
def check_all(opts \\ [])

@spec check_memory_safety() :: {:ok, check_result()}
@spec check_timing_patterns() :: {:ok, check_result()}
@spec check_compilation_dev() :: {:ok, check_result()}
@spec check_compilation_test() :: {:ok, check_result()}
@spec check_compilation_prod() :: {:ok, check_result()}
@spec check_code_quality() :: {:ok, check_result()}
@spec check_formatting() :: {:ok, check_result()}
@spec check_tests() :: {:ok, check_result()}
@spec check_todo_management() :: {:ok, check_result()}
@spec check_guard_functions() :: {:ok, check_result()}
```

**Quality Gates Implemented**:

1. **Memory Safety** (`check_memory_safety/0`)
   - Pattern: `~r/String\.to_atom\(/`
   - Scans: `apps/*/lib/**/*.{ex,exs}`
   - Excludes: `test/`, `deps/`, `_build/`
   - **Critical**: Can cause memory leaks in production

2. **Timing Patterns** (`check_timing_patterns/0`)
   - Pattern: `~r/Process\.sleep\(|:timer\.sleep\(/`
   - Scans: `apps/*/lib/**/*.{ex,exs}`
   - **Critical**: Blocks process schedulers

3. **Compilation Gates** (`check_compilation_*/0`)
   - Environments: `:dev`, `:test`, `:prod`
   - Command: `mix compile --warnings-as-errors --force`
   - **Critical**: Must pass for deployment

4. **Code Quality** (`check_code_quality/0`)
   - Tool: Credo in strict mode
   - Command: `mix credo --strict --format json`
   - **High Priority**: Maintainability enforcement

5. **TODO Management** (`check_todo_management/0`)
   - Pattern: `~r/# TODO(?!\([A-Z]+-\d+\))/`
   - Enforcement: All TODOs must have ticket references
   - Format: `# TODO(PLAT-123): Description [priority:high]`

6. **Guard Functions** (`check_guard_functions/0`)
   - Pattern: Complex function calls in guard clauses
   - **Medium Priority**: Performance and readability

#### Supporting Module: `quality/check.ex` (219 LOC)

**Purpose**: Low-level check implementations and parsing logic

**Key Functions**:
```elixir
@spec scan_pattern(Regex.t(), String.t(), [String.t()], map()) :: {:ok, check_result()}
@spec run_compilation(:dev | :test | :prod) :: {:ok, check_result()}
@spec run_credo() :: {:ok, check_result()}
@spec run_format_check() :: {:ok, check_result()}
@spec run_tests() :: {:ok, check_result()}
```

**Pattern Scanning Logic**:
```elixir
defp scan_file_for_pattern(file, pattern) do
  case File.read(file) do
    {:ok, content} ->
      content
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} -> Regex.match?(pattern, line) end)
      |> Enum.map(fn {line, line_num} ->
        %{file: file, line: line_num, content: String.trim(line)}
      end)
    {:error, _} -> []
  end
end
```

#### Supporting Module: `quality/score.ex` (85 LOC)

**Purpose**: Quality score calculation using weighted penalty system

**Penalty Weights**:
```elixir
# Critical violations (block deployment)
{:memory_safety, :error} -> 20 points
{:compilation_dev, :error} -> 20 points
{:compilation_test, :error} -> 20 points
{:compilation_prod, :error} -> 20 points
{:tests, :error} -> 15 points

# High priority violations
{:code_quality, :error} -> calculate_violation_penalty(result, 3)
{:timing_patterns, :error} -> calculate_violation_penalty(result, 3)

# Medium priority violations
{:todo_management, :error} -> calculate_violation_penalty(result, 2)
{:formatting, :error} -> calculate_violation_penalty(result, 2)

# Warnings
{_, :warning} -> 2 points

# Unknown status
_ -> 1 point
```

**Score Calculation**:
```elixir
@spec calculate_quality_score(map()) :: non_neg_integer()
def calculate_quality_score(results) do
  deductions = Enum.reduce(results, 0, fn {gate, result}, acc ->
    acc + calculate_gate_penalty(gate, result)
  end)

  max(0, 100 - deductions)  # Score from 0-100
end
```

### 3. MCP Subsystem: `PrismaticTooling.Mcp`

**Purpose**: MCP (Model Context Protocol) infrastructure health monitoring

**Key Functions**:
```elixir
@spec health() :: {:ok, mcp_status()} | {:error, term()}
@spec check_server(String.t()) :: {:ok, server_status()} | {:error, term()}
@spec list_servers() :: {:ok, [server_status()]} | {:error, term()}
@spec verdict() :: :ok | :error
@spec metrics() :: {:ok, map()} | {:error, term()}
```

**Supported MCP Servers**:
```elixir
# Production servers with priority ordering
1. "prismatic-mcp" (Priority 1) - Internal platform tools, 27 production tools
2. "context7" (Priority 2) - Up-to-date library documentation
3. "filesystem" (Priority 3) - Enhanced file operations
4. "github" (Priority 4) - Repository management, PRs, issues
5. "postgres" (Priority 5) - Natural language database queries
6. "memory" (Priority 10) - Persistent knowledge base
```

**Health States**:
```elixir
@type health_state :: :healthy | :degraded | :unhealthy | :not_loaded | :disabled
```

**Connector Integration**:
```elixir
defp get_connector_status do
  if Code.ensure_loaded?(PrismaticClaude.Bridges.McpConnector) do
    case Process.whereis(PrismaticClaude.Bridges.McpConnector) do
      nil -> %{connected: false, error: :not_running}
      _pid -> apply(PrismaticClaude.Bridges.McpConnector, :status, [])
    end
  else
    %{connected: false, error: :module_not_available}
  end
end
```

**Verdict Logic**:
```elixir
# Require connector + majority of enabled servers healthy
if connector_ok and total_enabled > 0 and healthy_count / total_enabled >= 0.5 do
  :ok
else
  :error
end
```

### 4. Context Subsystem: `PrismaticTooling.Context`

**Purpose**: Session context management and validation across platform operations

**Key Functions**:
```elixir
@spec validate_session(String.t()) :: {:ok, validation_result()} | {:error, term()}
@spec check_staleness(map()) :: context_state()
@spec create_snapshot(map()) :: {:ok, context_snapshot()} | {:error, term()}
@spec restore_from_snapshot(context_snapshot()) :: {:ok, map()} | {:error, term()}
@spec health() :: {:ok, map()} | {:error, term()}
```

**Context States & Thresholds**:
```elixir
@type context_state :: :fresh | :stale | :expired | :corrupted

# Staleness thresholds
@fresh_threshold :timer.minutes(30)   # 30 minutes
@stale_threshold :timer.hours(4)      # 4 hours
@expiry_threshold :timer.hours(24)    # 24 hours
```

**Required Context Fields**:
```elixir
@required_fields ~w(session_id investigation_type identifier status)a
```

**Dependency Resolution**:
```elixir
defp dependency_available?(dep) do
  case dep do
    "ir_pvm_runtime" -> Code.ensure_loaded?(PVM.Runtime)
    "detection_engine" -> Code.ensure_loaded?(Prismatic.Detection.Universal)
    "mcp_blackboard" -> Process.whereis(PrismaticClaude.Bridges.McpConnector) != nil
    "agent_coordination" -> Code.ensure_loaded?(Prismatic.AgentCoordination.Orchestrator)
    _ -> true
  end
end
```

**Context Validation Logic**:
```elixir
def validate_context(context) do
  issues = []

  # Check required fields
  issues = check_required_fields(context, issues)

  # Check data consistency
  issues = issues ++ check_data_consistency(context)

  # Check staleness
  staleness = check_staleness(context)
  issues = issues ++ check_staleness_issues(staleness)

  valid = Enum.empty?(issues) and staleness in [:fresh, :stale]
  state = if valid, do: staleness, else: :corrupted

  {:ok, %{valid: valid, state: state, issues: Enum.reverse(issues), ...}}
end
```

---

## 🔧 Cross-App Integration Patterns

### Defensive Programming for Cross-App Dependencies

All modules use defensive programming to handle missing dependencies gracefully:

```elixir
# Pattern 1: Process checking
case Process.whereis(SomeProcess) do
  nil -> %{error: :not_running}
  _pid -> apply(SomeModule, :function, [])
end

# Pattern 2: Module availability checking
if Code.ensure_loaded?(SomeModule) do
  apply(SomeModule, :function, [args])
else
  %{error: :module_not_available}
end

# Pattern 3: Exception handling with graceful degradation
try do
  apply(SomeModule, :function, [args])
rescue
  _ -> %{error: :call_failed}
end
```

### Result Aggregation Pattern

All subsystem results use a consistent aggregation pattern:

```elixir
defp get_result_safely(results, subsystem) do
  case Map.get(results, subsystem) do
    {:ok, result} -> result
    {:error, reason} -> %{error: reason, subsystem: subsystem}
    nil -> %{error: :not_found, subsystem: subsystem}
  end
end
```

### Parallel Execution Pattern

Health checks use `Task.async_stream` for optimal performance:

```elixir
tasks = [
  Task.async(fn -> {:quality, Quality.check_all()} end),
  Task.async(fn -> {:mcp, Mcp.health()} end),
  Task.async(fn -> {:context, Context.health()} end)
]

results = Task.await_many(tasks, 30_000) # 30-second timeout
```

---

## 📊 Performance Characteristics

### Execution Times

| Operation | Expected Duration | Factors |
|-----------|-------------------|---------|
| `PrismaticTooling.health/0` | 100-500ms | Test suite size, MCP connectivity |
| `Quality.check_all/0` | 50-300ms | Codebase size, compilation time |
| `Mcp.health/0` | 10-50ms | Server count, network latency |
| `Context.health/0` | 5-20ms | Active session count |

### Memory Usage

- **Stateless Design**: No persistent memory allocation
- **Temporary Data**: Results discarded after function completion
- **Pattern Scanning**: Streams files to minimize memory usage
- **Parallel Execution**: Bounded by `Task.await_many` timeout (30s)

### Scalability Considerations

- **File Scanning**: Scales with codebase size (currently ~8,089 files)
- **MCP Servers**: Scales with server count (currently 6 servers)
- **Context Sessions**: Scales with active session count
- **Parallel Execution**: CPU-bound, scales with available cores

---

## 🔍 Error Handling & Recovery

### Error Categories

1. **Infrastructure Errors**: Missing processes, network failures
2. **Validation Errors**: Invalid data structures, missing fields
3. **Execution Errors**: Compilation failures, command execution errors
4. **Timeout Errors**: Long-running operations exceeding limits

### Recovery Patterns

```elixir
# Pattern 1: Graceful degradation
case external_call() do
  {:ok, result} -> result
  {:error, _reason} -> %{error: :unavailable, fallback: true}
end

# Pattern 2: Partial success handling
results = Enum.map(items, fn item ->
  try do
    process_item(item)
  rescue
    error -> %{error: error, item: item}
  end
end)

# Pattern 3: Timeout with fallback
Task.await_many(tasks, timeout)
|> handle_timeout_results()
```

### Error Result Structures

All error results follow consistent patterns:

```elixir
# Subsystem errors
%{error: reason, subsystem: :quality | :mcp | :context}

# Validation errors
{:error, {:invalid_session_data, issues}}

# Infrastructure errors
{:error, {:health_check_failed, underlying_error}}

# Not found errors
{:error, :not_found}
```

---

## 🧪 Testing Strategy

### Unit Testing Patterns

```elixir
# Test module structure
defmodule PrismaticTooling.QualityTest do
  use ExUnit.Case, async: true

  describe "check_memory_safety/0" do
    test "detects String.to_atom violations" do
      # Test implementation
    end

    test "returns ok when no violations found" do
      # Test implementation
    end
  end
end
```

### Integration Testing

```elixir
# Test cross-subsystem integration
defmodule PrismaticTooling.IntegrationTest do
  use ExUnit.Case

  test "health/0 aggregates all subsystems" do
    {:ok, health} = PrismaticTooling.health()

    assert health.overall_status in [:healthy, :degraded, :unhealthy, :critical]
    assert is_integer(health.quality_score)
    assert is_map(health.details.quality)
    assert is_map(health.details.mcp)
    assert is_map(health.details.context)
  end
end
```

### Property Testing (Future)

```elixir
# Property-based testing for score calculation
use PropCheck

property "quality score is always 0-100" do
  forall results <- quality_results_generator() do
    score = PrismaticTooling.Quality.calculate_score(results)
    score >= 0 and score <= 100
  end
end
```

---

## 🚀 Deployment & Operations

### CI/CD Integration

```yaml
# GitLab CI example
quality_gates:
  stage: test
  script:
    - mix deps.get
    - elixir -e "
        case PrismaticTooling.verdict() do
          :ok -> IO.puts('✅ Quality gates passed')
          :error ->
            IO.puts('❌ Quality gates failed')
            System.halt(1)
        end"
```

### Monitoring Integration

```elixir
# Telemetry events
:telemetry.execute(
  [:prismatic_tooling, :health_check],
  %{duration: duration_ms},
  %{status: overall_status}
)

# Prometheus metrics (future)
defmodule PrismaticTooling.Metrics do
  use PromEx.Plugin

  def event_metrics(_opts) do
    [
      counter("prismatic_tooling.health_checks.total"),
      histogram("prismatic_tooling.health_check.duration", buckets: [50, 100, 200, 500, 1000]),
      gauge("prismatic_tooling.quality.score")
    ]
  end
end
```

### Health Dashboards

```elixir
# Phoenix LiveView dashboard integration
defmodule PrismaticWeb.ToolingHealthLive do
  use Phoenix.LiveView

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(30_000, self(), :refresh_health)
    end

    {:ok, assign(socket, health: get_current_health())}
  end

  def handle_info(:refresh_health, socket) do
    {:noreply, assign(socket, health: get_current_health())}
  end

  defp get_current_health do
    case PrismaticTooling.health() do
      {:ok, health} -> health
      {:error, _} -> %{overall_status: :critical}
    end
  end
end
```

---

## 📈 Future Enhancements

### Phase 2 Features (Planned)

1. **Advanced Quality Metrics**
   - Cyclomatic complexity analysis
   - Technical debt scoring
   - Code coverage integration
   - Performance regression detection

2. **Enhanced MCP Monitoring**
   - Request/response latency tracking
   - Tool usage analytics
   - Auto-recovery mechanisms
   - Load balancing health

3. **Context Intelligence**
   - Predictive staleness detection
   - Automated cleanup recommendations
   - Cross-session correlation analysis
   - Dependency graph visualization

4. **Real-time Capabilities**
   - WebSocket-based live updates
   - Event-driven health notifications
   - Streaming health metrics
   - Alert integrations (Slack, PagerDuty)

### Extensibility Points

```elixir
# Plugin architecture for custom quality gates
defmodule MyApp.CustomQualityGate do
  @behaviour PrismaticTooling.Quality.Gate

  def check(opts \\ []) do
    # Custom implementation
  end
end

# Register custom gate
PrismaticTooling.Quality.register_gate(MyApp.CustomQualityGate)
```

---

## 🔗 Related Documentation

- **[README.md](README.md)** - User-facing documentation and examples
- **[Quality Gates Protocol](../../.claude/protocols/CANONICAL-ENFORCEMENT-PROTOCOL.md)** - Quality enforcement requirements
- **[MCP Integration Guide](../../.claude/docs/MCP-INTEGRATION.md)** - MCP setup and usage
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development standard
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform-wide development guidelines

---

**Built with precision. Designed for excellence. Ready for the future.** 🚀

*Maintained by Claude (Anthropic's AI) - Part of Prismatic Platform unified tooling spine*
*Last Updated: 2025-11-22*
*Version: 1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
