# Product Isolation Blueprint - OTP Umbrella Architecture

**Version:** 1.0.0 (Post-Alpine Mode Stabilization)
**Authority:** Supreme Command Architecture Decision
**Scope:** All umbrella applications requiring standalone deployment
**Evidence-Based:** Derived from Alpine Mode iterations 6-7 successful isolation
**Generated:** 2026-02-01

---

## Overview

This blueprint provides authoritative guidance for implementing product isolation in the Prismatic Platform OTP umbrella repository. It prevents the endpoint restart cascades, supervision tree conflicts, and health check failures encountered during Perimeter isolation.

**Mission:** Enable any umbrella application to run standalone without interference from other applications, while maintaining full functionality and stability.

---

## Definitions

### Product Isolation (OTP Umbrella Context)

**Definition:** The ability to start a single product/application within an OTP umbrella while ensuring:
1. Only the target application's processes start
2. Exactly one authoritative endpoint binds to the designated port
3. Optional/disabled subsystems fail gracefully without crashing the node
4. All required dependencies start automatically
5. No resource conflicts between applications

**Key Principle:** Each product must be deployable independently while sharing the same codebase and dependencies.

### Why `:ignore` is Forbidden

**Problem with `:ignore` Pattern:**
```elixir
# ❌ FORBIDDEN PATTERN
def start(_type, _opts) do
  if disabled?() do
    :ignore  # This causes application startup to fail
  else
    # normal startup
  end
end
```

**Issues:**
- `:ignore` causes the entire application to not start
- Dependencies expecting this application will fail
- OTP supervision tree becomes inconsistent
- Other applications cannot communicate with ignored app

**Required Alternative: NoOp Supervisor Pattern:**
```elixir
# ✅ CORRECT PATTERN
def start(_type, _opts) do
  if disabled?() do
    # Start minimal supervisor with no children
    Supervisor.start_link([], strategy: :one_for_one, name: __MODULE__.Supervisor)
  else
    # Normal startup with full supervision tree
    children = [
      # ... full child specifications
    ]
    Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__.Supervisor)
  end
end
```

**Benefits:**
- Application starts successfully but does minimal work
- Dependencies can still communicate (get predictable responses)
- OTP application tree remains consistent
- Resources are not consumed by disabled functionality

---

## Central Entry Points for Isolation Enforcement

### 1. Application.start/2 Functions

**Primary Isolation Point:** Each umbrella app's `Application.start/2` function

**File Locations:**
- `apps/prismatic_web/lib/prismatic_web/application.ex`
- `apps/prismatic_perimeter_web/lib/prismatic_perimeter_web/application.ex`
- `apps/ai_drift_web/lib/ai_drift_web/application.ex`
- `apps/prismatic/lib/prismatic/application.ex` (core services)

**Pattern for Isolation:**
```elixir
defmodule MyProductWeb.Application do
  use Application

  @impl true
  def start(_type, _opts) do
    # Check if this product should run
    if product_enabled?() do
      start_full_application()
    else
      start_minimal_application()
    end
  end

  defp product_enabled?() do
    case System.get_env("PRISMATIC_PRODUCT") do
      "my_product" -> true
      nil -> true  # Default: start if no specific product set
      _ -> false   # Different product specified
    end
  end

  defp start_full_application() do
    children = [
      MyProductWeb.Endpoint,
      MyProduct.SomeProcess,
      # ... all normal children
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__.Supervisor)
  end

  defp start_minimal_application() do
    # Minimal supervisor - satisfies OTP but does nothing
    Supervisor.start_link([], strategy: :one_for_one, name: __MODULE__.Supervisor)
  end
end
```

### 2. Phoenix Endpoint Configuration

**Critical:** Each product must have exactly one endpoint that binds to its designated port

**File Locations:**
- `apps/prismatic_web/lib/prismatic_web/endpoint.ex`
- `apps/prismatic_perimeter_web/lib/perimeter_web/endpoint.ex`
- `apps/ai_drift_web/lib/ai_drift_web/endpoint.ex`

**Isolation Pattern:**
```elixir
# config/runtime.exs or config/dev.exs
port_config = case System.get_env("PRISMATIC_PRODUCT") do
  "perimeter" -> [port: 4001]
  "ai_drift" -> [port: 4002]
  "web" -> [port: 4000]
  _ -> [port: 4000]  # default
end

config :my_product_web, MyProductWeb.Endpoint, port_config
```

### 3. Health Check Systems

**Critical:** Health checks must respect product isolation and not crash when optional systems disabled

**File Locations:**
- `apps/prismatic/lib/prismatic/health.ex`
- `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex`

**Safe Health Check Pattern:**
```elixir
defp check_optional_component(_timeout) do
  # Check if component should be available in current product mode
  if component_enabled_in_current_product?() do
    # Normal health check logic
    try do
      OptionalComponent.health_check()
    rescue
      _ -> {:error, "Component unhealthy"}
    end
  else
    # Graceful degradation - component disabled in this product mode
    {:unknown, "Component disabled in #{current_product()} mode"}
  end
end

defp component_enabled_in_current_product?() do
  case {current_product(), component_name()} do
    {"perimeter", :mcp_blackboard} -> false  # MCP disabled in Perimeter
    {"ai_drift", :osint_sources} -> false    # OSINT disabled in AI Drift
    _ -> true  # Enabled by default
  end
end
```

### 4. Self-Healing and Automation Systems

**Critical:** Automated systems must be product-aware to prevent inappropriate interventions

**Pattern for Self-Healing:**
```elixir
defp should_trigger_self_healing?(category, current_product) do
  case {category, current_product} do
    # Critical errors should not trigger restarts in standalone modes
    {:critical, "perimeter"} -> false
    {:critical, "ai_drift"} -> false

    # Performance issues OK to auto-heal in any mode
    {:performance, _} -> true

    # Default: heal if in full platform mode
    {_, nil} -> true  # Full platform
    {_, "web"} -> true  # Full web mode

    # Conservative: don't heal in standalone product modes
    _ -> false
  end
end
```

---

## Required Invariants (Must Always Hold)

### 1. Single Authoritative Endpoint per Product

**Invariant:** Exactly one Phoenix endpoint must bind to the designated port for each product.

**Verification Command:**
```bash
# Count endpoint starts in logs
grep "Running.*Endpoint" logs/dev.log | grep -c "with cowboy"
# Expected result: 1
```

**Evidence Location:** `tmp/alpine_iter7/endpoint_starts_count_after.txt`

**Violation Symptoms:**
- Multiple "Running XYZWeb.Endpoint" messages in logs
- Port binding conflicts ("address already in use" errors)
- Supervision tree restart loops

### 2. No Duplicate Singleton Startup

**Invariant:** System-wide singletons (ChromicPDF, named ETS tables, global processes) must start exactly once.

**Common Singletons to Monitor:**
- ChromicPDF processes
- Global ETS tables (`:named_table` option)
- Registry processes with fixed names
- Database connection pools

**Verification Commands:**
```bash
# Check for duplicate ChromicPDF processes
ps aux | grep -c chromedriver

# Check for duplicate named ETS tables
:ets.all() |> Enum.filter(&(:ets.info(&1, :name) != :undefined)) |> length()
```

**Prevention Pattern:**
```elixir
defmodule SingletonManager do
  def start_chrome_pdf() do
    case Process.whereis(ChromicPDF) do
      nil -> ChromicPDF.start_link()  # Start if not running
      _pid -> :already_started       # Skip if already started
    end
  end
end
```

### 3. Graceful Degradation for Optional Subsystems

**Invariant:** Disabled subsystems must not terminate the node or prevent startup.

**Required Behavior:**
- Return `:unknown` or `:disabled` status instead of crashing
- Log informational messages, not errors
- Continue serving other functionality

**Example from Alpine Mode Fix:**
```elixir
# Before: Would crash entire health check system
def check_blackboard(_timeout) do
  Prismatic.Blackboard.ping()  # Crashes if disabled
end

# After: Graceful degradation
def check_blackboard(_timeout) do
  if System.get_env("PRISMATIC_MCP_DISABLED") == "1" do
    {:unknown, "Blackboard disabled (MCP disabled)"}
  else
    Prismatic.Blackboard.ping()
  end
end
```

### 4. Environment Variable Consistency

**Invariant:** Product isolation decisions must be based on consistent, documented environment variables.

**Required Environment Variables:**
```bash
# Primary product selector
export PRISMATIC_PRODUCT="perimeter"  # or "ai_drift", "web", etc.

# Subsystem toggles
export PRISMATIC_MCP_DISABLED="1"     # Disable MCP subsystem
export PRISMATIC_OSINT_DISABLED="1"   # Disable OSINT subsystem (if applicable)

# Port assignment
export PORT="4001"                    # Product-specific port
```

**Validation Command:**
```bash
# Verify required environment variables
env | grep PRISMATIC | sort
```

---

## Evidence-Based Verification Commands

### 1. Application Start Verification

**Command:**
```bash
# Check which applications are actually running
iex -e ":application.which_applications() |> Enum.map(&elem(&1, 0)) |> Enum.sort() |> IO.inspect()"
```

**Expected Output (Perimeter Mode):**
```elixir
[:crypto, :inets, :kernel, :logger, :prismatic_perimeter_web, :public_key, :ssl, :stdlib]
```

**Analysis:** Should see target product application but NOT other product applications (e.g., no `:prismatic_web` or `:ai_drift_web`)

### 2. Port Listening Verification

**Command:**
```bash
# Check what process is listening on expected port
lsof -nP -iTCP:4001 -sTCP:LISTEN | grep beam
```

**Expected Output:**
```
beam.smp 67780 user 93u IPv4 0x123... TCP 127.0.0.1:4001 (LISTEN)
```

**Analysis:**
- Exactly one beam process listening
- Correct port number
- Correct interface (127.0.0.1 for local, 0.0.0.0 for external)

**Violation Detection:**
```bash
# Multiple processes on same port (should return empty)
lsof -nP -iTCP:4001 | grep -c LISTEN | awk '{if($1>1) print "VIOLATION: Multiple listeners"}'
```

### 3. Endpoint Start Count Verification

**Command:**
```bash
# Count endpoint starts since server start
grep "Running.*Endpoint.*with cowboy" logs/dev.log | wc -l
```

**Expected Result:** `1`

**Evidence File Pattern:** `tmp/alpine_iter7/endpoint_starts_count_after.txt`

**Alpine Mode Success Evidence:**
```bash
$ cat tmp/alpine_iter7/endpoint_starts_count_after.txt
1
```

**Violation Detection:**
```bash
# Alert if more than 1 endpoint start
count=$(grep -c "Running.*Endpoint" logs/dev.log)
if [ $count -gt 1 ]; then
  echo "VIOLATION: $count endpoint starts detected (expected: 1)"
  grep "Running.*Endpoint" logs/dev.log
fi
```

### 4. HTTP Endpoint Functionality Verification

**Commands:**
```bash
# Test primary application endpoints
curl -i http://localhost:4001/api/perimeter/swaggerui | head -1
curl -i http://localhost:4001/api/perimeter/openapi | head -1
```

**Expected Results:**
```
HTTP/1.1 200 OK
HTTP/1.1 200 OK
```

**Evidence File Pattern:**
- `tmp/alpine_iter7/curl_swaggerui_after.txt`
- `tmp/alpine_iter7/curl_openapi_after.txt`

**Cross-Product Isolation Verification:**
```bash
# These should fail (404) when running Perimeter only
curl -i http://localhost:4000/api/web/dashboard | head -1     # Should fail
curl -i http://localhost:4002/api/ai_drift/status | head -1   # Should fail
```

### 5. Process Health and Stability Verification

**Commands:**
```bash
# Verify main process alive after 3 minutes
sleep 180 && ps aux | grep beam | grep -v grep
```

**Expected:** Single beam.smp process running

**Evidence File Pattern:** `tmp/alpine_iter7/alive_T180_after.txt`

**Memory Stability Check:**
```bash
# Monitor memory usage over time (should be stable)
for i in {1..6}; do
  ps -o pid,vsz,rss,comm -p $(pgrep beam.smp)
  sleep 30
done
```

---

## Common Failure Patterns (From Perimeter Experience)

### 1. Route Mismatch (swagger vs swaggerui)

**Symptom:** 404 errors when accessing Swagger documentation
```bash
$ curl http://localhost:4001/api/perimeter/swagger
404 Not Found
```

**How to Prove:**
```bash
# Check actual routes
mix phx.routes | grep -i swagger
```

**Evidence:** `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex`

**Root Cause:** Route defined as `swaggerui` but accessed as `swagger`

**Minimal Fix:**
```diff
# router.ex
- get "/swagger", SwaggerUIController, :index
+ get "/swaggerui", SwaggerUIController, :index
```

### 2. Health Checks Calling Missing Processes

**Symptom:** Task crashes with "no process" errors
```
[error] Task #PID<...> terminating
** (EXIT) no process: the process is not alive
    (elixir) lib/gen_server.ex:1135: GenServer.call/3
    lib/prismatic/health.ex:276: Prismatic.Health.check_blackboard/1
```

**How to Prove:**
```bash
# Search for health check crashes
grep -n "no process.*health" logs/dev.log
```

**Evidence:** `tmp/alpine_iter6/run_baseline.log` lines 1103, 1254

**Root Cause:** Health check attempts to call disabled MCP Blackboard process

**Minimal Fix:**
```diff
defp check_blackboard(_timeout) do
+ if System.get_env("PRISMATIC_MCP_DISABLED") == "1" do
+   {:unknown, "Blackboard disabled (MCP disabled)"}
+ else
    # existing health check logic
+ end
end
```

### 3. Build Lock Contention / Parallel Mix Processes

**Symptom:** Build failures with "compilation failed" or lock timeouts
```
** (Mix) Could not compile dependency :my_dep, compilation failed
```

**How to Prove:**
```bash
# Check for multiple mix processes
ps aux | grep -c "mix compile"
```

**Root Cause:** Multiple mix processes trying to compile same dependencies

**Minimal Fix:**
```bash
# Kill all mix processes before starting
pkill -f mix || true
pkill -f beam || true

# Clean build
mix clean
mix deps.get
mix compile
```

### 4. Endpoint Start Loops / Supervisor Restarts

**Symptom:** Continuous endpoint restart messages
```
[info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4001
[info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4001
[info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4001
```

**How to Prove:**
```bash
# Count endpoint starts (should be 1)
grep -c "Running.*Endpoint" logs/dev.log
```

**Evidence:** `tmp/alpine_iter7/run_baseline.log` - 4 endpoint starts before fix

**Root Cause:** Self-healing system triggering supervision restarts

**Minimal Fix:**
```diff
defp trigger_self_healing(category, reason, context_warnings) do
+ if System.get_env("PRISMATIC_PRODUCT") == "perimeter" do
+   Logger.info("[WarningAggregator] Skipping self-healing in Perimeter mode...")
+   :skipped
+ else
    # existing self-healing logic
+ end
end
```

---

## Product-Specific Implementation Patterns

### For Perimeter Application

**Environment Setup:**
```bash
export PRISMATIC_PRODUCT=perimeter
export PRISMATIC_MCP_DISABLED=1
export PORT=4001
export MIX_ENV=dev
```

**Key Isolation Points:**
- `apps/prismatic_perimeter_web/lib/prismatic_perimeter_web/application.ex`
- `apps/prismatic/lib/prismatic/health.ex` (MCP health checks)
- `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex` (self-healing)

### For AI Drift Application

**Environment Setup:**
```bash
export PRISMATIC_PRODUCT=ai_drift
export PRISMATIC_MCP_DISABLED=1      # Usually disabled in standalone mode
export PRISMATIC_OSINT_DISABLED=1    # May not need OSINT sources
export PORT=4002
export MIX_ENV=dev
```

**Expected Isolation Points:**
- `apps/ai_drift_web/lib/ai_drift_web/application.ex`
- `apps/ai_drift/lib/ai_drift/application.ex`
- Health checks for OSINT sources (similar to MCP pattern)

### For Full Web Platform

**Environment Setup:**
```bash
export PRISMATIC_PRODUCT=web
# No subsystem disabling - full platform mode
export PORT=4000
export MIX_ENV=dev
```

**Behavior:** All applications and subsystems should start normally

---

## Testing and Validation Protocol

### Pre-Deployment Checklist

1. **Environment Variable Test:**
   ```bash
   env | grep PRISMATIC | wc -l  # Should be ≥2 (PRODUCT + any disabled systems)
   ```

2. **Clean Build Test:**
   ```bash
   mix clean && mix compile 2>&1 | grep -i warning | wc -l  # Should be 0
   ```

3. **Single Endpoint Test:**
   ```bash
   mix phx.server 2>&1 | grep -c "Running.*Endpoint"  # Should be 1 after 30s
   ```

4. **HTTP Functionality Test:**
   ```bash
   curl -s http://localhost:$PORT/health | jq '.status'  # Should be "ok" or similar
   ```

5. **Stability Test:**
   ```bash
   # Start server, wait 3 minutes, check still alive
   timeout 180 mix phx.server && ps aux | grep -c beam  # Should be 1
   ```

### Continuous Integration Integration

**Pipeline Steps:**
```yaml
test_product_isolation:
  script:
    - export PRISMATIC_PRODUCT=perimeter
    - export PRISMATIC_MCP_DISABLED=1
    - mix deps.get
    - mix compile --warnings-as-errors
    - mix test
    - timeout 180s mix phx.server &
    - sleep 30
    - test $(grep -c "Running.*Endpoint" logs/dev.log) -eq 1
    - curl -f http://localhost:4001/api/perimeter/swaggerui
    - pkill -f mix
```

---

## Emergency Recovery Procedures

### If Multiple Endpoints Start

1. **Immediate Action:**
   ```bash
   pkill -f mix || true
   pkill -f beam || true
   ```

2. **Diagnosis:**
   ```bash
   grep "Running.*Endpoint" logs/dev.log | nl
   ```

3. **Fix:**
   - Check environment variables
   - Verify application start logic
   - Check for supervision restart loops

### If Health Checks Crash Node

1. **Immediate Action:**
   ```bash
   export PRISMATIC_MCP_DISABLED=1  # Or other subsystem disable
   ```

2. **Diagnosis:**
   ```bash
   grep "no process" logs/dev.log | head -5
   ```

3. **Fix:**
   - Add environment guards to health check functions
   - Return `:unknown` status instead of crashing

### If Port Conflicts Occur

1. **Immediate Action:**
   ```bash
   export PORT=4002  # Use different port
   lsof -ti :4001 | xargs kill -9  # Kill process using original port
   ```

2. **Diagnosis:**
   ```bash
   lsof -nP -iTCP:4001
   ```

3. **Fix:**
   - Ensure port configuration matches product mode
   - Check for hardcoded port numbers in config

---

## Related Documentation

- **Alpine Mode Evidence:** `tmp/alpine_iter6/` and `tmp/alpine_iter7/` directories
- **Specific Fixes:** `apps/prismatic_perimeter_web/docs/ALL_FIXES_CHANGELOG.md`
- **Startup Guides:** `apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md`
- **Implementation Examples:** `apps/prismatic_perimeter_web/docs/FINAL_FIXES_REPORT.md`

---

*Authority: Supreme Command Architecture Decision*
*Evidence Base: Alpine Mode Iterations 6-7 Successful Isolation*
*Status: Production Validated*
*Generated: 2026-02-01*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
