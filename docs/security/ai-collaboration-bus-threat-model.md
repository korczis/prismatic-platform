# AI Collaboration Bus — Threat Model

> 🇨🇿 **Účel**: Bezpečnostní model pro autonomní spolupráci LLM ↔ repozitář. Rozlišuje, co je **mitigováno v postaveném řezu** vs. **naplánováno**. Poctivost je vynucena: netvrdíme mitigaci, kterou test nedokazuje.

Boundaries (least privilege): `repository reader` · `repository writer` · `provider adapter` · `artifact store` · `orchestrator` · `MCP client` · `human operator` · `merge authority`.

| # | Threat | Mitigation | Status |
|---|---|---|---|
| T1 | **Forged / malformed handoff response** treated as valid | `HandoffProtocol.validate_response/1` (JSON-schema); unknown major version rejected; invalid enum/missing field → `{:error, {:schema_invalid, _}}` | ✅ mitigated + tested |
| T2 | **Unbounded self-refinement / cost exhaustion** | `Budget.charge/3` (hard non-negative caps) + `StateMachine.evaluate_stop/2` + `Reconciler.max_rounds`; orchestrator halts and escalates | ✅ mitigated + tested |
| T3 | **"Verified" claim without proof** | `Claim.verify/2` returns `{:error, :no_evidence}` unless an evidence artifact is referenced | ✅ mitigated + tested |
| T4 | **Artifact tampering** | `Artifact` SHA-256 content addressing; `verify/2` detects mutation | ✅ mitigated + tested |
| T5a | **Ping-pong findings** (the same finding reopening the loop forever) | `Reconciler.dedupe/2` (fingerprint set), wired in `Orchestrator.implement_review_loop/1`; bounded by `Reconciler.max_rounds` | ✅ mitigated + tested |
| T5b | **Duplicate dispatch** (the same intent sent twice to the same participant) | `Handoff.fingerprint/1` exists and is unit-tested, but **is not called by the orchestrator** — nothing currently prevents a duplicate dispatch | ⏳ modelled, not wired |
| T6 | **Calling an unsupported provider capability** | `Provider.implemented_by?/1` fail-fast at configuration; `Participant.capable?/2` consulted by `Orchestrator.dispatch/5` before every call, with participant capabilities read from the adapter's own `capabilities/0` rather than a hand-kept list | ✅ mitigated + tested |
| T7 | **Escaping a terminal state (e.g. re-running a completed mission)** | `StateMachine` terminal statuses have empty allowed set (property-tested) | ✅ mitigated + tested |
| T8 | **ChatGPT session-cookie theft / brittle UI automation** | Playwright cookie path in `scripts/chatgpt-project-sync.sh:353-484` flagged QUARANTINE (headed-only, opt-in, no CI, no stored cookies) | ⏳ documented; enforcement Phase J |
| T9 | **Malicious source archive (zip-slip, tar-slip, zip-bomb, secret exfil)** | Secure ingestion pipeline: per-member path validation, size/count/ratio caps, secret scan; reroute `downloader.ex:119-135` | ⏳ Phase E (designed, not built) |
| T10 | **Provider secret leakage** | env-var-only secrets; mocks carry none; redaction layer + no-secret-logging | ⏳ redaction is Phase C/I; slice has no secrets |
| T11 | **Prompt injection from repo files poisoning context** | context-bundle provenance + human-gated merge authority | ⏳ Phase E/G |
| T12 | **Worktree escape / out-of-scope repo writes** | WOS claim/scope + Claude Code adapter scope check | ⏳ Phase D |
| T13 | **Merge without evidence / authorization** | `EvidencePackage.complete?/1` gate + autonomy-level merge authority | ✅ gate built; ⏳ authority policy Phase F |
| T14 | **MCP tool abuse (arbitrary fs/exec)** | reuse `prismatic_mcp` role perms + `tool_contract.ex` schema + path allowlists | ⏳ Phase H |

## Honesty note

The built vertical slice runs entirely on deterministic mocks with **no network, no secrets, no subprocess, and no repository mutation**, so T10–T12 have no live attack surface in it yet. They are listed because they become real at Phases C/D/E and must be mitigated *before* those adapters are enabled — not after.
