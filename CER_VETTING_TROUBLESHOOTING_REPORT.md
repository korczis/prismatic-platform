# CER Vetting Production Issue - Troubleshooting Report

**Date**: 2025-12-06
**Issue**: Vetting functionality not responding on production for ICO 28433203
**Severity**: URGENT - Production user experience issue

## Problem Description

User clicked "zahájit ověření" (start vetting) button in the CER dashboard and selected "comprehensive" depth (labeled as "Komplexní" in Czech UI), but nothing happened on production.

## Investigation Findings

### 1. UI/Frontend Analysis

**File**: `/apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex`

The frontend implementation appears correct:
- Form properly configured with ICO field and depth selector
- Event handler `handle_event("vet_supplier", ...)` correctly processes the form submission
- Depth options properly mapped: `standard` and `comprehensive`
- Czech translation: "Komplexní" = `comprehensive` depth

### 2. Backend Processing Chain

**Vetting Flow**:
1. `PrismaticCer.vet_supplier/2` → delegates to `PrismaticCer.Vetting.vet_supplier/2`
2. Comprehensive vetting triggers multi-source beneficial ownership verification
3. Sources queried: ARES, Commercial Register, Justice.cz, ISIR, EBR, Tax Authority
4. Nominee risk assessment performed for complex ownership structures

### 3. Critical Issue Identified: Process Timeout/Hanging

**Evidence**:
- Direct IEx test of `PrismaticCer.vet_supplier("28433203", depth: :comprehensive)` times out after 30 seconds
- No error message returned - process appears to hang indefinitely
- Application logs show normal startup but vetting process never completes

## Root Cause Analysis

### Primary Suspects

1. **External API Timeout Issues**
   - One or more Czech registry APIs may be unresponsive
   - Comprehensive vetting queries 6+ sources in parallel
   - Default timeout: 10 seconds per source
   - If multiple sources timeout, total wait can exceed 60 seconds

2. **Beneficial Ownership Module Deadlock**
   - File: `/apps/prismatic_cer/lib/prismatic_cer/beneficial_ownership.ex`
   - Complex parallel query orchestration
   - May be waiting indefinitely for cross-border verification (EBR)

3. **Tax Authority Integration Issue**
   - Recent addition (ARCHER SUPREME BRAVO SQUAD)
   - May not handle production environment correctly
   - Could be missing API keys or configuration

4. **Nominee Risk Assessment Module**
   - Complex ownership structure analysis
   - May encounter infinite loop with circular ownership

## Immediate Fix Recommendations

### 1. Add Request Timeout Protection (IMMEDIATE)

```elixir
# In apps/prismatic_cer/lib/prismatic_cer/vetting.ex
def vet_supplier(ico, opts \\ []) do
  # Add overall timeout
  task = Task.async(fn ->
    do_vet_supplier(ico, opts)
  end)

  case Task.yield(task, 30_000) || Task.shutdown(task) do
    {:ok, result} -> result
    nil ->
      Logger.error("Vetting timeout for ICO #{ico}")
      {:error, :timeout}
  end
end
```

### 2. Add Circuit Breaker for External APIs

```elixir
# In beneficial_ownership.ex
defp query_source_with_circuit_breaker(source, ico, timeout) do
  case CircuitBreaker.call(source, fn ->
    query_source(source, ico, timeout)
  end) do
    {:ok, result} -> {:ok, result}
    {:error, :circuit_open} -> {:error, :service_unavailable}
    error -> error
  end
end
```

### 3. Implement Graceful Degradation

```elixir
# Allow vetting to proceed with partial data
defp gather_vetting_data(ico, company_info, :comprehensive) do
  sources = [:ares, :commercial_register, :justice, :isir, :ebr, :tax_authority]

  results = sources
    |> Task.async_stream(&fetch_source(&1, ico),
         timeout: 5_000,
         on_timeout: :kill_task)
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, :timeout} -> {:error, :timeout}
    end)
    |> Enum.reject(&match?({:error, _}, &1))

  # Continue with available data
  if length(results) >= 2 do
    {:ok, merge_results(results)}
  else
    {:error, :insufficient_data}
  end
end
```

### 4. Add Production Monitoring

```elixir
# Add telemetry for each source
defp fetch_source(source, ico) do
  start_time = System.monotonic_time(:millisecond)

  result = try do
    apply(source_module(source), :fetch, [ico])
  rescue
    e -> {:error, e}
  end

  duration = System.monotonic_time(:millisecond) - start_time

  :telemetry.execute(
    [:prismatic_cer, :vetting, :source],
    %{duration: duration},
    %{source: source, ico: ico, success: match?({:ok, _}, result)}
  )

  result
end
```

## Testing Plan

### 1. Local Testing
```bash
# Test with timeout protection
iex> PrismaticCer.vet_supplier("28433203", depth: :standard, timeout: 5_000)

# Test comprehensive with limited sources
iex> PrismaticCer.vet_supplier("28433203",
      depth: :comprehensive,
      sources: [:ares, :commercial_register])
```

### 2. Production Hotfix Deployment

```elixir
# 1. Add timeout wrapper to vet_supplier/2
# 2. Deploy with hot code reload
mix distillery.release --upgrade

# 3. Test on production
curl -X POST https://prismatic-prod.fly.dev/api/cer/vet \
  -H "Content-Type: application/json" \
  -d '{"ico": "28433203", "depth": "comprehensive"}'
```

### 3. Monitoring Setup

```elixir
# Add CloudWatch/Datadog alerts for:
- Vetting duration > 10 seconds
- Vetting timeout errors
- External API failures
- Circuit breaker trips
```

## Prevention Measures

1. **Implement request-level timeouts** for all external API calls
2. **Add circuit breakers** for each external data source
3. **Create fallback strategies** for when sources are unavailable
4. **Add comprehensive telemetry** for production monitoring
5. **Implement caching** for successful vetting results (24-hour TTL)
6. **Add retry logic** with exponential backoff
7. **Create health check endpoint** for each external source
8. **Implement progressive enhancement** - show partial results as they arrive

## Recommended Architecture Changes

### 1. Async Job Processing
Move comprehensive vetting to background job:
```elixir
def vet_supplier_async(ico, opts) do
  job = %VettingJob{ico: ico, opts: opts}
  Oban.insert(job)
  {:ok, job.id}
end
```

### 2. WebSocket Progress Updates
Stream vetting progress to UI:
```elixir
Phoenix.PubSub.broadcast("cer:vetting:#{ico}",
  "progress",
  %{stage: "commercial_register", progress: 33})
```

### 3. Source Priority Queue
Query most reliable sources first:
```elixir
@source_priority [:ares, :commercial_register, :justice, :isir, :ebr, :tax_authority]
```

## Action Items

- [ ] **IMMEDIATE**: Add timeout protection to vet_supplier/2
- [ ] **HIGH**: Implement circuit breakers for external APIs
- [ ] **HIGH**: Add telemetry and monitoring
- [ ] **MEDIUM**: Move to async job processing for comprehensive vetting
- [ ] **MEDIUM**: Add WebSocket progress updates
- [ ] **LOW**: Implement caching layer for vetting results

## Contact

For immediate assistance:
- Backend Team: CER Module Owner
- DevOps: Production Support
- External APIs: Registry Integration Team

---

**Resolution Status**: IN PROGRESS
**Next Update**: Within 2 hours

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
