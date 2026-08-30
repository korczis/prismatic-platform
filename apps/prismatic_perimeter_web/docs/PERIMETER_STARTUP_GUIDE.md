# Prismatic Perimeter Standalone Startup Guide

**Scope:** DEV-ONLY standalone Perimeter Web server startup
**Validation:** ≥180s stability, single endpoint start, HTTP 200 responses
**Evidence Base:** Alpine Mode Protocol Iterations 6-7 (fixes applied and validated)
**Authority:** Audit-grade isolation-first documentation
**Generated:** 2026-02-01

---

## CANONICAL EXECUTION CONTRACT (LOCKED)

**ENFORCEMENT LEVEL**: MANDATORY | NO DEVIATION | NO BYPASS

This guide represents the **ONLY SUPPORTED METHOD** for starting Prismatic Perimeter in standalone mode.

### Contract Requirements

| Requirement | Value | Status | Consequence of Deviation |
|-------------|-------|--------|--------------------------|
| **Product Mode** | `PRISMATIC_PRODUCT=perimeter` | NON-NEGOTIABLE | Undefined behavior, Phase 2 tests invalid |
| **MCP State** | `PRISMATIC_MCP_DISABLED=1` | NON-NEGOTIABLE | GenServer crashes, restart cascades |
| **Port Binding** | `PORT=4001` | REQUIRED | Port conflicts, wrong endpoints |
| **Mix Environment** | `MIX_ENV=dev` | REQUIRED | Production configs not validated |

### Validation Scope

**This Contract Guarantees:**
- Phase 2 STRICT discovery testing capability
- Swagger-based API verification
- Local MVP validation
- Frontend integration readiness

**Deviating from this Contract:**
- Invalidates ALL Phase 2 testing
- Creates unsupported runtime configurations
- Voids platform warranty for test results
- Results in undefined/unrecoverable behavior

---
IMPORTANT — NOT A TEMPLATE

This guide is the RESULT of Perimeter-specific fixes and historical failures.
It MUST NOT be used as a template for starting a new product.

Any new product MUST start from a minimal, isolation-first profile as
defined in PRODUCT_ISOLATION_BLUEPRINT.md. (AI Drift, previously named here
as the worked example, has been retired; AI_DRIFT_STARTUP_GUIDE.md is kept
only as a historical record and describes an application that no longer
exists.)

Copying Perimeter startup logic into a new product is explicitly forbidden.
---

---

## SCOPE & GUARANTEES

**VERIFIED:** Standalone Perimeter Web startup in development environment
**NOT VALIDATED:** Production deployment, security hardening, performance optimization, high availability

**THIS GUIDE GUARANTEES:**
- Single PrismaticPerimeterWeb.Endpoint start on port 4001
- ≥180 second stability without supervision tree restarts
- HTTP 200 responses on SwaggerUI and OpenAPI endpoints
- Evidence-based procedures from Alpine Mode Iterations 6-7

**THIS GUIDE DOES NOT GUARANTEE:**
- Production readiness or security
- Performance under load
- Integration with external systems
- Data persistence or backup

---

## WHY THIS GUIDE EXISTS

Prismatic Perimeter standalone startup previously failed due to ROOT CAUSE issues that **DID NOT EXIST historically** in the codebase. These fixes are now **permanently implemented in code**:

1. **MCP Blackboard Health Check Crashes** (Alpine Mode Iteration 6)
   - **ROOT CAUSE**: GenServer.call to non-existent process causing task terminations
   - **FIXED IN CODE**: Environment variable guard in `apps/prismatic/lib/prismatic/health.ex:276`
   - **Implementation**: Returns `{:unknown, "Blackboard disabled (MCP disabled)"}` when MCP disabled
   - **Without this fix**: Phase 2 discovery testing crashes immediately

2. **Self-Healing System Triggering Restarts** (Alpine Mode Iteration 7)
   - **ROOT CAUSE**: WarningAggregator critical threshold exceeded caused supervision cascades
   - **FIXED IN CODE**: Product mode guard in `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex:282`
   - **Implementation**: Skips self-healing with info log when PRISMATIC_PRODUCT=perimeter
   - **Without this fix**: Phase 2 cannot maintain stable connections

This guide codifies the fixes that achieved exactly 1 endpoint start from previous 4-5 restarts.

### What This Guide Unblocks

With these fixes permanently in code and this canonical execution contract, you can now:

- **Execute Phase 2 STRICT Discovery** - HTTP API asset discovery with proper error handling
- **Perform Swagger-Based Verification** - Interactive API testing via SwaggerUI
- **Validate Local MVP Functionality** - All EASM features testable in isolation
- **Enable Frontend Integration** - Stable backend for LiveView dashboards
- **Run Compliance Assessment** - NIS2/ZKB framework validation

---

## FAIL CONDITIONS (HARD STOP)

**FAIL IF:**
- Multiple "Running PrismaticPerimeterWeb.Endpoint" messages in logs
- Any GenServer.call errors to Prismatic.MCP.Blackboard
- Any "Triggering self-healing" messages in Perimeter mode
- Port 4001 not listening after 30 seconds
- HTTP 500 errors on SwaggerUI or OpenAPI endpoints
- Process crashes within 180 seconds

**STOP AND INVESTIGATE IF:**
- Compilation warnings appear
- Dependencies fail to fetch
- Environment variables not set correctly
- beam.smp processes from previous runs still active

---

## 1. PURPOSE & SCOPE (STRICT)

### What This Guide Is For

This guide provides deterministic startup procedures for Prismatic Perimeter Web standalone mode in **DEVELOPMENT ENVIRONMENT ONLY**. Procedures are validated for:

- Single `PrismaticPerimeterWeb.Endpoint` start on port 4001
- ≥180 second continuous operation stability
- HTTP 200 responses on SwaggerUI and OpenAPI endpoints
- Zero supervision tree restarts (Alpine Mode target achieved)

### What This Guide Explicitly Does NOT Guarantee

- **Production deployment** - Not validated, not supported
- **Production security** - No security hardening included
- **High availability** - No clustering or failover
- **Performance optimization** - Basic dev configuration only
- **Data persistence** - Database configuration not validated
- **Integration with other products** - Isolation is enforced

### DEV-ONLY vs PROD-UNVALIDATED

**DEV-ONLY SCOPE:**
- `MIX_ENV=dev` startup procedure
- `127.0.0.1:4001` localhost binding
- Development logging and debugging enabled

**PROD-UNVALIDATED:**
- Release building: **NOT VALIDATED**
- SSL/TLS configuration: **NOT VALIDATED**
- Production scaling: **NOT VALIDATED**
- Security hardening: **NOT VALIDATED**

### Validation Scope Reference

Evidence from Alpine Mode Iterations 6-7:
- Exactly 1 endpoint start (validated via `grep "Running PrismaticPerimeterWeb.Endpoint" | wc -l`)
- Port 4001 listening (validated via `lsof -nP -iTCP:4001 -sTCP:LISTEN`)
- HTTP 200 responses (validated via `curl -i http://localhost:4001/api/perimeter/swaggerui`)
- ≥180 seconds stability (validated via process alive check and no restarts)

---

## PERIMETER REQUIRED VS FORBIDDEN SUBSYSTEMS

**REQUIRED Subsystems (Evidence-Based):**
- `prismatic_perimeter_web` - Web interface and API (PRIMARY)
- `prismatic_perimeter_core` - Attack surface management logic
- `prismatic_compliance` - NIS2/ZKB compliance frameworks
- `prismatic_osint_network` - Network discovery capabilities
- `prismatic_storage_core` - Storage abstractions

**MUST BE DISABLED (Fixed in Alpine Mode Iterations):**
- **MCP Blackboard** - Health check crashes fixed in Iteration 6
  - Location: `apps/prismatic/lib/prismatic/health.ex:276`
  - Guard: `System.get_env("PRISMATIC_MCP_DISABLED") == "1"`

- **Self-Healing System** - Triggers fixed in Iteration 7
  - Location: `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex:282`
  - Guard: `System.get_env("PRISMATIC_PRODUCT") == "perimeter"`

**MUST BE ISOLATED:**
- `ai_drift_web` - RETIRED; this application no longer exists in the umbrella
- `prismatic_web` - Main platform web interface (different product)
- `sparkline` - Analytics platform (not required for EASM)

---

## VERIFICATION MATRIX

| Command | Expected Result | Failure Indicates |
|---------|----------------|-------------------|
| `lsof -nP -iTCP:4001 -sTCP:LISTEN` | beam.smp listening on 127.0.0.1:4001 | Server not started |
| `grep "Running PrismaticPerimeterWeb.Endpoint" logs/dev.log \| wc -l` | 1 | Multiple restarts |
| `curl -i http://localhost:4001/api/perimeter/swaggerui \| head -1` | HTTP/1.1 200 OK | Route misconfiguration |
| `curl -i http://localhost:4001/api/perimeter/openapi \| head -1` | HTTP/1.1 200 OK | OpenAPI generation failed |
| `grep "no process.*Blackboard" logs/dev.log` | No matches | MCP guard not working |
| `grep "Triggering self-healing" logs/dev.log` | No matches | Self-healing guard not working |
| `ps aux \| grep beam.smp \| grep -v grep` | Single beam.smp process | Multiple instances |
| `sleep 180 && lsof -nP -iTCP:4001 -sTCP:LISTEN` | Same PID listening | Process restarted |

---

## 2. ISOLATION CONTRACT (NON-NEGOTIABLE)

The following invariants MUST hold for startup to be considered valid:

### MUST Requirements

- **MUST start exactly ONE endpoint** - `PrismaticPerimeterWeb.Endpoint` only
- **MUST bind to port 4001 only** - No other ports bound
- **MUST set `PRISMATIC_PRODUCT=perimeter`** - Product isolation enforced
- **MUST set `PRISMATIC_MCP_DISABLED=1`** - MCP subsystem disabled (Alpine Mode Fix #1)
- **MUST return HTTP 200** on `/api/perimeter/swaggerui`, `/api/perimeter/openapi`
- **MUST degrade gracefully** when optional subsystems unavailable
- **MUST NOT trigger self-healing** in standalone mode (Alpine Mode Fix #2)
- **MUST NOT crash on health checks** for disabled subsystems

### MUST NOT Requirements

- **MUST NOT return `:ignore` from `Application.start/2`** - All apps must start
- **MUST NOT start `AiDriftWeb.Endpoint`** - AI Drift isolation enforced
- **MUST NOT start `PrismaticWeb.Endpoint`** - Main platform isolation enforced
- **MUST NOT bind to ports 4000 or 4003** - Port isolation enforced
- **MUST NOT assume global process availability** - No background task dependencies
- **MUST NOT cause side effects in `init/start_link`** - Clean initialization only
- **MUST NOT trigger supervision tree restarts** - Stability required

### Optional Subsystem Degradation Policy

When optional subsystems are disabled:
- Health checks MUST return `:unknown` status (not crash) - **Alpine Mode Fix #1**
- Self-healing MUST skip (not trigger) - **Alpine Mode Fix #2**
- Background tasks MUST handle missing processes gracefully
- API endpoints MUST return appropriate error responses (not crash)

---

## 3. CLEAN-ROOM START PROCEDURE (CANONICAL)

### Step 1: Kill Existing Processes

**Command:**
```bash
killall -9 beam.smp
```

**Success Criteria:**
- No `beam.smp` processes running
- Port 4001 released

**Failure Criteria:**
- `beam.smp` processes remain (retry kill)
- Permission denied (use sudo if needed)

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

**Success Criteria:**
- No output (port 4001 free)

**Failure Criteria:**
- Port 4001 in use by other process

**If Failure:**
```bash
# Kill process using port 4001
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

**Success Criteria:**
- All variables set correctly

**Verification:**
```bash
echo "PRISMATIC_PRODUCT=$PRISMATIC_PRODUCT"
echo "PRISMATIC_MCP_DISABLED=$PRISMATIC_MCP_DISABLED"
echo "PORT=$PORT"
echo "MIX_ENV=$MIX_ENV"
```

**Expected Output:**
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

**Success Criteria:**
- Dependencies downloaded without errors
- No "failed to fetch" messages

**Failure Criteria:**
- Network errors (check connection)
- Permission errors (check file permissions)

### Step 5: Clean Compilation

**Command:**
```bash
mix clean && mix compile --warnings-as-errors
```

**Success Criteria:**
- Compilation completes with ZERO warnings
- "Generated prismatic_perimeter_web app" message appears

**Failure Criteria:**
- Any warnings or errors during compilation
- Missing dependencies

**If Failure:**
- Fix all warnings before proceeding
- Check dependency versions

### Step 6: Server Start

**Command:**
```bash
env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server
```

**Success Criteria:**
- EXACTLY ONE "Running PrismaticPerimeterWeb.Endpoint" message
- Server starts without crashes
- No supervision tree restart messages

**Failure Criteria:**
- Multiple endpoint start messages (see Common Failure Modes)
- Crash messages in logs
- Supervision tree restart messages

**Expected Output Pattern:**
```
[info] Running PrismaticPerimeterWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4001 (http)
```

---

## 4. VERIFICATION STEPS (EVIDENCE-FIRST)

### Step 1: Port LISTEN Proof

**Command:**
```bash
lsof -nP -iTCP:4001 -sTCP:LISTEN
```

**Expected Output:**
```
COMMAND    PID USER   FD   TYPE   DEVICE SIZE/OFF NODE NAME
beam.smp 12345 user   93u  IPv4 0x123456789abcdef      0t0  TCP 127.0.0.1:4001 (LISTEN)
```

**Failure Investigation:**
- If no output: Server not started or crashed
- If wrong port: Check PORT environment variable

### Step 2: Endpoint Start Count

**Command:**
```bash
grep "Running PrismaticPerimeterWeb.Endpoint" logs/dev.log | wc -l
```

**Expected Output:**
```
1
```

**Failure Investigation:**
- If 0: Server failed to start
- If >1: Supervision tree restarts occurring (see Common Failure Modes)

### Step 3: SwaggerUI Endpoint Proof

**Command:**
```bash
curl -i http://localhost:4001/api/perimeter/swaggerui | head -1
```

**Expected Output:**
```
HTTP/1.1 200 OK
```

**Failure Investigation:**
- Connection refused: Server not running
- 404: Route not configured
- 500: Application error (check logs)

### Step 4: OpenAPI Specification Proof

**Command:**
```bash
curl -i http://localhost:4001/api/perimeter/openapi | head -1
```

**Expected Output:**
```
HTTP/1.1 200 OK
```

**Failure Investigation:**
- If 404: OpenAPI route missing
- If 500: OpenAPI spec generation failed

### Step 5: Stability Test (≥180s)

**Command:**
```bash
sleep 180 && lsof -nP -iTCP:4001 -sTCP:LISTEN && echo "Stability verified"
```

**Expected Output:**
```
COMMAND    PID USER   FD   TYPE   DEVICE SIZE/OFF NODE NAME
beam.smp 12345 user   93u  IPv4 0x123456789abcdef      0t0  TCP 127.0.0.1:4001 (LISTEN)
Stability verified
```

**Failure Investigation:**
- No beam process: Server crashed during stability test
- Different PID: Server restarted (check logs for cause)

---

## 6. COMMON FAILURE MODES & PREVENTION

### Failure Mode 1: Health Checks Crashing on Missing Processes

**Source:** Alpine Mode Iteration 6 - Log lines 1103 & 1254

**Symptom:**
```
[error] Task #PID<...> started from Prismatic.Healing.WarningAggregator terminating
** (stop) exited in: GenServer.call(Prismatic.MCP.Blackboard, :ping, 2000)
```

**Proof Command:**
```bash
grep "no process.*Blackboard" logs/dev.log
```

**How This Guide Prevents It:**
- Environment variable `PRISMATIC_MCP_DISABLED=1` enforced
- Fix applied in `apps/prismatic/lib/prismatic/health.ex:276`
- Health check returns `{:unknown, "Blackboard disabled (MCP disabled)"}` instead of crashing

### Failure Mode 2: Self-Healing Running in Standalone

**Source:** Alpine Mode Iteration 7 - Log line 1281

**Symptom:**
```
[warning] [WarningAggregator] Triggering self-healing for category critical, reason: threshold_exceeded
```

**Proof Command:**
```bash
grep "Triggering self-healing" logs/dev.log | wc -l
# Should be 0 in Perimeter mode
```

**How This Guide Prevents It:**
- Environment variable `PRISMATIC_PRODUCT=perimeter` enforced
- Fix applied in `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex:282`
- Self-healing skipped with info log: "Skipping self-healing in Perimeter mode"

### Failure Mode 3: Endpoint Restart Cascade

**Source:** Alpine Mode Iterations 6-7 - Multiple endpoint starts from supervision restarts

**Symptom:**
Multiple "Running PrismaticPerimeterWeb.Endpoint" messages in logs

**Proof Command:**
```bash
grep "Running PrismaticPerimeterWeb.Endpoint" logs/dev.log | wc -l
# Should be exactly 1
```

**How This Guide Prevents It:**
- Both Alpine Mode fixes applied (health check + self-healing)
- Environment variables enforced
- Clean-room start procedure eliminates contamination

### Failure Mode 4: Build Lock Contention

**Source:** Parallel mix compilation causing locks

**Symptom:**
Build hangs or errors during compilation

**Proof Command:**
```bash
ps aux | grep -E "mix|beam" | wc -l
# Should be minimal during build
```

**How This Guide Prevents It:**
- Sequential compilation enforced (`mix clean && mix compile`)
- No parallel mix builds allowed
- Kill all processes before start

### Failure Mode 5: Route Mismatch

**Source:** Product isolation not enforced, wrong endpoints responding

**Symptom:**
Wrong routes responding or 404 on expected routes

**Proof Command:**
```bash
curl -s http://localhost:4003/api/drift/docs | grep -q "html" && echo "ISOLATION BREACH: AI Drift running"
# Should output nothing (AI Drift not running)
```

**How This Guide Prevents It:**
- `PRISMATIC_PRODUCT=perimeter` enforced
- Port 4001 isolation enforced
- Verification steps check correct endpoints only

---

## 7. KNOWN NON-GOALS (STILL BROKEN / NOT SUPPORTED)

This guide explicitly DOES NOT solve and DOES NOT claim to support:

### Production Deployment
- **Status**: NOT WORKING
- Release building fails with dependency conflicts
- Production configs untested
- Fly.io deployment broken
- Docker builds incomplete

### Release Builds
- **Status**: COMPILATION FAILS
- Mix release task errors out
- Assets not properly bundled
- Config providers misconfigured
- Runtime.exs incomplete for releases

### Horizontal Scaling
- **Status**: NOT IMPLEMENTED
- No clustering support
- No distributed registry
- Single-node only
- Load balancing not configured

### Database Persistence
- **Status**: PARTIALLY WORKING
- Ecto migrations exist but untested in standalone
- Connection pooling not optimized
- No backup/restore procedures
- Schema may be incomplete

### Background Jobs
- **Status**: DISABLED IN STANDALONE
- Oban not configured for Perimeter
- Scheduled tasks disabled
- Queue processing unavailable
- Worker isolation incomplete

### External Integrations
- **Status**: MOCK MODE ONLY
- OSINT sources return mock data
- No real threat intelligence feeds
- External API calls stubbed
- Webhooks non-functional

### Monitoring & Observability
- **Status**: BASIC ONLY
- No APM integration
- Telemetry incomplete
- Metrics not exported
- Distributed tracing unavailable

### Authentication & Authorization
- **Status**: DEVELOPMENT MODE
- No production auth configured
- RBAC incomplete
- API keys not implemented
- Session management basic

---

**IMPORTANT**: These limitations are KNOWN and ACCEPTED for the MVP scope.
The guide enables Phase 2 testing DESPITE these limitations, not because they're solved.

---

**VERIFIED SCOPE: STANDALONE DEV STARTUP ONLY.
PRODUCTION USE IS NOT VALIDATED BY THIS GUIDE.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
