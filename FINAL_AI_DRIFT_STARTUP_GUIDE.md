# AI Drift Standalone Startup Guide

## SCOPE & GUARANTEES

**This document describes a DEV STANDALONE startup only.**
**Production, releases, scaling, monitoring and security are NOT validated here.**
**Deviation from this guide is unsupported and may lead to startup instability.**

---

## AI DRIFT ISOLATION-FIRST STARTUP (EMPTY BY DEFAULT)

**AI Drift MUST NOT copy Perimeter startup logic.**
**AI Drift starts from a minimal, empty product profile.**

This guide exists to prevent AI Drift from inheriting Perimeter's complexity. AI Drift begins with the absolute minimum viable startup surface and adds functionality ONLY when explicitly justified and tested.

---

## ISOLATION CONTRACT (NON-NEGOTIABLE)

The following invariants MUST hold for startup to be considered valid:

### MUST Requirements
- Exactly ONE endpoint per product (AiDriftWeb.Endpoint only)
- Optional subsystems MUST degrade gracefully
- No background task may assume a global process exists
- No side effects in init/start_link
- No cross-product registries

### MUST NOT Requirements
- MUST NOT start PrismaticPerimeterWeb.Endpoint
- MUST NOT start PrismaticWeb.Endpoint
- MUST NOT bind to ports 4000 or 4001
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

## FORBIDDEN BY DEFAULT

The following subsystems are FORBIDDEN until explicitly justified:

- **MCP** - Model Context Protocol subsystem
- **Self-healing** - Automatic healing and recovery systems
- **Background health tasks** - Continuous health monitoring
- **Cross-product registries** - Shared global singletons
- **Shared global singletons** - Any globally registered process
- **Any feature not explicitly justified** - Start minimal, add only when needed

### Specifically Forbidden Perimeter Patterns
- External attack surface monitoring
- Security rating calculations
- Compliance framework integrations
- OSINT source adapters (unless explicitly needed for AI drift detection)
- Network discovery capabilities
- CVE inference systems

---

## MINIMAL ACCEPTABLE STARTUP SURFACE

The following concrete invariants define the minimal startup:

- **Exactly one endpoint process** - AiDriftWeb.Endpoint only
- **Exactly one listening port** - Port 4003 only
- **Zero background workers unless explicitly listed** - None by default
- **No health checks calling optional systems** - Health checks MUST NOT crash

### Required Subsystems (MINIMAL SET)
- `ai_drift` - Core drift detection engine
- `ai_drift_web` - Web interface and API
- `prismatic_storage_core` - Basic storage abstractions

### Explicitly Allowed Background Workers
- NONE (add only when justified with test evidence)

---

## STEP-BY-STEP CANONICAL START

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
lsof -nP -iTCP:4003 -sTCP:LISTEN
```

**Pass Condition:** No output (port 4003 free)
**Fail Condition:** Port 4003 in use

**Recovery if Failed:**
```bash
lsof -nP -iTCP:4003 -sTCP:LISTEN | awk 'NR>1 {print $2}' | xargs kill -9
```

### Step 3: Environment Variable Setup

**Command:**
```bash
export PRISMATIC_PRODUCT=ai_drift
export PRISMATIC_MCP_DISABLED=1
export PORT=4003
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
PRISMATIC_PRODUCT=ai_drift
PRISMATIC_MCP_DISABLED=1
PORT=4003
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

**Pass Condition:** ZERO warnings, "Generated ai_drift_web app" message
**Fail Condition:** Any warnings or compilation errors

### Step 6: Server Start

**Command:**
```bash
env PRISMATIC_PRODUCT=ai_drift PRISMATIC_MCP_DISABLED=1 PORT=4003 MIX_ENV=dev mix phx.server
```

**Pass Condition:** EXACTLY ONE "Running AiDriftWeb.Endpoint" message
**Fail Condition:** Multiple endpoint start messages or crashes

**Expected Output (EXACT):**
```
[info] Running AiDriftWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4003 (http)
```

---

## VERIFICATION MATRIX

| Check | Command | Expected Result | Artifact |
|-------|---------|-----------------|----------|
| Port LISTEN | `lsof -nP -iTCP:4003 -sTCP:LISTEN` | beam.smp listening on 127.0.0.1:4003 | Process ID |
| Endpoint start count | `grep "Running AiDriftWeb.Endpoint" logs/dev.log \| wc -l` | Exactly 1 | Count=1 |
| Health 200 | `curl -i http://localhost:4003/health \| head -1` | HTTP/1.1 200 OK | HTTP 200 |
| API Docs 200 | `curl -i http://localhost:4003/api/drift/docs \| head -1` | HTTP/1.1 200 OK | HTTP 200 |
| OpenAPI 200 | `curl -i http://localhost:4003/api/drift/openapi \| head -1` | HTTP/1.1 200 OK | HTTP 200 |
| Stability 180s | `sleep 180 && lsof -nP -iTCP:4003 -sTCP:LISTEN` | Same PID as initial start | Stable PID |
| No Perimeter | `lsof -nP -iTCP:4001 -sTCP:LISTEN` | No output | Port 4001 free |
| No Main Platform | `lsof -nP -iTCP:4000 -sTCP:LISTEN` | No output | Port 4000 free |

---

## WHY THIS GUIDE EXISTS

AI Drift inherits fixes from Perimeter's Alpine Mode Protocol but MUST NOT inherit Perimeter's complexity:

### Inherited Fixes (VERIFIED)
- **MCP Blackboard Protection**: Environment check prevents health check crashes
- **Self-Healing Protection**: Product mode check prevents supervision restarts

### NOT Inherited (FORBIDDEN BY DEFAULT)
- Attack surface monitoring complexity
- Security rating calculations
- Compliance framework integrations
- OSINT adapter dependencies
- Network discovery subsystems

AI Drift starts MINIMAL and adds ONLY what is justified by test evidence.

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

**Prevention:** PRISMATIC_PRODUCT=ai_drift MUST be set

### Multiple Endpoint Starts

**Symptom:**
Multiple "Running AiDriftWeb.Endpoint" messages

**Detection:**
```bash
grep "Running AiDriftWeb.Endpoint" logs/dev.log | wc -l
# MUST be exactly 1
```

**Prevention:** Both environment variables MUST be set correctly

### Perimeter Contamination

**Symptom:**
Perimeter-specific routes or features appearing in AI Drift

**Detection:**
```bash
curl -s http://localhost:4001/api/perimeter/swaggerui | grep -q "html" && echo "ISOLATION BREACH: Perimeter running"
# MUST output nothing
```

**Prevention:** PRISMATIC_PRODUCT=ai_drift enforces isolation

---

## IF THIS FAILS, STOP HERE

If startup fails:
- Do NOT add workarounds
- Do NOT enable subsystems
- Inspect artifacts first

Required inspection steps:
1. Check logs/dev.log for crash messages
2. Verify environment variables are set
3. Confirm inherited fixes are present in codebase
4. Report failure with exact error messages

Do NOT attempt to:
- Copy Perimeter's configuration
- Enable optional subsystems
- Add background workers
- Modify supervision trees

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
Description=AI Drift Service
# ... configuration not validated
```

### Production Deployment (NOT VALIDATED)
- SSL/TLS configuration - NOT VALIDATED
- Release building - NOT VALIDATED
- Clustering - NOT VALIDATED
- Monitoring - NOT VALIDATED
- Security hardening - NOT VALIDATED

---

**VERIFIED SCOPE: STANDALONE DEV STARTUP ONLY.**
**PRODUCTION USE IS NOT VALIDATED BY THIS GUIDE.**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
