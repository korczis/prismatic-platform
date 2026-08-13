# AI Collaboration Bus — Architecture

> 🇨🇿 **Co to je**: Kanonická řídicí rovina pro autonomní, obousměrnou spolupráci mezi Claude Code, OpenAI a lokálními LLM. **Prismatic vlastní stav mise**; poskytovatelé (OpenAI/Claude/local) jsou jen adaptéry. Tento dokument popisuje **postavený vertikální řez** (`Prismatic.AIBridge.*`) a cílovou architekturu.

Home app: **`apps/prismatic`** (namespace `Prismatic.AIBridge`) — chosen on evidence: real `Prismatic.Repo` + Oban + existing durable-run patterns (`Societies.SocietyRun`). See [current-state](./ai-collaboration-bus-current-state.md) / [gap-analysis](./ai-collaboration-bus-gap-analysis.md).

## Ownership model

```
Prismatic  owns → mission state, conversation identity, handoff state, claims,
                  decisions, gate results, participants, budgets, events, recovery.
Providers  own  → protocol translation, remote execution, remote ids, provider errors.
Git        owns → history, branches, worktrees, patches, merge.
Artifacts  own  → source/context bundles, reports, logs, provider payloads (SHA-256).
ChatGPT UI      → optional human mirror only; never the control plane.
```

## Module map (built — `apps/prismatic/lib/prismatic/ai_bridge/`)

| Module | Responsibility |
|---|---|
| `ID` | Dependency-free UUID v4 (`:crypto`). |
| `Mission` | Canonical mission record; 22 statuses; `:merged` is intermediate. |
| `StateMachine` | Validated transition table; universal pause/cancel; terminal statuses have no exit; `evaluate_stop/2`. |
| `Budget` | Hard, non-negative accounting (turns/tokens/cost/attempts) + deadline; `charge/3` rejects overflow. |
| `Participant` | Provider/human/system roles + capability gating. |
| `Conversation` / `Turn` | Mission-scoped turns with `provider_message_id`, tokens, cost, latency. |
| `Handoff` / `HandoffProtocol` / `Schemas` | Versioned handoff + JSON-schema (draft-07) validation; unknown major version rejected. |
| `Claim` | Evidence-gated: `verify/2` refuses without an evidence artifact. |
| `Decision` / `GateResult` / `Event` / `Artifact` | Decisions, gate outcomes, append-only events, SHA-256 artifacts. |
| `Provider` (behaviour) + `Provider.MockOpenAI` / `Provider.MockClaude` | Bus-facing port; deterministic mocks (no network/secrets/subprocess). |
| `Store` (behaviour) + `Store.Memory` | Persistence seam; in-process impl for the slice; `Store.Ecto` is Phase B. |
| `Reconciler` | Classify findings, fingerprint-dedup, `max_rounds` bound. |
| `EvidencePackage` | Maps acceptance criteria → verified claims + passed gates; `complete?/1` gates merge. |
| `Orchestrator` | Drives the loop; every step transitions + charges budget + validates handoff + emits event. |

## The proven vertical slice

```
mission → conversation → analyze (MockOpenAI) → implement (MockClaude)
        → gate → adversarial review → reconcile → verify claims → evidence → completed
```

Key runtime properties, each covered by a test ([`apps/prismatic/test/prismatic/ai_bridge/`](../../apps/prismatic/test/prismatic/ai_bridge/)):

- **Bidirectional handoffs** with schema-validated request *and* response payloads.
- **Bounded reconciliation** — the reviewer's repeat blocking finding is deduped, so the loop converges; an ever-changing finding forces escalation to `:human_review_required` at `max_rounds` (no infinite refinement).
- **Budget enforcement** — a `max_turns: 1` mission stops before completion with a budget reason.
- **Evidence gate** — completion requires all acceptance criteria mapped to evidence and no blocking gate.
- **State ownership** — mission/events/handoffs/claims live in the `Store` (Prismatic), not the orchestrator process.
- **Fail-fast config** — a module not implementing the `Provider` port is rejected (`{:error, {:not_a_provider, _}}`).

## Verification

Proven via a standalone mix harness that compiles the **real** source files (`elixirc_paths → ai_bridge/`, deps `jason`/`ex_json_schema`/`stream_data` from the umbrella's `deps/`) and runs the committed tests:

```
26 doctests, 6 properties, 36 tests, 0 failures
```

The same tests run under the umbrella's own `mix test` once `apps/prismatic` compiles (real CI path). Handoff JSON Schemas are generated from `Prismatic.AIBridge.Schemas` into [`priv/schemas/ai_bridge/`](../../apps/prismatic/priv/schemas/ai_bridge/).

## Next (see gap analysis for full phasing)

`Store.Ecto` (restart durability) → OpenAI Responses adapter → Claude Code worktree adapter → secure archive ingestion → Oban/recovery → MCP tools → `mix ai.bridge.*` CLI → LiveView. Security: [threat model](../security/ai-collaboration-bus-threat-model.md).
