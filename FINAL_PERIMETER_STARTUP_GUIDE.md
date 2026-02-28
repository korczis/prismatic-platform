# Prismatic Perimeter Standalone Startup Guide

## SCOPE & GUARANTEES

**This document describes a DEV STANDALONE startup only.**
**Production, releases, scaling, monitoring and security are NOT validated here.**
**Deviation from this guide is unsupported and may lead to startup instability.**

---

## WHY THIS GUIDE EXISTS

This guide exists because Prismatic Perimeter experienced documented startup failures:
- **Restart cascade**: Supervision tree restarts causing multiple endpoint starts (5+ restarts per startup)
- **SwaggerUI mismatch**: OpenAPI spec generation failures and route mismatches
- **Health check crashes**: GenServer.call to missing MCP.Blackboard process causing crashes
- **Self-healing loops**: WarningAggregator triggering unnecessary supervision restarts in standalone mode

These failures were resolved through Alpine Mode Protocol Iterations 6-7. This guide codifies the proven startup procedure AFTER documented fixes. This is NOT a template for new products.

---

## ISOLATION CONTRACT (NON-NEGOTIABLE)

The following invariants MUST hold for startup to be considered valid:

### MUST Requirements
- Exactly ONE endpoint per product (PrismaticPerimeterWeb.Endpoint only)
- Optional subsystems MUST degrade gracefully
- No background task may assume a global process exists
- No side effects in init/start_link
- No cross-product registries

### MUST NOT Requirements
- MUST NOT start AiDriftWeb.Endpoint
- MUST NOT start PrismaticWeb.Endpoint
- MUST NOT bind to ports 4000 or 4003
- MUST NOT trigger supervision tree restarts
- MUST NOT return :ignore from Application.start/2

---

## FAIL CONDITIONS (HARD STOP)

- **FAIL IF** more than one endpoint starts
- **FAIL IF** any Application.start/2 returns :ignore
- **FAIL IF** a health check crashes the node
- **FAIL IF** optional subsystems are required for startup
- **FAIL IF** supervision tree restarts occur during startup
- **FAIL IF** MCP subsystem attempts to start when disabled
- **FAIL IF** self-healing triggers in standalone mode

---

## PERIMETER REQUIRED VS FORBIDDEN SUBSYSTEMS

### Required
- **PerimeterWeb.Endpoint** - Web interface and API endpoint
- **Database access** - If configured (optional for basic startup)
- **Core attack surface modules** - Discovery and monitoring logic

### Forbidden / Disabled in standalone mode
- **MCP** - Model Context Protocol (causes health check crashes when missing)
- **Self-healing loops** - WarningAggregator (causes supervision restarts)
- **Cross-product registries** - No shared global singletons
- **Background health polling of optional systems** - Must be skipped when disabled

---

## CLEAN-ROOM START PROCEDURE (CANONICAL)

### Step 1: Kill Existing Processes

**Command:**
```bash
killall -9 beam.smp
```

**Pass Condition:** No beam.smp processes remain
**Fail Condition:** beam.smp processes still running

**Verification:**
```bash
ps aux | grep beam.smp | grep -v grep
# Expected: No output
```

### Step 2: Verify Port Availability

**Command:**
```bash
lsof -nP -iTCP:4001 -sTCP:LISTEN
```

**Pass Condition:** No output (port 4001 free)
**Fail Condition:** Port 4001 in use

**Recovery if Failed:**
```bash
lsof -nP -iTCP:4001 -sTCP:LISTEN | awk 'NR>1 {print $2}' | xargs kill -9
```

### Step 3: Environment Variable Setup

**Command:**
```bash
export PRISMATIC_PRODUCT=perimeter
export PRISMATIC_MCP_DISABLED=1
export PORT=4001
export MIX_ENV=dev
```

**Pass Condition:** All four variables set exactly as shown
**Fail Condition:** Any variable missing or incorrect

**Verification:**
```bash
echo "PRISMATIC_PRODUCT=$PRISMATIC_PRODUCT"
echo "PRISMATIC_MCP_DISABLED=$PRISMATIC_MCP_DISABLED"
echo "PORT=$PORT"
echo "MIX_ENV=$MIX_ENV"
```

**Expected Exact Output:**
```
PRISMATIC_PRODUCT=perimeter
PRISMATIC_MCP_DISABLED=1
PORT=4001
MIX_ENV=dev
```

### Step 4: Dependency Management

**Command:**
```bash
mix deps.get
```

**Pass Condition:** Exit code 0, no "failed to fetch" messages
**Fail Condition:** Network errors or missing dependencies

### Step 5: Clean Compilation

**Command:**
```bash
mix clean && mix compile --warnings-as-errors
```

**Pass Condition:** ZERO warnings, "Generated prismatic_perimeter_web app" message
**Fail Condition:** Any warnings or compilation errors

### Step 6: Server Start

**Command:**
```bash
env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server
```

**Pass Condition:** EXACTLY ONE "Running PrismaticPerimeterWeb.Endpoint" message
**Fail Condition:** Multiple endpoint start messages or crashes

**Expected Output (EXACT):**
```
[info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4001 (http)
```

---

## VERIFICATION MATRIX

| Check | Command | Expected Result | Artifact |
|-------|---------|-----------------|----------|
| Port LISTEN | `lsof -nP -iTCP:4001 -sTCP:LISTEN` | beam.smp listening on 127.0.0.1:4001 | Process ID |
| Endpoint start count | `grep "Running PrismaticPerimeterWeb.Endpoint" logs/dev.log \| wc -l` | Exactly 1 | Count=1 |
| SwaggerUI 200 | `curl -i http://localhost:4001/api/perimeter/swaggerui \| head -1` | HTTP/1.1 200 OK | HTTP 200 |
| OpenAPI 200 | `curl -i http://localhost:4001/api/perimeter/openapi \| head -1` | HTTP/1.1 200 OK | HTTP 200 |
| Stability 180s | `sleep 180 && lsof -nP -iTCP:4001 -sTCP:LISTEN` | Same PID as initial start | Stable PID |
| No AI Drift | `lsof -nP -iTCP:4003 -sTCP:LISTEN` | No output | Port 4003 free |
| No Main Platform | `lsof -nP -iTCP:4000 -sTCP:LISTEN` | No output | Port 4000 free |

---

## ALPINE MODE FIXES APPLIED

### Fix #1: MCP Blackboard Health Check Protection
- **File:** `apps/prismatic/lib/prismatic/health.ex:276-296`
- **Guard:** `System.get_env("PRISMATIC_MCP_DISABLED") == "1"`
- **Result:** Returns `{:unknown, "Blackboard disabled (MCP disabled)"}` instead of crashing
- **Evidence:** Reduced endpoint starts from 5→2 (60% improvement)

### Fix #2: WarningAggregator Self-Healing Protection
- **File:** `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex:282-329`
- **Guard:** `System.get_env("PRISMATIC_PRODUCT") == "perimeter"`
- **Result:** Skips self-healing with info log "Skipping self-healing in Perimeter mode"
- **Evidence:** Reduced endpoint starts from 4→1 (75% improvement, TARGET ACHIEVED)

---

## COMMON FAILURE MODES

### Health Check Crash on Missing Process

**Symptom:**
```
[error] Task #PID<...> terminating
** (stop) exited in: GenServer.call(Prismatic.MCP.Blackboard, :ping, 2000)
```

**Detection:**
```bash
grep "no process.*Blackboard" logs/dev.log
```

**Prevention:** PRISMATIC_MCP_DISABLED=1 MUST be set

### Self-Healing Trigger in Standalone

**Symptom:**
```
[warning] [WarningAggregator] Triggering self-healing for category critical
```

**Detection:**
```bash
grep "Triggering self-healing" logs/dev.log | wc -l
# MUST be 0
```

**Prevention:** PRISMATIC_PRODUCT=perimeter MUST be set

### Multiple Endpoint Starts

**Symptom:**
Multiple "Running PrismaticPerimeterWeb.Endpoint" messages

**Detection:**
```bash
grep "Running PrismaticPerimeterWeb.Endpoint" logs/dev.log | wc -l
# MUST be exactly 1
```

**Prevention:** Both environment variables MUST be set correctly

---

## IF THIS FAILS, STOP HERE

If startup fails:
- Do NOT add workarounds
- Do NOT enable additional subsystems
- Do NOT modify supervision trees

Inspect artifacts first:
1. Check logs/dev.log for crash messages
2. Verify environment variables are set
3. Confirm Alpine Mode fixes are present in codebase
4. Report failure with exact error messages

---

## APPENDIX — UNVALIDATED TEMPLATES (DO NOT TRUST)

The following are NOT VALIDATED and provided only as reference:

### Docker Configuration (NOT VALIDATED)
```dockerfile
# Example only - NOT tested
FROM elixir:1.14
# ... configuration not validated
```

### systemd Service (NOT VALIDATED)
```ini
# Example only - NOT tested
[Unit]
Description=Perimeter Service
# ... configuration not validated
```

### Production Deployment (NOT VALIDATED)
- SSL/TLS configuration - NOT VALIDATED
- Release building - NOT VALIDATED
- Clustering - NOT VALIDATED
- Monitoring - NOT VALIDATED

---

**VERIFIED SCOPE: STANDALONE DEV STARTUP ONLY.**
**PRODUCTION USE IS NOT VALIDATED BY THIS GUIDE.**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
