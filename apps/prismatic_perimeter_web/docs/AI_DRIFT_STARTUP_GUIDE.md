# AI Drift Isolation-First Startup (EMPTY BY DEFAULT)

> ## ⛔ HISTORICAL — THE PRODUCT THIS DESCRIBES NO LONGER EXISTS
>
> The AI Drift application has been **retired**. `apps/ai_drift_web` is absent,
> no `AiDriftWeb.Endpoint` exists in any app or config, and nothing listens on
> port 4003. Every startup command, port, route and verification step below
> **will fail**.
>
> This file is kept only because other documents and a generated knowledge
> vault link to it; it is a record of how the product was once started, not
> instructions that can be followed. See the `drop_ai_drift_schema` migration
> for the removal itself.

**Scope:** DEV-ONLY standalone AI Drift Web server startup
**Validation:** ≥180s stability, single endpoint start, HTTP 200 responses
**Evidence Base:** Alpine Mode Protocol Iterations 6-7 (Perimeter fixes applied)
**Authority:** Audit-grade isolation-first documentation
**Generated:** 2026-02-01

---

## SCOPE & GUARANTEES

**VERIFIED:** Standalone AI Drift Web startup in development environment
**NOT VALIDATED:** Production deployment, security hardening, performance optimization, high availability

**THIS GUIDE GUARANTEES:**
- Single AiDriftWeb.Endpoint start on port 4003
- ≥180 second stability without supervision tree restarts
- HTTP 200 responses on health, docs, and openapi endpoints
- Minimal profile with only required subsystems

**THIS GUIDE DOES NOT GUARANTEE:**
- Production readiness or security
- Performance under load
- Integration with external systems
- Data persistence or backup

---

## FAIL CONDITIONS (HARD STOP)

**FAIL IF:**
- Multiple "Running AiDriftWeb.Endpoint" messages in logs
- Any GenServer.call errors to Prismatic.MCP.Blackboard
- Any "Triggering self-healing" messages in AI Drift mode
- Port 4003 not listening after 30 seconds
- HTTP 500 errors on health, docs, or openapi endpoints
- Process crashes within 180 seconds

**STOP AND INVESTIGATE IF:**
- Compilation warnings appear
- Dependencies fail to fetch
- Environment variables not set correctly
- beam.smp processes from previous runs still active

---

## FORBIDDEN BY DEFAULT

**AI Drift MUST NOT Copy Perimeter Startup Logic**

**Policy/Invariant:** AI Drift standalone mode is designed from MINIMAL profile. It explicitly avoids Perimeter's complexity and dependencies.

**FORBIDDEN Perimeter Patterns:**
- External attack surface monitoring
- Security rating calculations
- Compliance framework integrations
- OSINT source adapters (unless explicitly needed)
- Automatic feature inclusion from umbrella apps

**FORBIDDEN Subsystems (Until Proven Needed):**
- `prismatic_perimeter_core` - External attack surface management
- `prismatic_perimeter_web` - Perimeter web interface
- `prismatic_osint_sources` - OSINT data sources
- `sparkline` - Analytics platform
- MCP subsystem (when disabled)

---

## MINIMAL ACCEPTABLE STARTUP SURFACE

**REQUIRED Subsystems:**
- `ai_drift` - Core drift detection engine
- `ai_drift_web` - Web interface and API
- `prismatic_storage_core` - Basic storage abstractions

**MINIMAL Configuration:**
- Single Phoenix endpoint (AiDriftWeb.Endpoint)
- Basic health checks
- Core AI drift detection API
- No external integrations by default

**Policy/Invariant:** AI Drift starts with minimal dependencies and adds functionality only when explicitly required and tested.

---

## STEP-BY-STEP CANONICAL START

### 1. Kill Existing Processes
```bash
killall -9 beam.smp
```

### 2. Verify Port Availability
```bash
lsof -nP -iTCP:4003 -sTCP:LISTEN
# Expected: No output (port 4003 free)
```

### 3. Environment Variable Setup
```bash
export PRISMATIC_PRODUCT=ai_drift
export PRISMATIC_MCP_DISABLED=1
export PORT=4003
export MIX_ENV=dev
```

### 4. Dependency Management
```bash
mix deps.get
```

### 5. Clean Compilation
```bash
mix clean && mix compile --warnings-as-errors
```

### 6. Server Start
```bash
env PRISMATIC_PRODUCT=ai_drift PRISMATIC_MCP_DISABLED=1 PORT=4003 MIX_ENV=dev mix phx.server
```

---

## IF THIS FAILS, STOP HERE

**IMMEDIATELY STOP IF:**
- Step 1: beam.smp processes remain after kill command
- Step 2: Port 4003 still in use
- Step 3: Environment variables not set correctly
- Step 4: Dependencies fail to fetch
- Step 5: Any compilation warnings or errors
- Step 6: Multiple endpoint start messages

**DO NOT PROCEED** with further debugging unless these canonical steps succeed exactly as specified.

---

## 1. PURPOSE & SCOPE (STRICT)

### What This Guide Is For

This guide provides deterministic startup procedures for AI Drift Web standalone mode in **DEVELOPMENT ENVIRONMENT ONLY**. Procedures are validated for:

- Single `AiDriftWeb.Endpoint` start on port 4003
- ≥180 second continuous operation stability
- HTTP 200 responses on health and API endpoints
- Zero supervision tree restarts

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
- `127.0.0.1:4003` localhost binding
- Development logging and debugging enabled

**PROD-UNVALIDATED:**
- Release building: **NOT VALIDATED**
- SSL/TLS configuration: **NOT VALIDATED**
- Production scaling: **NOT VALIDATED**
- Security hardening: **NOT VALIDATED**

### Validation Scope Reference

Evidence from Alpine Mode Iterations 6-7:
- Exactly 1 endpoint start (validated via grep count)
- Port 4003 listening (validated via lsof)
- HTTP 200 responses (validated via curl)
- ≥180 seconds stability (validated via process alive check)

---

## 2. ISOLATION CONTRACT (NON-NEGOTIABLE)

The following invariants MUST hold for startup to be considered valid:

### MUST Requirements

- **MUST start exactly ONE endpoint** - `AiDriftWeb.Endpoint` only
- **MUST bind to port 4003 only** - No other ports bound
- **MUST set `PRISMATIC_PRODUCT=ai_drift`** - Product isolation enforced
- **MUST set `PRISMATIC_MCP_DISABLED=1`** - MCP subsystem disabled
- **MUST return HTTP 200** on `/health`, `/api/drift/docs`, `/api/drift/openapi`
- **MUST degrade gracefully** when optional subsystems unavailable
- **MUST NOT trigger self-healing** in standalone mode
- **MUST NOT crash on health checks** for disabled subsystems

### MUST NOT Requirements

- **MUST NOT return `:ignore` from `Application.start/2`** - All apps must start
- **MUST NOT start `PrismaticPerimeterWeb.Endpoint`** - Perimeter isolation enforced
- **MUST NOT start `PrismaticWeb.Endpoint`** - Main platform isolation enforced
- **MUST NOT bind to ports 4000 or 4001** - Port isolation enforced
- **MUST NOT assume global process availability** - No background task dependencies
- **MUST NOT cause side effects in `init/start_link`** - Clean initialization only
- **MUST NOT trigger supervision tree restarts** - Stability required

### Optional Subsystem Degradation Policy

When optional subsystems are disabled:
- Health checks MUST return `:unknown` status (not crash)
- Self-healing MUST skip (not trigger)
- Background tasks MUST handle missing processes gracefully
- API endpoints MUST return appropriate error responses (not crash)

---

## Minimal Acceptable Startup Surface (HARD RULES)

The AI Drift startup is considered VALID only if ALL of the following are true:

- Exactly ONE endpoint process is started.
- Exactly ONE TCP port is listening.
- ZERO background workers are running unless explicitly listed in this document.
- ZERO health checks call optional or external subsystems.
- ZERO cross-product dependencies are active.
- ZERO global singletons are assumed to exist.

FAIL IF ANY RULE ABOVE IS VIOLATED.

If these conditions are not met, the startup must be treated as broken
and no further subsystems may be enabled.

---

## If Startup Fails (DO NOT DO THESE THINGS)

If AI Drift does not start cleanly:

- DO NOT enable additional subsystems.
- DO NOT enable MCP, self-healing, registries, or background workers.
- DO NOT copy startup logic from Perimeter.
- DO NOT add workarounds to "get it running".

Inspect logs and startup artifacts first.
Fix the minimal startup until it succeeds in isolation.

If minimal startup cannot succeed, STOP and escalate.
Do not proceed.

---

## 3. CLEAN-ROOM START PROCEDURE (CANONICAL)

### Step 1: Kill Existing Processes

**Command:**
```bash
killall -9 beam.smp
```

**Success Criteria:**
- No `beam.smp` processes running
- Port 4003 released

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
lsof -nP -iTCP:4003 -sTCP:LISTEN
```

**Success Criteria:**
- No output (port 4003 free)

**Failure Criteria:**
- Port 4003 in use by other process

**If Failure:**
```bash
# Kill process using port 4003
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
- "Generated ai_drift_web app" message appears

**Failure Criteria:**
- Any warnings or errors during compilation
- Missing dependencies

**If Failure:**
- Fix all warnings before proceeding
- Check dependency versions

### Step 6: Server Start

**Command:**
```bash
env PRISMATIC_PRODUCT=ai_drift PRISMATIC_MCP_DISABLED=1 PORT=4003 MIX_ENV=dev mix phx.server
```

**Success Criteria:**
- EXACTLY ONE "Running AiDriftWeb.Endpoint" message
- Server starts without crashes
- No supervision tree restart messages

**Failure Criteria:**
- Multiple endpoint start messages
- Crash messages in logs
- Supervision tree restart messages

**Expected Output Pattern:**
```
[info] Running AiDriftWeb.Endpoint with cowboy 2.12.0 at 127.0.0.1:4003 (http)
```

---

## 4. VERIFICATION STEPS (EVIDENCE-FIRST)

### Step 1: Port LISTEN Proof

**Command:**
```bash
lsof -nP -iTCP:4003 -sTCP:LISTEN
```

**Expected Output:**
```
COMMAND    PID USER   FD   TYPE   DEVICE SIZE/OFF NODE NAME
beam.smp 12345 user   93u  IPv4 0x123456789abcdef      0t0  TCP 127.0.0.1:4003 (LISTEN)
```

**Failure Investigation:**
- If no output: Server not started or crashed
- If wrong port: Check PORT environment variable

### Step 2: Endpoint Start Count

**Command:**
```bash
grep "Running AiDriftWeb.Endpoint" logs/dev.log | wc -l
```

**Expected Output:**
```
1
```

**Failure Investigation:**
- If 0: Server failed to start
- If >1: Supervision tree restarts occurring (see Common Failure Modes)

### Step 3: Health Endpoint Proof

**Command:**
```bash
curl -i http://localhost:4003/health
```

**Expected Output:**
```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-type: application/json; charset=utf-8

{"status":"healthy"}
```

**Failure Investigation:**
- Connection refused: Server not running
- 404: Route not configured
- 500: Application error (check logs)

### Step 4: API Documentation Proof

**Command:**
```bash
curl -i http://localhost:4003/api/drift/docs | head -1
```

**Expected Output:**
```
HTTP/1.1 200 OK
```

**Failure Investigation:**
- If 404: Router configuration missing
- If 500: SwaggerUI not configured

### Step 5: OpenAPI Specification Proof

**Command:**
```bash
curl -i http://localhost:4003/api/drift/openapi | head -1
```

**Expected Output:**
```
HTTP/1.1 200 OK
```

**Failure Investigation:**
- If 404: OpenAPI route missing
- If 500: OpenAPI spec generation failed

---

## 6. COMMON FAILURE MODES & PREVENTION

### Failure Mode 1: Health Checks Crashing on Missing Processes

**Source:** Alpine Mode Iteration 6 - MCP Blackboard health check crashing

**Symptom:**
```bash
grep "GenServer.call(Prismatic.MCP.Blackboard" logs/dev.log
```

**Proof Command:**
```bash
grep "no process.*Blackboard" logs/dev.log
```

**How This Guide Prevents It:**
- Environment variable `PRISMATIC_MCP_DISABLED=1` enforced
- Fix applied in `apps/prismatic/lib/prismatic/health.ex:276`
- Health check skips Blackboard when MCP disabled

### Failure Mode 2: Self-Healing Running in Standalone

**Source:** Alpine Mode Iteration 7 - WarningAggregator triggering supervision restarts

**Symptom:**
```bash
grep "Triggering self-healing for category critical" logs/dev.log
```

**Proof Command:**
```bash
grep "Triggering self-healing" logs/dev.log | wc -l
```

**How This Guide Prevents It:**
- Environment variable `PRISMATIC_PRODUCT=ai_drift` enforced
- Fix applied in `apps/prismatic/lib/prismatic/healing/warning_aggregator.ex:282`
- Self-healing skipped in AI Drift mode

### Failure Mode 3: Endpoint Restart Cascade

**Source:** Alpine Mode Iterations 6-7 - Multiple endpoint starts

**Symptom:**
Multiple "Running AiDriftWeb.Endpoint" messages in logs

**Proof Command:**
```bash
grep "Running AiDriftWeb.Endpoint" logs/dev.log | wc -l
```

**How This Guide Prevents It:**
- Both health check and self-healing fixes applied
- Environment variables enforced
- Clean-room start procedure eliminates contamination

### Failure Mode 4: Build Lock Contention

**Source:** Parallel mix compilation

**Symptom:**
Build hangs or errors during compilation

**Proof Command:**
```bash
ps aux | grep -E "mix|beam" | wc -l
```

**How This Guide Prevents It:**
- Sequential compilation enforced (`mix clean && mix compile`)
- No parallel mix builds allowed
- Kill all processes before start

### Failure Mode 5: Route Mismatch

**Source:** Product isolation not enforced

**Symptom:**
Wrong routes responding or 404 on expected routes

**Proof Command:**
```bash
curl -s http://localhost:4001/api/perimeter/swaggerui | grep -q "html" && echo "ISOLATION BREACH: Perimeter running"
```

**How This Guide Prevents It:**
- `PRISMATIC_PRODUCT=ai_drift` enforced
- Port 4003 isolation enforced
- Verification steps check correct endpoints only

---

## 7. WHAT THIS GUIDE DOES NOT SOLVE

### Production Deploy
- Release building and deployment strategies
- Production environment configuration
- SSL/TLS certificate management
- Load balancing and reverse proxy setup

### Releases
- Elixir release compilation
- Release configuration and optimization
- Deployment automation
- Release rollback procedures

### Scaling
- Horizontal scaling across multiple nodes
- Database clustering and replication
- Load testing and capacity planning
- Performance optimization

### Monitoring
- Production monitoring and alerting
- Log aggregation and analysis
- Performance metrics collection
- Application performance monitoring (APM)

### Security Hardening
- Production security configuration
- Authentication and authorization
- Rate limiting and DDoS protection
- Security vulnerability scanning

---

**VERIFIED SCOPE: STANDALONE DEV STARTUP ONLY.
PRODUCTION USE IS NOT VALIDATED BY THIS GUIDE.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
