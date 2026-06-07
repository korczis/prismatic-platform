# ResourceRegistry Pattern

---
pattern-spec: |
  name: resource-registry
  version: "1.0.0"
  domain: integration
  complexity: advanced
  maturity: production
  performance: high
  use_cases:
    - Dynamic resource loading
    - Configuration management
    - Plugin systems
    - Development tools
    - Asset management
  anti_patterns:
    - Static resource hardcoding
    - Manual resource registration
    - Blocking file I/O on requests
    - Memory-heavy GenServer state
  dependencies:
    - GenServer (OTP)
    - ETS (ERTS)
    - File system access
    - Telemetry
  tags: [ets, genserver, dynamic-loading, caching, hot-reload]
---

## Pattern Overview

The ResourceRegistry pattern combines GenServer lifecycle management with ETS-backed high-performance storage for dynamically loaded resources from file systems. It provides O(1) lookup performance with hot-reload capabilities.

## Core Architecture

```
ResourceRegistry (GenServer)
├── Dynamic Discovery (Boot-time scanning)
├── Type Detection (Path/content-based)
├── Metadata Parsing (YAML/JSON/Markdown)
├── ETS Storage (6 specialized tables)
├── Hot Reload (File system watching)
└── Telemetry (Complete observability)
```

## Implementation Components

### GenServer Pattern

```elixir
defmodule MyApp.ResourceRegistry do
  use GenServer

  # ETS table definitions
  @tables [
    :my_app_primary_resources,
    :my_app_secondary_resources
  ]

  defstruct [
    :table_refs,
    :scan_count,
    :last_scan,
    :loaded_resources
  ]

  ## Client API (Direct ETS access)
  def lookup(type, id) do
    table = type_to_table(type)
    case :ets.lookup(table, id) do
      [{^id, resource}] -> {:ok, resource}
      [] -> {:error, :not_found}
    end
  end

  ## Server Callbacks (Lifecycle management)
  def init(_opts) do
    create_ets_tables()
    schedule_initial_scan()
    {:ok, initial_state()}
  end

  def handle_info(:scan, state) do
    case perform_resource_scan() do
      {:ok, resources} ->
        populate_ets_tables(resources)
        emit_telemetry(resources)
        {:noreply, update_state(state, resources)}
    end
  end
end
```

### Dynamic Loading Pattern

```elixir
defmodule MyApp.ResourceLoader do
  def scan_directory(path, source_type) do
    path
    |> scan_recursive()
    |> process_files(source_type)
    |> parse_resources()
    |> build_scan_result()
  end

  defp process_files(files, source_type) do
    files
    |> Enum.map(&process_file(&1, source_type))
    |> Enum.filter(&resource_file?/1)
  end

  defp determine_resource_type(file_path, source_type) do
    # Pattern matching for type detection
    case {source_type, Path.dirname(file_path), Path.extname(file_path)} do
      {:aiad, path, ".md"} when path =~ ~r/agents/ -> :agent
      {:aiad, path, ".md"} when path =~ ~r/commands/ -> :command
      {:claude, path, ".md"} when path =~ ~r/session-context/ -> :session
      _ -> nil
    end
  end
end
```

### Metadata Parser Pattern

```elixir
defmodule MyApp.MetadataParser do
  def parse_metadata(content, type, file_path) do
    extension = Path.extname(file_path)

    case extension do
      ".md" -> parse_frontmatter(content)
      ".json" -> parse_json(content)
      ext when ext in [".yaml", ".yml"] -> parse_yaml(content)
      _ -> %{}
    end
  rescue
    _ -> %{}  # Graceful degradation
  end

  defp parse_frontmatter(content) do
    case Regex.run(~r/^---\s*\n(.*?)\n---\s*\n/s, content) do
      [_, yaml] -> YamlElixir.read_from_string!(yaml)
      nil -> %{}
    end
  end
end
```

## AIAD Integration

### Agent Specification

```yaml
# .aiad/agents/resource-registry-coordinator.agent.md
---
agent-spec: |
  name: resource-registry-coordinator
  version: "1.0.0"
  domain: integration
  capabilities:
    - Dynamic resource loading
    - ETS cache management
    - Hot reload coordination
    - Performance monitoring
  dependencies:
    - PrismaticClaude.ResourceRegistry
  commands:
    - /resource-registry stats
    - /resource-registry scan
    - /resource-registry health
---

Agent specializing in ResourceRegistry operations with comprehensive
monitoring and management capabilities.
```

### Command Integration

```yaml
# .aiad/commands/resource-registry.md
---
command-spec: |
  name: resource-registry
  aliases: [resource, registry, rr]
  domain: development
  type: system
  arguments:
    - name: subcommand
      required: true
      type: enum
      values: [stats, scan, list, search, get, health]
  options:
    - name: json
      type: boolean
      description: JSON output format
    - name: verbose
      type: boolean
      description: Detailed output
---

Mix task interface for ResourceRegistry system management.

Usage: `mix resource_registry <subcommand> [options]`
```

### Policy Enforcement

```yaml
# .aiad/policies/resource-loading-safety.policy.md
---
policy-spec: |
  name: resource-loading-safety
  version: "1.0.0"
  domain: security
  enforcement: mandatory
  scope: [file_system, dynamic_loading]
  rules:
    - no_arbitrary_file_access
    - sanitized_resource_ids
    - error_isolation
    - memory_bounds_checking
  violations:
    - level: error
      action: block_operation
---

Safety policy for dynamic resource loading operations.
```

## Performance Characteristics

### Benchmark Data

```elixir
# Performance benchmarks for ResourceRegistry pattern
defmodule ResourceRegistryBenchmarks do
  use Benchee

  def run_benchmarks do
    Benchee.run(%{
      "ets_lookup" => fn ->
        ResourceRegistry.lookup(:agent, "test-agent")
      end,
      "genserver_call" => fn ->
        GenServer.call(ResourceRegistry, {:get, :agent, "test-agent"})
      end,
      "search_multi_table" => fn ->
        ResourceRegistry.search("test", types: [:agent, :command])
      end
    }, memory_time: 2)
  end
end

# Typical results:
# ets_lookup: 0.12 μs (O(1) direct ETS access)
# genserver_call: 2.45 μs (GenServer serialization overhead)
# search_multi_table: 45.2 μs (Linear scan with early termination)
```

### Memory Usage Patterns

```elixir
# Memory-efficient resource entries
@type resource_entry :: %{
  id: String.t(),           # ~20 bytes average
  type: atom(),             # 8 bytes (atom reference)
  content: String.t(),      # Variable (largest component)
  metadata: map(),          # ~100 bytes average
  parsed_metadata: map(),   # ~200 bytes average
  timestamps: tuple()       # 16 bytes
}

# Memory calculation for 1000 resources:
# Base: 1000 * (20 + 8 + 100 + 200 + 16) = ~340KB
# Content: Varies (1KB - 100KB per resource)
# Total: ~2-10MB for typical AIAD resource sets
```

## Testing Patterns

### Property-Based Testing

```elixir
# Test invariants for ResourceRegistry pattern
defmodule ResourceRegistryProperties do
  use ExUnitProperties

  property "all loaded resources have valid structure" do
    check all resources <- valid_resource_list() do
      {:ok, result} = ResourceRegistry.scan_test_directory(resources)

      for resource <- result.resources do
        assert is_binary(resource.id) and resource.id != ""
        assert is_atom(resource.type)
        assert is_binary(resource.content)
        assert %DateTime{} = resource.loaded_at
        assert is_map(resource.metadata)
      end
    end
  end

  property "lookup operations are consistent" do
    check all {type, id} <- valid_type_id_pair() do
      # Load resource
      {:ok, resource} = create_test_resource(type, id)
      :ok = ResourceRegistry.add_resource(resource)

      # Verify lookup consistency
      assert {:ok, ^resource} = ResourceRegistry.lookup(type, id)
      assert [^resource] = ResourceRegistry.list(type, filter: &(&1.id == id))
      assert [^resource] = ResourceRegistry.search(id, types: [type])
    end
  end
end
```

### Integration Testing

```elixir
# Complete system integration tests
defmodule ResourceRegistryIntegrationTest do
  use ExUnit.Case, async: false

  test "full lifecycle with hot reload" do
    # Setup test directory structure
    test_dir = create_test_directory()

    # Initial scan
    {:ok, registry} = ResourceRegistry.start_link(base_dir: test_dir)
    {:ok, initial_stats} = ResourceRegistry.stats()

    assert initial_stats.total_resources > 0

    # Add new resource
    create_test_file(Path.join(test_dir, "agents/new-agent.md"))

    # Hot reload
    :ok = ResourceRegistry.rescan()
    {:ok, updated_stats} = ResourceRegistry.stats()

    assert updated_stats.total_resources == initial_stats.total_resources + 1

    # Verify new resource accessible
    assert {:ok, _resource} = ResourceRegistry.lookup(:agent, "new-agent")
  end
end
```

## Error Handling Strategy

### Fault Isolation

```elixir
# Individual resource failures don't affect system
defp load_resource_safe(file_path) do
  try do
    load_resource(file_path)
  rescue
    error ->
      Logger.warning("Failed to load #{file_path}: #{inspect(error)}")
      {:error, {:load_failed, error}}
  end
end

# Graceful degradation patterns
defp handle_resource_error(error, context) do
  case error do
    {:parse_error, _} ->
      # Use resource with empty metadata
      create_minimal_resource(context)

    {:file_read_error, _} ->
      # Skip this resource, continue scan
      :skip

    {:type_detection_failed, _} ->
      # Classify as generic metadata
      classify_as_metadata(context)
  end
end
```

### Recovery Strategies

```elixir
# Automatic recovery from ETS table loss
def handle_info({:EXIT, _pid, :killed}, state) do
  Logger.warning("ETS table lost, recreating...")

  case recreate_ets_tables() do
    :ok ->
      send(self(), :rescan)
      {:noreply, state}

    {:error, reason} ->
      Logger.error("Failed to recreate tables: #{inspect(reason)}")
      {:stop, {:recreate_failed, reason}, state}
  end
end
```

## Integration Patterns

### OTP Supervision

```elixir
# Supervision tree integration
defmodule MyApp.Application do
  use Application

  def start(_type, _args) do
    children = [
      {MyApp.ResourceRegistry, []},
      {MyApp.HotReloadMonitor, [registry: MyApp.ResourceRegistry]}
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end

# Child specification for custom configuration
def child_spec(opts) do
  %{
    id: __MODULE__,
    start: {__MODULE__, :start_link, [opts]},
    restart: :permanent,
    shutdown: 5000,
    type: :worker
  }
end
```

### Telemetry Integration

```elixir
# Comprehensive telemetry events
:telemetry.execute(
  [:resource_registry, :scan, :complete],
  %{
    duration_ms: scan_duration,
    resources_loaded: resource_count,
    resources_failed: error_count
  },
  %{
    source_dirs: scanned_directories,
    resource_types: Map.keys(resource_counts)
  }
)

# Telemetry handlers for monitoring
def handle_event([:resource_registry, :scan, :complete], measurements, metadata, _config) do
  if measurements.resources_failed > 0 do
    alert_monitoring_system(measurements, metadata)
  end

  update_metrics(measurements, metadata)
end
```

## Anti-Patterns and Pitfalls

### ❌ Avoid These Patterns

```elixir
# DON'T: Store large data in GenServer state
defmodule BadResourceRegistry do
  def handle_call({:get, id}, _from, %{resources: resources} = state) do
    resource = Enum.find(resources, &(&1.id == id))
    {:reply, resource, state}  # Blocks concurrent access
  end
end

# DON'T: Synchronous file I/O in request path
def lookup_with_lazy_load(id) do
  case :ets.lookup(@table, id) do
    [] ->
      # BAD: Blocks caller while loading
      {:ok, resource} = load_from_disk(id)
      resource
    [{^id, resource}] ->
      resource
  end
end

# DON'T: Unbound memory growth
def add_resource(resource) do
  # BAD: No size limits or eviction
  :ets.insert(@table, {resource.id, resource})
end
```

### ✅ Correct Implementations

```elixir
# DO: Use ETS for concurrent access
def lookup(id) do
  case :ets.lookup(@table, id) do
    [{^id, resource}] -> {:ok, resource}
    [] -> {:error, :not_found}
  end
end

# DO: Async loading with caching
def maybe_load_resource(id) do
  case lookup(id) do
    {:ok, resource} -> {:ok, resource}
    {:error, :not_found} ->
      # Trigger async load for future requests
      GenServer.cast(__MODULE__, {:load_async, id})
      {:error, :not_found}
  end
end

# DO: Memory bounds checking
def add_resource(resource) do
  if :ets.info(@table, :size) < @max_resources do
    :ets.insert(@table, {resource.id, resource})
  else
    evict_oldest_resource()
    :ets.insert(@table, {resource.id, resource})
  end
end
```

## Usage Guidelines

### When to Apply This Pattern

✅ **Good Fit:**
- Configuration management systems
- Plugin architectures
- Development tool integration
- Content management systems
- Asset compilation pipelines
- Template rendering systems

❌ **Poor Fit:**
- Simple key-value storage
- Static configuration files
- Binary asset management
- Real-time data streams
- Distributed caching
- Transaction-heavy workloads

### Implementation Checklist

- [ ] GenServer for lifecycle management
- [ ] ETS tables for high-performance storage
- [ ] Recursive directory scanning
- [ ] Type detection logic
- [ ] Metadata parsing for multiple formats
- [ ] Error isolation and graceful degradation
- [ ] Telemetry integration
- [ ] Hot reload capabilities
- [ ] Comprehensive test coverage
- [ ] Performance benchmarks
- [ ] Memory usage monitoring
- [ ] OTP supervision integration

## Related AIAD Patterns

- [ETS Storage Pattern](.aiad/patterns/ets-storage.pattern.md)
- [Dynamic Loading Pattern](.aiad/patterns/dynamic-loading.pattern.md)
- [Mix Task CLI Pattern](.aiad/patterns/mix-task-cli.pattern.md)
- [Hot Reload Pattern](.aiad/patterns/hot-reload.pattern.md)

## Reference Implementation

**Location**: `apps/prismatic_claude/lib/prismatic_claude/resource_registry.ex`
**Documentation**: [Architecture Guide](../../docs/architecture/resource-registry.md)
**Tests**: `apps/prismatic_claude/test/prismatic_claude/resource_registry_test.exs`
**Benchmarks**: `apps/prismatic_claude/bench/resource_registry_bench.exs`

---

**Pattern Author**: Prismatic Platform Team
**Last Updated**: 2026-02-23
**Next Review**: 2026-05-23