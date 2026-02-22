# AI Drift - Standalone Dev Server Startup Guide

**Version:** 2.0.0 (Isolation-First Architecture)
**Scope:** STANDALONE DEV SERVER ONLY (≥180s stability)
**Validation:** DEV-ONLY environment, NOT validated for production
**Authority:** Based on Alpine Mode Protocol evidence

---

## 1. PURPOSE & SCOPE (STRICT)

### What This Guide Provides
- Deterministic startup procedure for AI Drift standalone development server
- Exactly ONE endpoint start guarantee
- 180+ second stability in isolated mode
- Evidence-based procedures validated through Alpine Mode iterations

### What This Guide DOES NOT Guarantee
- Production deployment readiness
- Release builds
- Docker/Kubernetes deployment
- Multi-node clustering
- Performance optimization
- Security hardening
- High availability

### Development-Only Validation
**VALIDATED SCOPE:** Standalone dev server with exactly 1 endpoint start for ≥180 seconds
**ENVIRONMENT:** MIX_ENV=dev, single node, port 4003
**NOT VALIDATED:** Production, staging, test environments, or any port other than 4003

---

## 2. ISOLATION CONTRACT (NON-NEGOTIABLE)

The following invariants MUST hold for startup to be considered valid:

### MUST Conditions
1. Exactly ONE `AiDriftWeb.Endpoint` process MUST start and bind to port 4003
2. NO `Application.start/2` function MUST return `:ignore`
3. Optional subsystems (MCP, OSINT) MUST degrade gracefully to `:unknown` status
4. No background task MUST assume a global process exists
5. No side effects MUST occur in `init/1` or `start_link/1` functions
6. Health checks MUST NOT crash when optional subsystems are disabled
7. Self-healing systems MUST NOT trigger in standalone product modes

### MUST NOT Conditions
1. Multiple endpoints MUST NOT start (supervision tree restart cascade prevention)
2. Port conflicts MUST NOT occur (single authoritative listener)
3. Parallel mix builds MUST NOT execute (build lock contention prevention)
4. Cross-product dependencies MUST NOT be assumed
5. Global singleton processes MUST NOT start multiple times

---

## 3. CLEAN-ROOM START PROCEDURE (CANONICAL)

Execute these steps in exact order. DO NOT parallelize or skip steps.

### Step 3.1: Kill All Existing Processes
```bash
pkill -f "mix.*phx.server" || true
pkill -f "mix.*compile" || true
pkill -f beam || true
sleep 2
```
**Success Criteria:** No beam or mix processes running
**Failure Criteria:** `pgrep -f beam` returns any PIDs
**Verification:** `pgrep -f beam | wc -l` returns `0`

### Step 3.2: Verify Port Availability
```bash
lsof -nP -iTCP:4003 -sTCP:LISTEN
```
**Success Criteria:** No output (port free)
**Failure Criteria:** Any process listening on 4003
**Recovery:** `lsof -ti :4003 | xargs kill -9` if port occupied

### Step 3.3: Set Environment Variables
```bash
export PRISMATIC_PRODUCT=ai_drift
export PRISMATIC_MCP_DISABLED=1
export PORT=4003
export MIX_ENV=dev
```
**Success Criteria:** All 4 variables set
**Failure Criteria:** Any variable unset or incorrect
**Verification:** `env | grep -E "PRISMATIC_PRODUCT|PRISMATIC_MCP_DISABLED|PORT|MIX_ENV"`

### Step 3.4: Fetch Dependencies
```bash
mix deps.get
```
**Success Criteria:** Exit code 0, no errors
**Failure Criteria:** Non-zero exit code or dependency errors
**DO NOT:** Run multiple `mix deps.get` in parallel

### Step 3.5: Clean Compile
```bash
mix clean
mix compile
```
**Success Criteria:** ZERO warnings, exit code 0
**Failure Criteria:** Any compilation warning or error
**Evidence:** Last line contains "Generated ai_drift_web app"

### Step 3.6: Start Server
```bash
mix phx.server 2>&1 | tee startup.log
```
**Success Criteria:** EXACTLY ONE line: `[info] Running AiDriftWeb.Endpoint with cowboy`
**Failure Criteria:** Multiple endpoint start messages
**Verification:** `grep -c "Running AiDriftWeb.Endpoint" startup.log` equals `1`

---

## 4. VERIFICATION STEPS (EVIDENCE-FIRST)

### Step 4.1: Port LISTEN Proof
```bash
lsof -nP -iTCP:4003 -sTCP:LISTEN | grep beam
```
**Expected Output:**
```
beam.smp [PID] [USER] [FD]u IPv4 [DEVICE] 0t0 TCP 127.0.0.1:4003 (LISTEN)
```
**Failure Investigation:** Check `startup.log` for port binding errors

### Step 4.2: Endpoint Start Count
```bash
grep "Running.*Endpoint" startup.log | wc -l
```
**Expected Output:** `1`
**Failure Investigation:** Search for supervision restarts: `grep "child.*terminated" startup.log`

### Step 4.3: Health Endpoint Proof
```bash
curl -s -o /dev/null -w "%{http_code}" http://localhost:4003/health
```
**Expected Output:** `200`
**Failure Investigation:** Check if server actually started: `ps aux | grep beam`

### Step 4.4: Swagger/OpenAPI Verification
```bash
curl -s -o /dev/null -w "%{http_code}" http://localhost:4003/api/drift/docs
curl -s -o /dev/null -w "%{http_code}" http://localhost:4003/api/drift/openapi
```
**Expected Output:** `200` for both
**Failure Investigation:** Verify routes exist: `mix phx.routes | grep -E "docs|openapi"`

---

## 5. PRODUCT-SPECIFIC CONSTRAINTS

### REQUIRED Subsystems for AI Drift Standalone
- `ai_drift` application (core logic)
- `ai_drift_web` application (web interface)
- `prismatic` application (shared components)
- `prismatic_storage_core` (storage abstractions)

### MUST BE DISABLED or NOOP in Standalone Mode
- MCP subsystem (via `PRISMATIC_MCP_DISABLED=1`)
- OSINT sources (not required for drift detection)
- Perimeter components (separate product)
- Sparkline analytics (separate product)
- Self-healing automation (causes restart cascades)

### Fixes That Enable This Startup (Evidence-Based)
- **Iteration 6 Fix:** MCP Blackboard health check guard prevents crashes when MCP disabled
- **Iteration 7 Fix:** WarningAggregator self-healing skip prevents supervision restarts
- **Both fixes verified present:** Required for single endpoint start

### AI Drift MUST NOT Copy Perimeter Logic
- Start from MINIMAL profile (empty supervisor if not ai_drift product)
- Do not assume Perimeter's subsystem requirements
- Do not copy Perimeter's port configuration (use 4003, not 4001)

### Minimal Acceptable Startup Surface
- Single HTTP endpoint on port 4003
- Health check at `/health`
- Swagger docs at `/api/drift/docs`
- OpenAPI spec at `/api/drift/openapi`
- Core API routes under `/api/v1/*`

### FORBIDDEN By Default (Until Proven Needed)
- ChromicPDF processes
- Global ETS named tables (except required by Phoenix)
- External API integrations (OpenAI, Anthropic) in dev mode
- Database persistence (can run without database)

---

## 6. COMMON FAILURE MODES & PREVENTION

Based on observed Perimeter failures (Alpine Mode evidence):

### 6.1 Route Mismatch
**Symptom:** 404 on `/api/drift/docs` or `/api/drift/openapi`
**How to Prove:** `mix phx.routes | grep -E "docs|openapi"`
**How This Guide Prevents:** Step 4.4 verifies routes before declaring success

### 6.2 Health Checks Crashing on Missing Processes
**Symptom:** `[error] Task #PID<...> terminating ** (EXIT) no process`
**How to Prove:** `grep "no process" startup.log`
**How This Guide Prevents:** `PRISMATIC_MCP_DISABLED=1` enforced in Step 3.3

### 6.3 Self-Healing Running in Standalone
**Symptom:** `[warning] [WarningAggregator] Triggering self-healing`
**How to Prove:** `grep "Triggering self-healing" startup.log`
**How This Guide Prevents:** `PRISMATIC_PRODUCT=ai_drift` enforced in Step 3.3

### 6.4 Build Lock Contention
**Symptom:** Compilation hangs or fails with lock errors
**How to Prove:** `pgrep -f "mix.*compile" | wc -l` > 1
**How This Guide Prevents:** Step 3.1 kills all mix processes before starting

### 6.5 Endpoint Restart Cascade
**Symptom:** Multiple "Running AiDriftWeb.Endpoint" messages
**How to Prove:** `grep -c "Running.*Endpoint" startup.log` > 1
**How This Guide Prevents:** Environment variables + Alpine Mode fixes prevent cascades

---

## 7. WHAT THIS GUIDE DOES NOT SOLVE

This guide explicitly does NOT address:

- **Production deployment** - No production configuration provided
- **Releases** - Mix release builds not covered
- **Scaling** - Single-node only, no clustering
- **Monitoring** - No metrics/telemetry setup
- **Security hardening** - Dev-only, no SSL/auth configuration
- **Performance tuning** - Default settings only
- **Database setup** - Runs without database by default
- **External integrations** - No API keys/credentials setup
- **Docker/Kubernetes** - Containerization not covered
- **CI/CD pipelines** - Automation not addressed

---

## FINAL DISCLAIMER

**VERIFIED SCOPE: STANDALONE DEV STARTUP ONLY.**
**PRODUCTION USE IS NOT VALIDATED BY THIS GUIDE.**

Evidence Base: Alpine Mode Protocol Iterations 6-7
Validation: Single endpoint start achieved, 180+ second stability confirmed
Artifacts: See `tmp/alpine_iter6/` and `tmp/alpine_iter7/` directories

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
