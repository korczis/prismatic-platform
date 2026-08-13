# AI Collaboration Bus — Gap Analysis

> 🇨🇿 **Účel**: Rozdíl mezi cílovým subsystémem (mise → konverzace → handoff → validace → evidence → merge) a současným stavem. Řadí práci do fází; první fáze (vertikální řez) je **hotová a otestovaná**.

Based on [current-state](./ai-collaboration-bus-current-state.md). Legend: ✅ done this mission · ⏳ designed, not built · ❌ absent.

| Capability | Current | Target | Status |
|---|---|---|---|
| Provider contract | `Prismatic.LLM.ProviderBehaviour` (chat) | + bus-facing `Prismatic.AIBridge.Provider` port | ✅ port defined |
| OpenAI Responses adapter | ❌ only Chat Completions | real `/v1/responses` adapter behind the port | ⏳ mock proven; real adapter is Phase C |
| Mission lifecycle | ETS-only `MissionOrchestrator` | durable, validated state machine | ✅ `Mission` + `StateMachine` (22 states, validated edges) |
| Budgets / stop conditions | ❌ | hard, non-negative budgets + explicit stops | ✅ `Budget` + `StateMachine.evaluate_stop/2` |
| Handoff protocol | ❌ (text summaries only) | versioned JSON-schema request/response | ✅ `Handoff` + `HandoffProtocol` + committed schemas |
| Conversation/turn model | split-brain, no `provider_message_id` | mission-scoped, provider-linked turns | ✅ `Conversation` + `Turn` (with `provider_message_id`) |
| Claims / decisions / gates / events | ❌ | evidence-gated claims, append-only events | ✅ `Claim` (verify-needs-evidence), `Decision`, `GateResult`, `Event` |
| Artifact lineage | domain-specific, unhashed | SHA-256 content-addressed | ✅ `Artifact` (hash + verify) |
| Reconciliation | ❌ | classify + dedup + bounded rounds | ✅ `Reconciler` (fingerprint dedup, `max_rounds`) |
| Evidence package | ❌ | criteria → evidence, merge-gate | ✅ `EvidencePackage` |
| Persistence | `Prismatic.Repo` + Oban exist | pluggable `Store` (Memory now, Ecto next) | ✅ `Store` behaviour + `Store.Memory`; ⏳ `Store.Ecto` (Phase B) |
| Orchestrated loop | ❌ | mission→…→completion, deterministic | ✅ `Orchestrator` (mock providers, 0-network) |
| Secure archive ingestion | ❌ (unsafe `downloader.ex`) | path/zip-bomb-guarded extractor | ⏳ Phase E (designed; downloader hardening tracked) |
| Real Claude Code adapter | ❌ | isolated-worktree subprocess adapter | ⏳ Phase D |
| MCP tools | convention exists | `ai_bridge.*` tools | ⏳ Phase H |
| CLI (`mix ai.bridge.*`) | ❌ | operator surface | ⏳ Phase H |
| LiveView UI | ❌ | mission/conversation/evidence views | ⏳ Phase H (deliberately last) |
| Telemetry wiring | patterns exist | `[:prismatic, :ai_bridge, ...]` events | ⏳ Phase I |

## Phasing (mission §22)

- **Phase A — Audit & contracts** ✅ (this doc set + domain contracts).
- **Phase 0 — Vertical slice** ✅ **built and green** (`Prismatic.AIBridge.*`, 26 doctests + 6 properties + 36 tests, 0 failures). Proves: mission → analyze (mock OpenAI) → implement (mock Claude) → gate → adversarial review → reconcile → verify → evidence → completion, with budgets + bounded reconciliation + append-only events + schema-validated handoffs.
- **Phase B — Ecto `Store`** ⏳: mirror `SocietyRun`/`AgentExecution` on `Prismatic.Repo`; the `Store` behaviour is the seam. Enables restart durability + Oban step execution.
- **Phase C — OpenAI Responses adapter** ⏳: implement `Provider` port over `POST /v1/responses`, delegating HTTP+SSE to the `clients/openai.ex` pattern; wire CostTracker + circuit breaker.
- **Phase D — Claude Code adapter** ⏳: subprocess in a claimed WOS worktree; structured result from process output + repo state.
- **Phase E — Secure ingestion** ⏳: validated extractor; reroute `downloader.ex:119-135`.
- **Phases F–J** ⏳: recovery/Oban, MCP tools, CLI, LiveView, docs/enforcement, legacy quarantine (Playwright cookie path).

## Honest boundaries

- Consumer **ChatGPT Project** conversations cannot be listed via a supported API. The bus lists only conversations **it creates and registers** — documented, not worked around.
- Restart-durability (mission survives node restart) is **not yet proven**; it depends on Phase B (`Store.Ecto`). The current `Store.Memory` survives only the agent process lifetime. This is stated plainly rather than claimed.
