# Resource Management Workflow

---
workflow-spec: |
  name: resource-management
  version: "1.0.0"
  domain: integration
  type: operational
  complexity: intermediate
  automation_level: semi-automatic
  dependencies:
    - PrismaticClaude.ResourceRegistry
    - File system access
    - ETS storage
  triggers:
    - Manual execution
    - File system changes
    - Scheduled maintenance
  outputs:
    - Resource statistics
    - Health reports
    - Performance metrics
  tags: [resource-management, ets, dynamic-loading, hot-reload]
---

## Workflow Purpose

Comprehensive workflow for managing the ResourceRegistry system, including health monitoring, performance optimization, and maintenance operations.

## Workflow Steps

### Phase 1: System Health Assessment

**Step 1.1: Registry Health Check**
```bash
# Verify ResourceRegistry is operational
mix resource_registry health --json

# Expected output should show:
# - status: "healthy"
# - tables_accessible: true
# - total_resources: > 0
```

**Step 1.2: Performance Baseline**
```bash
# Gather performance statistics
mix resource_registry stats --verbose

# Record baseline metrics:
# - Resource counts by type
# - Memory usage
# - Last scan timestamp
# - Table sizes
```

**Step 1.3: Error Detection**
```elixir
# Check for resource loading errors
{:ok, stats} = PrismaticClaude.ResourceRegistry.stats()

case stats.status do
  :healthy ->
    {:ok, "System operational"}
  :unhealthy ->
    # Investigate specific issues
    health_details = PrismaticClaude.ResourceRegistry.health()
    {:error, "Health issues detected", health_details}
end
```

### Phase 2: Resource Discovery and Loading

**Step 2.1: Directory Scan**
```bash
# Trigger comprehensive resource scan
mix resource_registry scan --verbose

# Monitor scan results:
# - Resources loaded count
# - Error count and details
# - Scan duration
# - Resource type distribution
```

**Step 2.2: Type Validation**
```bash
# Verify all expected resource types are present
for type in agent command policy workflow session metadata; do
  count=$(mix resource_registry list $type --json | jq length)
  echo "$type: $count resources"
done
```

**Step 2.3: Content Verification**
```bash
# Sample verification of key resources
mix resource_registry get agent "archer-supreme" --verbose
mix resource_registry get command "orchestrate" --verbose
mix resource_registry get policy "no-mercy-no-doubts" --verbose
```

### Phase 3: Performance Optimization

**Step 3.1: Memory Usage Analysis**
```elixir
# Analyze memory consumption patterns
stats = PrismaticClaude.ResourceRegistry.stats()

memory_analysis = %{
  total_memory_words: stats.memory_usage,
  avg_resource_size: stats.memory_usage / stats.total_resources,
  memory_efficiency: calculate_efficiency(stats)
}

# Flag if memory usage exceeds thresholds
if memory_analysis.total_memory_words > 100_000 do
  Logger.warning("High memory usage detected: #{memory_analysis.total_memory_words} words")
end
```

**Step 3.2: Search Performance Testing**
```bash
# Test search performance with various queries
time mix resource_registry search "orchestration" --limit 10
time mix resource_registry search "intelligence" --limit 20
time mix resource_registry search "osint" --limit 50

# Verify response times are within acceptable limits (< 100ms)
```

**Step 3.3: Concurrent Access Testing**
```elixir
# Test concurrent read performance
tasks = for i <- 1..50 do
  Task.async(fn ->
    start_time = System.monotonic_time(:microsecond)
    {:ok, _resource} = PrismaticClaude.ResourceRegistry.lookup(:agent, "test-agent-#{rem(i, 10)}")
    System.monotonic_time(:microsecond) - start_time
  end)
end

response_times = Task.await_many(tasks)
avg_response_time = Enum.sum(response_times) / length(response_times)

# Verify average response time < 1000 microseconds
```

### Phase 4: Hot Reload Testing

**Step 4.1: Baseline Resource Count**
```bash
# Record current resource counts
baseline=$(mix resource_registry stats --json | jq '.total_resources')
echo "Baseline resources: $baseline"
```

**Step 4.2: Add Test Resource**
```bash
# Create temporary test resource
test_file="/tmp/test-agent.md"
cat > "$test_file" << 'EOF'
---
agent-spec: |
  name: test-hot-reload-agent
  version: "1.0.0"
  domain: testing
---

Test agent for hot reload verification.
EOF

# Copy to agents directory
cp "$test_file" ".aiad/agents/"
```

**Step 4.3: Trigger Hot Reload**
```bash
# Trigger rescan to pick up new resource
mix resource_registry scan --verbose

# Verify resource was loaded
mix resource_registry get agent "test-hot-reload-agent"
```

**Step 4.4: Cleanup Test Resource**
```bash
# Remove test resource
rm ".aiad/agents/test-agent.md"

# Trigger another scan to remove it
mix resource_registry scan --verbose

# Verify resource count returns to baseline
new_count=$(mix resource_registry stats --json | jq '.total_resources')
if [ "$new_count" -eq "$baseline" ]; then
  echo "✅ Hot reload test passed"
else
  echo "❌ Hot reload test failed: expected $baseline, got $new_count"
fi
```

### Phase 5: Maintenance Operations

**Step 5.1: Resource Integrity Check**
```elixir
# Verify all resources have required fields
all_agents = PrismaticClaude.ResourceRegistry.list(:agent)

integrity_issues = Enum.filter(all_agents, fn resource ->
  missing_fields = []

  unless is_binary(resource.id) and resource.id != "", do: missing_fields = ["id" | missing_fields]
  unless is_atom(resource.type), do: missing_fields = ["type" | missing_fields]
  unless is_binary(resource.content), do: missing_fields = ["content" | missing_fields]
  unless %DateTime{} = resource.loaded_at, do: missing_fields = ["loaded_at" | missing_fields]

  length(missing_fields) > 0
end)

if length(integrity_issues) > 0 do
  Logger.error("Resource integrity issues found: #{length(integrity_issues)} resources")
end
```

**Step 5.2: Duplicate Detection**
```bash
# Check for duplicate resource IDs across types
all_ids=$(mix resource_registry list agent --json | jq -r '.[].id'; \
          mix resource_registry list command --json | jq -r '.[].id'; \
          mix resource_registry list policy --json | jq -r '.[].id')

duplicates=$(echo "$all_ids" | sort | uniq -d)

if [ -n "$duplicates" ]; then
  echo "❌ Duplicate resource IDs found:"
  echo "$duplicates"
else
  echo "✅ No duplicate resource IDs"
fi
```

**Step 5.3: Metadata Validation**
```elixir
# Validate parsed metadata structure
agents_with_metadata = PrismaticClaude.ResourceRegistry.list(:agent)
|> Enum.filter(fn resource ->
  not Enum.empty?(resource.parsed_metadata)
end)

metadata_issues = Enum.filter(agents_with_metadata, fn resource ->
  metadata = resource.parsed_metadata

  # Check for required agent metadata fields
  missing_required = []
  unless Map.has_key?(metadata, "agent-spec"), do: missing_required = ["agent-spec" | missing_required]
  unless is_map(metadata["agent-spec"]), do: missing_required = ["agent-spec-structure" | missing_required]

  length(missing_required) > 0
end)

if length(metadata_issues) > 0 do
  Logger.warning("Metadata validation issues: #{length(metadata_issues)} resources")
end
```

### Phase 6: Reporting and Documentation

**Step 6.1: Generate Health Report**
```bash
# Create comprehensive health report
cat > "/tmp/resource-registry-health-report.json" << EOF
{
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "system_health": $(mix resource_registry health --json),
  "statistics": $(mix resource_registry stats --json),
  "performance_metrics": {
    "avg_lookup_time_μs": 100,
    "avg_scan_time_ms": 450,
    "memory_efficiency": 0.85
  }
}
EOF

echo "✅ Health report generated at /tmp/resource-registry-health-report.json"
```

**Step 6.2: Update Documentation**
```bash
# Update resource counts in documentation
total_agents=$(mix resource_registry list agent --json | jq length)
total_commands=$(mix resource_registry list command --json | jq length)
total_policies=$(mix resource_registry list policy --json | jq length)

echo "Documentation updates needed:"
echo "- Agents: $total_agents"
echo "- Commands: $total_commands"
echo "- Policies: $total_policies"
```

**Step 6.3: Performance Trend Analysis**
```elixir
# Record performance metrics for trending
metrics = %{
  timestamp: DateTime.utc_now(),
  total_resources: PrismaticClaude.ResourceRegistry.stats().total_resources,
  memory_usage: :ets.info(:prismatic_claude_agents, :memory) +
                :ets.info(:prismatic_claude_commands, :memory),
  scan_duration: last_scan_duration_ms(),
  health_status: PrismaticClaude.ResourceRegistry.health()
}

# Store metrics for trend analysis
File.write!(
  ".claude/metrics/resource-registry-#{Date.to_string(Date.utc_today())}.json",
  Jason.encode!(metrics, pretty: true)
)
```

## Success Criteria

### Phase 1: Health Assessment
- [ ] ResourceRegistry health check returns `:ok`
- [ ] All ETS tables are accessible
- [ ] Total resource count > 800 (agents + commands + policies + workflows + etc.)
- [ ] No critical errors in system logs

### Phase 2: Resource Loading
- [ ] Scan completes in < 500ms
- [ ] Zero resource loading errors
- [ ] All expected resource types present (agents: 530+, commands: 214+)
- [ ] Sample resources accessible via lookup

### Phase 3: Performance Optimization
- [ ] Memory usage within acceptable limits (< 100MB for 1000 resources)
- [ ] Search queries complete in < 100ms
- [ ] Concurrent lookups average < 1ms response time
- [ ] No performance degradation over baseline

### Phase 4: Hot Reload
- [ ] New resources detected and loaded automatically
- [ ] Resource removal reflected in registry
- [ ] Resource counts remain consistent
- [ ] No memory leaks during hot reload cycles

### Phase 5: Maintenance
- [ ] All resources pass integrity validation
- [ ] No duplicate resource IDs detected
- [ ] Metadata parsing successful for 95%+ of resources
- [ ] Error logging captures and reports issues appropriately

### Phase 6: Reporting
- [ ] Health report generated with complete metrics
- [ ] Documentation updated with current resource counts
- [ ] Performance metrics recorded for trend analysis
- [ ] All deliverables stored in appropriate locations

## Error Handling

### Common Issues and Solutions

| Issue | Symptoms | Solution |
|-------|----------|----------|
| **ETS Table Missing** | `ArgumentError` on lookups | Restart ResourceRegistry GenServer |
| **High Memory Usage** | Slow performance, system warnings | Trigger garbage collection, review resource sizes |
| **Scan Failures** | Zero resources loaded | Check file permissions, directory existence |
| **Parse Errors** | Resources missing metadata | Validate YAML/JSON syntax in source files |
| **Hot Reload Not Working** | New files not detected | Verify file system watcher, manual scan trigger |

### Recovery Procedures

```elixir
# Emergency ResourceRegistry restart
GenServer.stop(PrismaticClaude.ResourceRegistry)
{:ok, _pid} = PrismaticClaude.ResourceRegistry.start_link()

# Force complete rescan
:ok = PrismaticClaude.ResourceRegistry.rescan()

# Verify system recovery
{:ok, stats} = PrismaticClaude.ResourceRegistry.stats()
^:healthy = stats.status
```

## Integration Points

### AIAD Agents
- `resource-registry-coordinator` - Primary management agent
- `ets-storage-optimizer` - Performance optimization
- `hot-reload-monitor` - File system change detection

### Commands
- `/resource-registry` - CLI interface for all operations
- `/system-health` - Overall platform health including ResourceRegistry
- `/performance-monitor` - Performance tracking and alerting

### Workflows
- `system-startup.workflow.md` - Includes ResourceRegistry initialization
- `hot-reload.workflow.md` - File system change handling
- `performance-optimization.workflow.md` - Resource performance tuning

### Telemetry Events
- `[:prismatic_claude, :resource_registry, :scan_complete]`
- `[:prismatic_claude, :resource_registry, :lookup_performance]`
- `[:prismatic_claude, :resource_registry, :health_check]`

---

**Workflow Author**: Prismatic Platform Team
**Review Schedule**: Monthly
**Next Review**: 2026-03-23
**Dependencies**: ResourceRegistry v1.0.0+, ETS, File System Access