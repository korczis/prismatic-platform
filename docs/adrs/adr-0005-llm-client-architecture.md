# ADR-0005: LLM Client Architecture

**Status:** Accepted
**Date:** 2025-08-23
**Authors:** Tomáš Korčák, Prismatic Core Team
**Reviewers:** Prismatic Core Team
**Supersedes:** None
**Superseded by:** None

---

## 📋 Overview

Prismatic needs a unified, BEAM-first **LLM client** that supports multiple backends, deterministic replay, and safe fallbacks.

A single abstraction must cover cloud providers and local engines, handle streaming and tool-calls, record runs for replay, and enforce cost/safety policies.

The architecture standardizes how agents talk to models: one client API, pluggable adapters, and a consistent set of capabilities (chat, JSON mode, tools, embeddings, vision, rerank). It emphasizes **observability** (telemetry for latency, tokens, cost), **reproducibility** (RunRecords for exact replay), and **safety** (redaction, rate-limits, budget caps, circuit breakers). Optional Rustler NIFs can accelerate tokenization or local inference, but every NIF must have a safe, pure-Elixir fallback.

---

## 📜 Context

Agents must run across variable environments, budgets, and privacy constraints.

Some deployments require cloud (frontier models), others require strictly local inference; some need streaming tools, others batch embeddings.

Without a unified client, each agent would embed provider-specific quirks, making behavior inconsistent, hard to test, and impossible to replay deterministically. Costs and rate limits vary; transient failures need retries; model updates can silently change outputs. We also need hardened **prompt packaging** (versioned system + user + tool schema), token accounting, and **run capture** so any interaction can be re-simulated. A decision was required to converge on a single client shape that encodes these concerns while staying Elixir/OTP-native.

---

## 🎯 Decision

Adopt a **layered LLM client** with a stable core API and swappable adapters for providers and local engines.

The client records every call as a **RunRecord** for deterministic replay and enforces policy (budgets, safety, retries).

* **Core API**: `chat/1`, `stream_chat/1`, `embed/1`, `rerank/1`, `vision/1`, with structured request/response types.
* **Adapters**: Cloud (e.g., OAI-compatible, Anthropic-compatible) and Local (e.g., llama.cpp/vLLM via port/NIF) registered via behaviours.
* **PromptPack**: Versioned prompt templates (system/role/tool schema), hashed and immutable at runtime.
* **RunRecord**: Captures prompt, params, model+version, tool schema, seeds (when supported), timings, token counts, costs, content hashes.
* **Policy & Safety**: Per-call budget caps, redaction hooks, rate limiting, retries with backoff, circuit breakers.
* **Observability**: Telemetry for latency, tokens, cache hits, retries, and streaming events; logs safe for replay.

This unifies agent behavior across environments while preserving performance, cost control, and compliance.

---

## 🔄 Alternatives Considered

A provider-specific client, a thin HTTP wrapper, or a “local-only” stance were evaluated.

All failed to meet at least one of reproducibility, flexibility, or safety requirements.

**Option A: Provider-specific SDKs per agent**

* Pros: Quick to start, access to niche features.
* Cons: Inconsistent behavior, no replay, duplication, brittle testing.
* Verdict: Rejected.

**Option B: Thin HTTP wrapper**

* Pros: Minimal code, easier maintenance.
* Cons: Pushes retries, budgets, telemetry, and replay onto every caller.
* Verdict: Rejected.

**Option C: Local-only architecture**

* Pros: Privacy, cost control, determinism (if seeds supported).
* Cons: Missing frontier-model capabilities, poorer quality on some tasks.
* Verdict: Rejected.

**Option D: Layered client with adapters (chosen)**

* Pros: One API, many engines; policy centralized; replay first-class.
* Cons: Slightly higher initial complexity.
* Verdict: Accepted.

---

## ✅ Consequences

We gain consistent APIs, replay, and policy control at the cost of more plumbing up front.

Agents decouple from providers, and ops can swap engines or policies without code changes.

**Positive outcomes:**

* Deterministic analysis via RunRecords and PromptPack hashing.
* Centralized safety: redaction, budget caps, retries, and backoff.
* Cost/latency observability and per-route rate limiting.
* Seamless fallback from cloud to local or between providers.
* Tool-call and JSON-mode normalization across engines.

**Trade-offs / risks:**

* Additional adapter work to expose provider-specific features cleanly.
* Seeded determinism may be partial where providers don’t fully support it.
* Strict schema/validation can feel rigid during prototyping.

These are acceptable; the benefits to reliability and governance outweigh the costs.

---

## 🛠 Implementation Plan

1. **Contracts & Types**

   * Define behaviours: `Prismatic.LLM.Adapter` (capabilities, request/response specs).
   * Define core types: `PromptPack`, `RunRecord`, `ToolSchema`, `Budget`, `Policy`.
   * Normalize message roles, function/tool schemas, JSON/strict modes.

2. **Core Client**

   * Implement `Prismatic.LLM.Client` orchestrating adapter selection, retries, budget checks, redaction, RunRecord capture.
   * Support both **sync and streaming** chat; standardized event stream (delta tokens, tool-calls, finish reasons).

3. **Adapters (MVP set)**

   * Cloud adapter (OAI-compatible) via Finch/Req; Anthropic-compatible adapter.
   * Local adapter via port/NIF (llama.cpp or HTTP bridge), with pure-Elixir fallback path for tokenization and mock runs.

4. **Replay & Caching**

   * Persist RunRecords (WAL → Blackboard envelope) for exact replay and audits.
   * Request de-dup cache (normalized prompt + params hash) with TTL and provenance.

5. **Policy & Safety**

   * Budget manager (per-call ceilings, per-tenant quotas).
   * Rate limiting and circuit breakers per adapter; exponential backoff + jitter.
   * Redaction hooks (PII, secrets) preflight; output classifiers optional.

6. **Observability & Tooling**

   * Telemetry events: `[:llm, :request]`, `[:llm, :stream]`, `[:llm, :retry]`, `[:llm, :budget]`, `[:llm, :error]`.
   * LiveDashboard panels: latency histograms, token/cost charts, error heatmaps.
   * Golden tests for normalization; property tests for retry/idempotency.

7. **Docs & Examples**

   * Rich `@moduledoc` for Client/Adapter/PromptPack/RunRecord with examples.
   * Safety cookbook: patterns for tools, JSON schema, and redaction.

---

## 📈 Success Metrics

* **Reliability**: P95 request success rate ≥ 99.5% (with retries) under fault injection.
* **Replayability**: 100% of calls emit valid RunRecords; replay reproduces structure and control signals.
* **Performance**: Client overhead ≤ 5% added latency vs raw HTTP; streaming first token < 250 ms over adapter baseline.
* **Cost Control**: Budget violations = 0; accurate token accounting within ±1%.
* **Coverage**: ≥ 90% of agent interactions switchable between at least two adapters without code changes.
* **Observability**: Telemetry present on 100% of LLM calls; dashboards live.

---

## 📚 References

* `SYSTEM_INSTRUCTIONS.md` — Elixir-first, safe NIF fallbacks, reproducibility.
* `DOCUMENTATION_STANDARDS.md` — `@moduledoc` and typespec rigor.
* ADR-0001 (Core System Instructions) — non-negotiables.
* ADR-0002 (Workflow) — alignment + reporting gates.
* ADR-0004 (Replay & Scoring) — RunRecord integration and audit.

---

## 📦 Appendices

* **Appendix A — Core API sketch**
  Unified request fields (model, messages, temperature, max\_tokens, json/strict, tools\[], tool\_choice, seed?, user\_meta) and normalized responses (choices, deltas, tool\_calls\[], finish\_reason, usage tokens).

* **Appendix B — PromptPack spec**
  Immutable bundle: `{version, system[], templates, vars, stop, safety, hash}`; resolved into concrete messages with a reproducible `hash_id` stored in RunRecord.

* **Appendix C — RunRecord schema**
  `{id, ts, adapter, model, model_version, prompt_pack_hash, request_params, tool_schema, seed?, usage, timings, cost, content_hash, metadata}` persisted as Blackboard envelopes for replay and audits.

* **Appendix D — Policy matrix**
  Per-tenant: max RPM/TPM, budget/day, allowed adapters, data residency flag, default fallback order (e.g., local→cloud or cloud→local).

* **Appendix E — Failure taxonomy & handling**
  Transient (timeouts, 429/503) → retry with jitter; Persistent (4xx validation) → fail fast; Circuit break on rolling error windows; emit telemetry + DLQ record if adapter errors exceed threshold.

---

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
