# Mycelial Unlock Plan – Prismatic Platform
**Phase**: Exec Integration & Operationalization
**Date**: 2025-10-29
**Author**: System Orchestration Layer
**Status**: Active Growth Phase

---

## 🌐 Overview: Hyphal Network Activation Map

```
┌─────────────────────────────────────────────────────────────────────┐
│                    MYCELIAL UNLOCK NETWORK                          │
│                 (Sequential Capability Propagation)                 │
└─────────────────────────────────────────────────────────────────────┘

                    ┌──────────────┐
                    │  Foundation  │
                    │   Complete   │
                    └──────┬───────┘
                           │
              ┌────────────┴────────────┐
              ▼                         ▼
        ┌─────────┐              ┌──────────┐
        │   A1    │              │   E1     │
        │ Replay  │              │  Docs    │
        │ Minimal │              │ + CI     │
        └────┬────┘              └──────────┘
             │                   (Parallel)
             ▼
        ┌─────────┐
        │   A2    │──────────┐
        │ Scoring │          │
        │  Loop   │          │
        └────┬────┘          │
             │               │
             ▼               ▼
        ┌─────────┐    ┌─────────┐
        │   A3    │    │   B1    │
        │ Export  │    │  Demo   │
        │ + Viz   │    │   v1    │
        └────┬────┘    └────┬────┘
             │              │
             └──────┬───────┘
                    ▼
               ┌─────────┐
               │   B2    │
               │  Demo   │
               │   v2    │
               └────┬────┘
                    │
                    ▼
               ┌─────────┐
               │   C1    │
               │Fallback │
               │ + Cache │
               └────┬────┘
                    │
                    ▼
               ┌─────────┐
               │   C2    │
               │  Load   │
               │  Test   │
               └────┬────┘
                    │
                    ▼
               ┌─────────┐
               │   D1    │
               │One-Click│
               │   Run   │
               └────┬────┘
                    │
                    ▼
               ┌─────────┐
               │   D2    │
               │   UX    │
               │ Polish  │
               └────┬────┘
                    │
                    ▼
            ┌──────────────┐
            │  EXEC-READY  │
            │   ORGANISM   │
            └──────────────┘

Arrows = "unlocks next without regression"
Parallel branches = can activate simultaneously
```

---

## 🧬 Node Specification Table

| ID | Name | Purpose | DoD (Definition of Done) | KPI (Measurable) | Unlocks | Risk |
|---|---|---|---|---|---|---|
| **A1** | Replay Minimal Loop | Capture prompt execution → store → retrieve | PromptQueue stores request/response, `/admin/llm-pvm-repl` displays history | 100% queue persistence, <10ms write latency | A2, B1 | LOW |
| **A2** | Scoring System | Calculate quality metrics for prompt executions | Scoring module computes: latency, token efficiency, error rate, cost | Dashboard shows per-prompt score (0-100) | A3, B1 | MED |
| **A3** | Export + Visualization | Export execution data as JSON/CSV, render time-series charts | `/api/mcp/export` endpoint, Chart.js graphs in UI | Export coverage: 100% of queue data, <2s render time | B2 | LOW |
| **E1** | Docs + CI (Parallel) | Quickstart README + automated test suite in CI | README with 5-minute setup, CI runs `mix test` on every commit | Time-to-first-run: <5min, CI pass rate: >95% | D2 | LOW |
| **B1** | Demo Scenario v1 | Declarative OSINT investigation walkthrough | Script in `.claude/demos/osint_v1.yaml`, runs via `/demo start osint_v1` | Demo completion: <3min, zero manual steps | B2 | MED |
| **B2** | Demo Scenario v2 | Multi-agent coordination with live scoring | Extends v1 with agent orchestration + real-time score display | 3+ agents coordinate, score updates <1s latency | C1 | MED |
| **C1** | Fallback Routing | Provider failure → auto-fallback to next LLM | Circuit breaker triggers backup provider on timeout/error | Uptime improvement: 99.5% → 99.9%, <200ms failover | C2 | HIGH |
| **C2** | Load Test | Simulate 100 concurrent prompts → measure degradation | Load test harness, metrics: throughput (req/s), p95 latency, error rate | Throughput: >50 req/s, p95 latency: <500ms, error rate: <1% | D1 | HIGH |
| **D1** | One-Click Run | Single command starts full platform with sample data | `./scripts/dev/one-click.sh` → server + seeded DB + open browser | Time-to-ready: <30s, success rate: 100% | D2 | LOW |
| **D2** | UX Polish | Fix navigation, unify layouts, add loading states | Zero dead links, consistent header/footer, spinner on async ops | Navigation test pass: 100%, UX score (Lighthouse): >90 | EXEC | LOW |

---

## 🔄 Activation Sequence & Rationale

### **Phase 1: Measurement Foundation (A1 → A2 → A3)**
**Why First**: You cannot optimize what you cannot measure. Replay enables visibility, scoring enables prioritization, export enables analysis.

1. **A1 - Replay Minimal Loop** (Est: 2-3 days)
   - **Action**: Extend `PromptQueue` to persist full request/response cycle
   - **Verification**: Query last 50 executions via `/admin/llm-pvm-repl`
   - **Unlocks**: Historical analysis (A2), demo reproducibility (B1)

2. **A2 - Scoring System** (Est: 2-4 days)
   - **Action**: Implement `PrismaticWeb.LLM.Scorer` module with metrics: `latency_score`, `token_efficiency`, `cost_per_token`, `error_rate`
   - **Verification**: Dashboard shows score alongside each execution
   - **Unlocks**: Quality-based routing (C1), demo narrative (B2)

3. **A3 - Export + Visualization** (Est: 1-2 days)
   - **Action**: Add `/api/mcp/export?format=csv` + Chart.js time-series in REPL UI
   - **Verification**: Download CSV with 1000 rows, render 7-day trend chart
   - **Unlocks**: Executive reporting (B2), external tool integration

### **Phase 2: Demo Scenarios (E1 || B1 → B2)**
**Why Now**: With measurement in place, we can demonstrate *measurable value* to stakeholders.

4. **E1 - Docs + CI** (Est: 1 day, **parallel with A1-A3**)
   - **Action**: Write `README.md` with quickstart, add `.gitlab-ci.yml` test stage
   - **Verification**: Fresh clone → follow README → platform running in <5min
   - **Unlocks**: Onboarding velocity (D2), confidence in changes

5. **B1 - Demo Scenario v1** (Est: 2-3 days)
   - **Action**: Create declarative YAML script for OSINT investigation (e.g., "Find person → correlate sources → export report")
   - **Verification**: Run `/demo start osint_v1` → automated execution → report generated
   - **Unlocks**: Stakeholder confidence, B2 foundation

6. **B2 - Demo Scenario v2** (Est: 3-4 days)
   - **Action**: Extend B1 with multi-agent coordination, live scoring overlay
   - **Verification**: Demo shows 3+ agents working in parallel, score updates every second
   - **Unlocks**: Advanced use case validation (C1)

### **Phase 3: Resilience (C1 → C2)**
**Why Now**: Demos prove value; resilience proves *production readiness*.

7. **C1 - Fallback Routing** (Est: 3-5 days)
   - **Action**: Integrate circuit breaker from existing `CircuitBreaker` module, configure provider fallback chain
   - **Verification**: Kill primary LLM provider → next request auto-routes to backup → <200ms delay
   - **Unlocks**: Production confidence (C2), load testing validity

8. **C2 - Load Test** (Est: 2-3 days)
   - **Action**: Use `k6` or Elixir `Benchee` to simulate 100 concurrent prompts
   - **Verification**: Generate load report showing throughput, latency distribution, error rate
   - **Unlocks**: Capacity planning (D1), bottleneck identification

### **Phase 4: UX Finalization (D1 → D2)**
**Why Last**: Functionality before polish; polish before exec demo.

9. **D1 - One-Click Run** (Est: 1-2 days)
   - **Action**: Script: `mix ecto.setup && mix phx.server && open http://localhost:4000`
   - **Verification**: Fresh machine → run script → platform ready in <30s
   - **Unlocks**: Frictionless demos (D2), developer productivity

10. **D2 - UX Polish** (Est: 2-3 days)
    - **Action**: Fix broken links in navigation, unify layouts, add loading spinners
    - **Verification**: Manual UX audit + automated Lighthouse score >90
    - **Unlocks**: **EXEC-READY STATUS**

---

## 🎯 Executive Horizon

### 1. **Unlock Potential**: 85%
- **Current State**: Core functionality operational, missing observability + resilience
- **Post-Plan**: Full measurement loop, demo-ready, production-grade fallback, polished UX

### 2. **Remaining Blind Spots**
- **Multi-tenancy**: User isolation not yet implemented (post-exec phase)
- **Cost governance**: No per-user budget caps or rate limiting
- **Audit trail**: Immutable log for compliance (GDPR, SOC2) not yet active

### 3. **ETA to Exec Demo**: 18-22 days
- **Phase 1 (A1→A3 + E1)**: 6 days (parallel execution)
- **Phase 2 (B1→B2)**: 5-7 days
- **Phase 3 (C1→C2)**: 5-8 days
- **Phase 4 (D1→D2)**: 3-5 days
- **Buffer**: 2 days for integration + unexpected issues

### 4. **Top 3 Risks**
1. **C1 - Fallback Complexity** (HIGH): Circuit breaker integration may reveal edge cases in provider API contracts
   - **Mitigation**: Start with 2 providers (Ollama + LM Studio), expand incrementally
2. **C2 - Load Test Bottlenecks** (MED): May expose database or Blackboard contention
   - **Mitigation**: Profile with `:observer` and `telemetry` before load test
3. **B2 - Agent Coordination** (MED): Multi-agent demo may hit race conditions in MCP layer
   - **Mitigation**: Use existing `CoordinationLive` as reference, add semaphore locks

### 5. **Confidence Index**: 78/100
- **Foundation**: ✅ (OTP, Blackboard, MCP proven)
- **Measurement**: ⚠️  (Replay not yet implemented)
- **Resilience**: ⚠️  (Circuit breaker exists, not integrated)
- **UX**: ⚠️  (Functional but rough)
- **Docs**: ❌ (README incomplete)

**Post-Plan Confidence**: **95/100** (remaining 5% = unforeseen integration issues)

---

## 🧪 Success Criteria (Go/No-Go for Exec Demo)

| Criterion | Target | Current | Status |
|---|---|---|---|
| Replay operational | 100% persistence | 0% | 🔴 |
| Scoring visible in UI | Per-prompt score | N/A | 🔴 |
| Demo v1 runs | <3min, zero manual steps | N/A | 🔴 |
| Fallback tested | <200ms failover | N/A | 🔴 |
| Load test passed | >50 req/s, <1% errors | Unknown | 🟡 |
| One-click start | <30s to ready | ~2min | 🟡 |
| UX score | Lighthouse >90 | ~70 | 🟡 |
| CI green | >95% pass rate | 85% | 🟡 |

**GO Threshold**: 7/8 criteria GREEN + remaining criteria YELLOW (not RED)

---

## 🌱 Organism Growth Metaphor

Think of this plan as **hyphal growth in a nutrient-rich substrate**:

- **A1-A3**: Root hyphae establishing nutrient sensing (measurement)
- **E1**: Protective mycelial sheath (docs/CI = immune system)
- **B1-B2**: Fruiting body formation (visible value = demos)
- **C1-C2**: Rhizomorphs for resource transport under stress (resilience)
- **D1-D2**: Spore maturation for dispersal (UX polish = stakeholder adoption)

Each node **irreversibly unlocks the next**. No regression—only forward growth toward a self-sustaining, exec-ready organism.

---

## 📊 Propagation Metrics (Weekly Tracking)

```elixir
# Track in Blackboard under :mycelial_metrics
%{
  nodes_activated: 0,        # Target: 10
  kpis_met: 0,               # Target: 10
  blind_spots_remaining: 3,  # Target: 1
  confidence_delta: 0,       # Target: +17 (78 → 95)
  exec_demo_readiness: 0.0   # Target: 1.0 (100%)
}
```

Update every Monday. Ship exec demo when `exec_demo_readiness >= 0.95`.

---

**End of Mycelial Unlock Plan**

> "The network awakens not through force, but through the patient unlocking of each pathway, each node a promise kept, until the organism breathes as one."

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
