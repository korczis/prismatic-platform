# Glossary Troubleshooting Guide

**Version**: 1.0.0
**Created**: February 22, 2026
**Target Audience**: Support Engineers, Platform Engineers, Developers
**System**: Prismatic Platform Glossary (Meilisearch)

This guide provides systematic troubleshooting procedures for the Prismatic Platform glossary system.

## Quick Diagnostics

### Health Check Command

Start every troubleshooting session with this command:

```elixir
iex> health = GlossaryIndexer.health_check()
iex> IO.inspect(health, label: "System Health", pretty: true)
```

Expected healthy output:
```elixir
{:ok, %{
  status: :healthy,
  checks: %{
    meilisearch_connection: :ok,
    index_exists: :ok,
    data_integrity: :ok,
    response_time_ms: 42
  },
  timestamp: ~U[2026-02-22 10:30:00Z]
}}
```

### System Statistics

```elixir
iex> stats = GlossaryIndexer.get_stats()
iex> IO.inspect(stats.stats, label: "Performance Stats")
```

Expected good stats:
```elixir
%{
  total_indexed: 612,
  total_searches: 1234,
  cache_hits: 890,
  cache_misses: 123,
  cache_hit_ratio: 0.878,
  last_health_check: ~U[2026-02-22 10:29:00Z],
  health_status: :healthy
}
```

## Common Issues and Solutions

### Issue 1: No Search Results

**Symptoms**:
- All searches return empty arrays `[]`
- UI shows "No results found" for known terms
- `term_count()` returns 0

**Diagnosis Steps**:

1. **Check Index Population**:
```elixir
iex> {:ok, count} = GlossaryIndexer.count()
iex> IO.puts("Indexed terms: #{count}")
```

2. **Check Source Files**:
```bash
# Count glossary markdown files
find sites/promo/content/glossary -name "*.md" ! -name "_index.md" | wc -l
```

3. **Check Meilisearch Connection**:
```elixir
iex> {:ok, adapter} = GlossaryIndexer.get_adapter()
iex> PrismaticStorageMeilisearch.count(adapter, :all)
```

**Root Causes and Solutions**:

#### A. Empty Index
```elixir
# Solution: Force reindex
iex> GlossaryIndexer.load_all_terms(force_reload: true)
{:ok, %{indexed: 612, failed: 0, duration_ms: 2547}}
```

#### B. Meilisearch Service Down
```bash
# Check service status
systemctl status meilisearch

# Restart if needed
sudo systemctl restart meilisearch

# Wait for startup
sleep 5

# Reindex
iex -S mix
iex> GlossaryIndexer.load_all_terms(force_reload: true)
```

#### C. Connection Configuration Error
```elixir
# Check configuration
iex> config = Application.get_env(:prismatic, :meilisearch, [])
iex> IO.inspect(config, label: "Meilisearch Config")

# Expected config:
[
  host: "http://localhost:7700",
  api_key: nil  # or your API key
]
```

### Issue 2: Slow Search Performance

**Symptoms**:
- Searches taking >200ms consistently
- UI feels sluggish during search
- High CPU usage during searches

**Diagnosis Steps**:

1. **Check Response Times**:
```elixir
iex> {:ok, health} = GlossaryIndexer.health_check()
iex> IO.puts("Response time: #{health.checks.response_time_ms}ms")
```

2. **Check Cache Performance**:
```elixir
iex> stats = GlossaryIndexer.get_stats()
iex> IO.puts("Cache hit ratio: #{Float.round(stats.stats.cache_hit_ratio * 100, 1)}%")
```

3. **Profile Direct Meilisearch**:
```elixir
iex> {:ok, adapter} = GlossaryIndexer.get_adapter()
iex> {time, {:ok, _}} = :timer.tc(fn ->
  PrismaticStorageMeilisearch.query(adapter, {:search, "test"})
end)
iex> IO.puts("Direct Meilisearch time: #{time / 1000}ms")
```

**Root Causes and Solutions**:

#### A. Low Cache Hit Ratio (<70%)
```elixir
# Solution: Clear and rebuild cache
iex> GlossaryIndexer.clear_cache()
iex> GlossaryContext.search_glossary_terms("genserver")  # Warm cache
iex> GlossaryContext.search_glossary_terms("actor model")  # Warm cache
```

#### B. Meilisearch Performance Issues
```elixir
# Solution: Optimize search settings
defmodule SearchOptimizer do
  def optimize() do
    {:ok, adapter} = GlossaryIndexer.get_adapter()

    PrismaticStorageMeilisearch.update_settings(adapter, %{
      "searchableAttributes" => ["title", "description"],  # Reduce fields
      "rankingRules" => ["words", "typo", "exactness"],   # Optimize ranking
      "stopWords" => ["the", "a", "an", "and", "or"]     # Filter noise
    })
  end
end

iex> SearchOptimizer.optimize()
```

#### C. Memory Pressure
```elixir
# Check memory usage
iex> memory = :erlang.memory()
iex> IO.puts("Total: #{div(memory[:total], 1024*1024)}MB")
iex> IO.puts("ETS: #{div(memory[:ets], 1024*1024)}MB")

# Solution: Force garbage collection
iex> :erlang.garbage_collect()
iex> GlossaryIndexer.clear_cache()
```

### Issue 3: Index Corruption or Data Inconsistency

**Symptoms**:
- Terms exist in files but not in search results
- Search returns partial or malformed data
- Health check reports data integrity issues
- Parsing errors in logs

**Diagnosis Steps**:

1. **Data Integrity Check**:
```elixir
iex> {:ok, health} = GlossaryIndexer.health_check(quick: false)
iex> IO.inspect(health.checks.data_integrity, label: "Data Integrity")
```

2. **Count Comparison**:
```elixir
# Count source files
iex> file_count = File.ls!("sites/promo/content/glossary")
     |> Enum.count(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)

# Count indexed terms
iex> {:ok, index_count} = GlossaryIndexer.count()

iex> IO.puts("Files: #{file_count}, Indexed: #{index_count}")
```

3. **Check for Parsing Errors**:
```elixir
# Test parsing of first few files
iex> test_files = File.ls!("sites/promo/content/glossary")
     |> Enum.filter(&String.ends_with?(&1, ".md"))
     |> Enum.take(5)

iex> Enum.each(test_files, fn file ->
  path = "sites/promo/content/glossary/#{file}"
  case GlossaryIndexer.parse_glossary_file(path) do
    {:ok, _} -> IO.puts("✅ #{file}")
    {:error, reason} -> IO.puts("❌ #{file}: #{inspect(reason)}")
  end
end)
```

**Root Causes and Solutions**:

#### A. TOML Parsing Errors
**Check specific file**:
```bash
# Find problematic files
cd sites/promo/content/glossary
for file in *.md; do
  if [[ "$file" != "_index.md" ]]; then
    echo "Checking $file..."
    # Extract TOML frontmatter
    awk '/^\+\+\+$/,/^\+\+\+$/' "$file" | head -n -1 | tail -n +2 > temp.toml
    if ! python3 -c "import tomllib; tomllib.load(open('temp.toml', 'rb'))" 2>/dev/null; then
      echo "❌ TOML error in $file"
    fi
  fi
done
rm -f temp.toml
```

**Fix TOML syntax**:
```elixir
# Common TOML issues and fixes:
# 1. Unquoted strings with special characters
# Bad:  title = Actor Model: Advanced
# Good: title = "Actor Model: Advanced"

# 2. Missing quotes in arrays
# Bad:  tags = [elixir, otp]
# Good: tags = ["elixir", "otp"]

# 3. Invalid boolean values
# Bad:  beam_related = True
# Good: beam_related = true
```

#### B. Missing or Invalid Frontmatter
**Check file structure**:
```bash
# Files should start with +++
head -3 sites/promo/content/glossary/actor-model.md
```

Expected format:
```markdown
+++
title = "Actor Model"

[extra]
description = "A mathematical model of concurrent computation"
+++

# Actor Model content here...
```

#### C. Index Corruption
```elixir
# Solution: Complete rebuild
iex> GlossaryIndexer.clear_cache()
iex> GlossaryIndexer.load_all_terms(force_reload: true, batch_size: 25)
```

### Issue 4: Memory Issues

**Symptoms**:
- Steadily increasing memory usage
- Out of memory errors
- Erlang VM crashes
- System becomes unresponsive

**Diagnosis Steps**:

1. **Monitor Memory Trends**:
```elixir
# Check current memory
iex> memory = :erlang.memory()
iex> total_mb = div(memory[:total], 1024*1024)
iex> ets_mb = div(memory[:ets], 1024*1024)
iex> processes_mb = div(memory[:processes], 1024*1024)
iex> IO.puts("Total: #{total_mb}MB, ETS: #{ets_mb}MB, Processes: #{processes_mb}MB")

# Monitor over time
iex> Enum.each(1..10, fn i ->
  Process.sleep(2000)
  memory = :erlang.memory()
  IO.puts("#{i}: #{div(memory[:total], 1024*1024)}MB")
end)
```

2. **Check ETS Cache Size**:
```elixir
iex> case :ets.info(:glossary_cache) do
  :undefined -> IO.puts("Cache not found")
  info ->
    size = Keyword.get(info, :size, 0)
    memory_words = Keyword.get(info, :memory, 0)
    memory_mb = Float.round(memory_words * 8 / (1024 * 1024), 2)
    IO.puts("Cache entries: #{size}, Memory: #{memory_mb}MB")
end
```

3. **Check GenServer Memory**:
```elixir
iex> case Process.whereis(GlossaryIndexer) do
  nil -> IO.puts("GenServer not running")
  pid ->
    {:memory, bytes} = Process.info(pid, :memory)
    IO.puts("GenServer memory: #{Float.round(bytes / (1024*1024), 2)}MB")
end
```

**Root Causes and Solutions**:

#### A. Unbounded Cache Growth
```elixir
# Solution: Clear cache and implement limits
iex> GlossaryIndexer.clear_cache()

# Check if memory reduces
iex> :erlang.garbage_collect()
iex> IO.puts("Memory after cleanup: #{div(:erlang.memory(:total), 1024*1024)}MB")
```

#### B. Memory Leaks in GenServer
```elixir
# Solution: Restart GenServer
iex> GenServer.stop(GlossaryIndexer)
iex> {:ok, _} = GlossaryIndexer.start_link([])

# Verify memory usage normalized
```

#### C. Large Dataset in Memory
```elixir
# Solution: Use streaming for large operations
defmodule MemoryEfficientIndexing do
  def index_in_batches() do
    GlossaryIndexer.load_all_terms(
      batch_size: 10,          # Smaller batches
      parallel_batches: 1,     # Sequential processing
      force_reload: true
    )
  end
end

iex> MemoryEfficientIndexing.index_in_batches()
```

### Issue 5: Connection Issues

**Symptoms**:
- "Connection refused" errors
- Timeouts during operations
- Intermittent failures

**Diagnosis Steps**:

1. **Test Direct Connection**:
```bash
# Test Meilisearch directly
curl -v http://localhost:7700/health

# Expected response: {"status": "available"}
```

2. **Check Service Status**:
```bash
# SystemD service
systemctl status meilisearch

# Docker container
docker ps | grep meilisearch

# Process check
ps aux | grep meilisearch
```

3. **Check Network Connectivity**:
```bash
# Test port
telnet localhost 7700

# Check listening ports
ss -tlnp | grep 7700
```

**Root Causes and Solutions**:

#### A. Meilisearch Service Not Running
```bash
# Solution: Start service
sudo systemctl start meilisearch

# Enable auto-start
sudo systemctl enable meilisearch

# Check logs
sudo journalctl -u meilisearch --since "10 minutes ago"
```

#### B. Port Configuration Issues
```bash
# Check Meilisearch config
sudo cat /etc/meilisearch/config.toml

# Expected config:
# http_addr = "127.0.0.1:7700"
# env = "development"  # or "production"
```

#### C. Firewall Issues
```bash
# Check if port is blocked
sudo ufw status | grep 7700

# Allow port if needed (local development only)
sudo ufw allow 7700
```

### Issue 6: Performance Degradation

**Symptoms**:
- Gradually increasing response times
- CPU usage spikes during searches
- System becomes less responsive over time

**Diagnosis Steps**:

1. **Performance Baseline**:
```elixir
# Measure current performance
iex> {time, _} = :timer.tc(fn ->
  GlossaryContext.search_glossary_terms("genserver")
end)
iex> IO.puts("Search time: #{time / 1000}ms")
```

2. **System Resource Check**:
```bash
# CPU usage
top -p $(pgrep beam.smp)

# Memory pressure
free -h

# Disk I/O
iostat -x 1 5
```

3. **Meilisearch Performance**:
```bash
# Check Meilisearch CPU/Memory
top -p $(pgrep meilisearch)

# Check index stats
curl http://localhost:7700/indexes/glossary_terms/stats
```

**Root Causes and Solutions**:

#### A. Index Fragmentation
```elixir
# Solution: Rebuild index
iex> GlossaryIndexer.load_all_terms(force_reload: true)
```

#### B. Suboptimal Query Patterns
```elixir
# Analyze query patterns
defmodule QueryAnalyzer do
  def analyze_slow_queries() do
    # This would integrate with your logging system
    # Look for patterns in slow queries
    IO.puts("Check application logs for slow query patterns")
  end
end

# Solution: Optimize frequent queries
iex> QueryAnalyzer.analyze_slow_queries()
```

#### C. Resource Contention
```bash
# Solution: Restart services during low usage
sudo systemctl restart meilisearch
# Then restart Elixir application
```

## Advanced Diagnostics

### Comprehensive System Diagnostic

```elixir
defmodule ComprehensiveDiagnostic do
  def run_full_diagnostic() do
    IO.puts("=== GLOSSARY SYSTEM DIAGNOSTIC ===")

    # 1. System Health
    IO.puts("\n1. SYSTEM HEALTH:")
    case GlossaryIndexer.health_check() do
      {:ok, health} ->
        IO.puts("   Status: #{health.status}")
        IO.puts("   Response Time: #{health.checks.response_time_ms}ms")
        Enum.each(health.checks, fn {check, result} ->
          IO.puts("   #{check}: #{inspect(result)}")
        end)

      {:error, error} ->
        IO.puts("   HEALTH CHECK FAILED: #{inspect(error)}")
    end

    # 2. Performance Stats
    IO.puts("\n2. PERFORMANCE STATS:")
    stats = GlossaryIndexer.get_stats()
    IO.puts("   Total Searches: #{stats.stats.total_searches}")
    IO.puts("   Cache Hit Ratio: #{Float.round(stats.stats.cache_hit_ratio * 100, 1)}%")
    IO.puts("   Total Indexed: #{stats.stats.total_indexed}")

    # 3. System Resources
    IO.puts("\n3. SYSTEM RESOURCES:")
    memory = :erlang.memory()
    IO.puts("   Total Memory: #{div(memory[:total], 1024*1024)}MB")
    IO.puts("   ETS Memory: #{div(memory[:ets], 1024*1024)}MB")
    IO.puts("   Process Count: #{length(Process.list())}")

    # 4. Cache Analysis
    IO.puts("\n4. CACHE ANALYSIS:")
    case :ets.info(:glossary_cache) do
      :undefined ->
        IO.puts("   Cache: Not found")
      info ->
        IO.puts("   Cache Entries: #{Keyword.get(info, :size, 0)}")
        memory_mb = Keyword.get(info, :memory, 0) * 8 / (1024*1024)
        IO.puts("   Cache Memory: #{Float.round(memory_mb, 2)}MB")
    end

    # 5. Index Stats
    IO.puts("\n5. INDEX STATS:")
    case GlossaryIndexer.count() do
      {:ok, count} ->
        IO.puts("   Indexed Terms: #{count}")
      {:error, error} ->
        IO.puts("   INDEX ERROR: #{inspect(error)}")
    end

    # 6. Configuration
    IO.puts("\n6. CONFIGURATION:")
    config = Application.get_env(:prismatic, :meilisearch, [])
    IO.puts("   Host: #{Keyword.get(config, :host, "default")}")
    IO.puts("   API Key: #{if Keyword.get(config, :api_key), do: "Set", else: "None"}")

    # 7. Recent Performance
    IO.puts("\n7. RECENT PERFORMANCE TEST:")
    {time, result} = :timer.tc(fn ->
      GlossaryContext.search_glossary_terms("test")
    end)
    IO.puts("   Test Search Time: #{Float.round(time / 1000, 1)}ms")
    IO.puts("   Test Results: #{length(result)} terms")

    IO.puts("\n=== DIAGNOSTIC COMPLETE ===")
  end
end

# Run comprehensive diagnostic
iex> ComprehensiveDiagnostic.run_full_diagnostic()
```

### Performance Profiling

```elixir
defmodule PerformanceProfiler do
  def profile_search_operations(iterations \\ 100) do
    IO.puts("=== SEARCH PERFORMANCE PROFILE ===")

    queries = ["genserver", "actor model", "process", "elixir", "otp"]
    results = []

    # Profile different query types
    Enum.each(queries, fn query ->
      IO.puts("\nProfiling query: '#{query}'")

      times = Enum.map(1..iterations, fn _i ->
        {time, _result} = :timer.tc(fn ->
          GlossaryContext.search_glossary_terms(query)
        end)
        time / 1000  # Convert to milliseconds
      end)

      avg_time = Enum.sum(times) / length(times)
      min_time = Enum.min(times)
      max_time = Enum.max(times)
      p95_time = Enum.at(Enum.sort(times), round(length(times) * 0.95))

      IO.puts("  Average: #{Float.round(avg_time, 1)}ms")
      IO.puts("  Min: #{Float.round(min_time, 1)}ms")
      IO.puts("  Max: #{Float.round(max_time, 1)}ms")
      IO.puts("  P95: #{Float.round(p95_time, 1)}ms")

      results = [{query, avg_time, p95_time} | results]
    end)

    IO.puts("\n=== PERFORMANCE SUMMARY ===")
    Enum.each(results, fn {query, avg, p95} ->
      IO.puts("#{query}: avg=#{Float.round(avg, 1)}ms, p95=#{Float.round(p95, 1)}ms")
    end)

    results
  end

  def profile_indexing_operations() do
    IO.puts("=== INDEXING PERFORMANCE PROFILE ===")

    # Test different batch sizes
    batch_sizes = [10, 25, 50, 100]

    Enum.each(batch_sizes, fn batch_size ->
      IO.puts("\nTesting batch size: #{batch_size}")

      {time, result} = :timer.tc(fn ->
        GlossaryIndexer.load_all_terms(
          force_reload: true,
          batch_size: batch_size
        )
      end)

      case result do
        {:ok, stats} ->
          duration_ms = time / 1000
          throughput = stats.indexed / (duration_ms / 1000)
          IO.puts("  Duration: #{Float.round(duration_ms, 0)}ms")
          IO.puts("  Indexed: #{stats.indexed} terms")
          IO.puts("  Throughput: #{Float.round(throughput, 1)} terms/sec")

        {:error, error} ->
          IO.puts("  ERROR: #{inspect(error)}")
      end
    end)
  end
end

# Run performance profiling
iex> PerformanceProfiler.profile_search_operations(50)
iex> PerformanceProfiler.profile_indexing_operations()
```

## Emergency Procedures

### Emergency Restart Procedure

When the system is completely unresponsive:

```bash
#!/bin/bash
# emergency-restart.sh

echo "=== EMERGENCY GLOSSARY RESTART ==="

# 1. Stop services
echo "Stopping services..."
sudo systemctl stop meilisearch
pkill -f "beam.smp.*prismatic"

# 2. Clean up resources
echo "Cleaning up..."
# Clear any stale locks or temp files

# 3. Start Meilisearch
echo "Starting Meilisearch..."
sudo systemctl start meilisearch
sleep 5

# 4. Verify Meilisearch is up
if curl -f http://localhost:7700/health >/dev/null 2>&1; then
  echo "✅ Meilisearch is running"
else
  echo "❌ Meilisearch failed to start"
  exit 1
fi

# 5. Start Elixir application
echo "Starting Elixir application..."
# Your application startup command here
# e.g., systemctl start prismatic-app

echo "=== RESTART COMPLETE ==="
```

### Data Recovery Procedure

If the index is corrupted and needs recovery:

```elixir
defmodule EmergencyRecovery do
  def full_recovery_procedure() do
    IO.puts("=== EMERGENCY DATA RECOVERY ===")

    # Step 1: Backup current state
    IO.puts("1. Creating backup...")
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    backup_current_index(timestamp)

    # Step 2: Clear corrupted data
    IO.puts("2. Clearing corrupted data...")
    GlossaryIndexer.clear_cache()

    # Step 3: Verify source files
    IO.puts("3. Verifying source files...")
    case verify_source_files() do
      {:ok, count} ->
        IO.puts("   ✅ #{count} source files verified")

      {:error, issues} ->
        IO.puts("   ❌ Source file issues found:")
        Enum.each(issues, &IO.puts("      - #{&1}"))
        return {:error, :source_file_issues}
    end

    # Step 4: Rebuild index
    IO.puts("4. Rebuilding index...")
    case GlossaryIndexer.load_all_terms(
      force_reload: true,
      batch_size: 10,  # Small batches for reliability
      parallel_batches: 1
    ) do
      {:ok, stats} ->
        IO.puts("   ✅ Indexed #{stats.indexed} terms in #{stats.duration_ms}ms")

      {:error, error} ->
        IO.puts("   ❌ Indexing failed: #{inspect(error)}")
        return {:error, :indexing_failed}
    end

    # Step 5: Verify recovery
    IO.puts("5. Verifying recovery...")
    case verify_recovery() do
      :ok ->
        IO.puts("   ✅ Recovery successful")
        {:ok, :recovery_complete}

      {:error, reason} ->
        IO.puts("   ❌ Recovery verification failed: #{reason}")
        {:error, :verification_failed}
    end
  end

  defp backup_current_index(timestamp) do
    # This would backup the current Meilisearch index
    # Implementation depends on your backup strategy
    :ok
  end

  defp verify_source_files() do
    issues = []

    # Check if glossary directory exists
    unless File.dir?("sites/promo/content/glossary") do
      issues = ["Glossary directory not found" | issues]
    end

    # Check for markdown files
    case File.ls("sites/promo/content/glossary") do
      {:ok, files} ->
        md_files = Enum.filter(files, &String.ends_with?(&1, ".md"))
        if length(md_files) < 10 do
          issues = ["Too few markdown files found: #{length(md_files)}" | issues]
        end

      {:error, reason} ->
        issues = ["Cannot list glossary directory: #{reason}" | issues]
    end

    if issues == [] do
      {:ok, count_markdown_files()}
    else
      {:error, issues}
    end
  end

  defp verify_recovery() do
    # Test basic functionality
    with {:ok, count} when count > 0 <- GlossaryIndexer.count(),
         {:ok, health} <- GlossaryIndexer.health_check(),
         true <- health.status == :healthy,
         results when length(results) > 0 <- GlossaryContext.search_glossary_terms("test") do
      :ok
    else
      {:ok, 0} -> {:error, "Index is empty after recovery"}
      {:ok, health} -> {:error, "Health check failed: #{health.status}"}
      [] -> {:error, "Search returns no results"}
      {:error, reason} -> {:error, reason}
    end
  end

  defp count_markdown_files() do
    File.ls!("sites/promo/content/glossary")
    |> Enum.count(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)
  end
end

# Run emergency recovery
iex> EmergencyRecovery.full_recovery_procedure()
```

## Prevention and Monitoring

### Automated Health Monitoring

Set up automated monitoring to catch issues before they become critical:

```elixir
defmodule HealthMonitor do
  use GenServer

  @check_interval :timer.minutes(5)
  @alert_thresholds %{
    response_time_ms: 100,
    cache_hit_ratio: 0.7,
    error_rate: 0.05
  }

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def init(_) do
    schedule_health_check()
    {:ok, %{alerts_sent: []}}
  end

  def handle_info(:health_check, state) do
    case perform_health_assessment() do
      {:ok, :healthy} ->
        # System is healthy, clear any previous alerts
        {:noreply, %{state | alerts_sent: []}}

      {:warning, issues} ->
        send_alerts_if_needed(issues, state.alerts_sent, :warning)
        {:noreply, %{state | alerts_sent: add_alerts(state.alerts_sent, issues)}}

      {:critical, issues} ->
        send_alerts_if_needed(issues, state.alerts_sent, :critical)
        {:noreply, %{state | alerts_sent: add_alerts(state.alerts_sent, issues)}}
    end

    schedule_health_check()
    {:noreply, state}
  end

  defp perform_health_assessment() do
    issues = []

    # Check response time
    case GlossaryIndexer.health_check() do
      {:ok, health} ->
        issues = if health.checks.response_time_ms > @alert_thresholds.response_time_ms do
          ["High response time: #{health.checks.response_time_ms}ms" | issues]
        else
          issues
        end

      {:error, _} ->
        return {:critical, ["Health check failed"]}
    end

    # Check cache performance
    stats = GlossaryIndexer.get_stats()
    issues = if stats.stats.cache_hit_ratio < @alert_thresholds.cache_hit_ratio do
      ["Low cache hit ratio: #{Float.round(stats.stats.cache_hit_ratio * 100, 1)}%" | issues]
    else
      issues
    end

    # Check memory usage
    memory_mb = :erlang.memory(:total) / (1024 * 1024)
    issues = if memory_mb > 100 do
      ["High memory usage: #{Float.round(memory_mb, 1)}MB" | issues]
    else
      issues
    end

    cond do
      length(issues) == 0 -> {:ok, :healthy}
      Enum.any?(issues, &String.contains?(&1, "failed")) -> {:critical, issues}
      true -> {:warning, issues}
    end
  end

  defp send_alerts_if_needed(issues, previous_alerts, severity) do
    new_issues = issues -- previous_alerts

    if length(new_issues) > 0 do
      alert_message = """
      Glossary System Alert (#{severity})

      Issues detected:
      #{Enum.map(new_issues, &("- #{&1}")) |> Enum.join("\n")}

      Timestamp: #{DateTime.utc_now()}
      """

      # Send to monitoring system (e.g., Slack, email, PagerDuty)
      Logger.warning(alert_message)
      # notify_monitoring_system(alert_message, severity)
    end
  end

  defp add_alerts(previous, new_issues), do: Enum.uniq(previous ++ new_issues)

  defp schedule_health_check() do
    Process.send_after(self(), :health_check, @check_interval)
  end
end

# Start health monitoring
iex> {:ok, _} = HealthMonitor.start_link([])
```

### Preventive Maintenance Checklist

**Daily** (automated):
- [ ] Health check passes
- [ ] Response time < 100ms
- [ ] Cache hit ratio > 80%
- [ ] Memory usage < 50MB
- [ ] No errors in logs

**Weekly** (manual):
- [ ] Review slow query logs
- [ ] Check index fragmentation
- [ ] Verify backup integrity
- [ ] Performance trend analysis
- [ ] Clear cache for fresh baseline

**Monthly** (planned):
- [ ] Full system diagnostic
- [ ] Index optimization/rebuild
- [ ] Capacity planning review
- [ ] Update monitoring thresholds
- [ ] Security review

---

## Conclusion

This troubleshooting guide provides systematic approaches to diagnosing and resolving issues with the Prismatic Platform glossary system. The key to effective troubleshooting is:

1. **Start with health checks** - Always begin with `GlossaryIndexer.health_check()`
2. **Follow systematic diagnosis** - Work through symptoms methodically
3. **Use the provided tools** - Leverage built-in diagnostics and profiling
4. **Document solutions** - Keep track of what works for future reference
5. **Implement monitoring** - Prevent issues through proactive monitoring

**Remember**: Most glossary issues can be resolved through cache clearing, reindexing, or service restart. When in doubt, these three steps resolve 90% of common problems:

1. `GlossaryIndexer.clear_cache()`
2. `GlossaryIndexer.load_all_terms(force_reload: true)`
3. `systemctl restart meilisearch`

For complex issues not covered in this guide, escalate to the Platform Engineering team with the output from the comprehensive diagnostic tool.

---

**Document Owner**: Platform Engineering Team
**Emergency Contact**: platform-engineering@company.com
**Last Updated**: February 22, 2026
**Next Review**: March 22, 2026