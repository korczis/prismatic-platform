# AI Collaboration Bus — Current State (Discovery Audit)

> 🇨🇿 **Účel dokumentu**: Evidence-based inventura existující topologie pro integraci Claude Code ↔ OpenAI ↔ Prismatic **před** návrhem architektury. Každé tvrzení je podloženo `file:line` ověřeným v repozitáři. Machine-readable verze: [`ai-collaboration-bus-inventory.json`](./ai-collaboration-bus-inventory.json).

**Repository commit audited**: `dfac48493d` · **Date**: 2026-07-15 · **Method**: 4 parallel read-only Explore agents + direct recon.

---

## 1. Provider / OpenAI layer — REUSE

- **Canonical contract exists**: `Prismatic.LLM.ProviderBehaviour` ([`provider_behaviour.ex:1`](../../apps/prismatic/lib/prismatic/llm/provider_behaviour.ex)) — `chat/1`, `stream/1`, `embed/1`, `health_check/0`, and `execute/2` wrapping every call in telemetry (`[:prismatic, :llm, :provider, :start|:stop]`) + error normalization. Adapters in `adapters/`, registered in `Prismatic.LLM.ProviderRegistry`.
- **Correction to the mission premise** — there is **no deprecated Assistants path to remove**. A grep across `apps/**/*.ex` finds **zero** occurrences of `/v1/assistants`, `/v1/responses`, `OpenAI-Beta`, or `vector_stores`. Only `POST /v1/chat/completions` is used ([`openai_adapter.ex:64`](../../apps/prismatic/lib/prismatic/llm/adapters/openai_adapter.ex), [`clients/openai.ex:34`](../../apps/prismatic/lib/prismatic/llm/clients/openai.ex)). **The real gap is the absence of a Responses adapter, not deprecated code in use.**
- **Secrets**: env-var only (`config/runtime.exs:420-424`); dev config has `sk-...`-shaped placeholder fallbacks (low-severity smell).
- **Resilience present but unwired**: per-model circuit breaker + retry live under the ChatGPT-bridge namespace ([`bridges/chatgpt/circuit_breaker.ex:1`](../../apps/prismatic/lib/prismatic/llm/bridges/chatgpt/circuit_breaker.ex)) and are **not** applied by `execute/2`. Cost tracking (`Prismatic.LLM.CostTracker`) likewise sits outside `execute/2`.

## 2. Conversation model — EXTEND / consolidate

- `StackConversation` ([`stack_conversation.ex`](../../apps/prismatic_claude/lib/prismatic_claude/stack_conversation.ex)) is a **single global dev-reasoning stack** (GenServer + ETS), not a multi-participant conversation store → **not reusable** for missions.
- **Split-brain**: `llm_conversations/threads/turns` DDL exists twice (`prismatic_web` migration `20250929000506` **and** `prismatic` migration `20250928235946`), plus an orphaned, better-designed schema (`prismatic_web` migration `20251107122708`) with **no** Ecto modules binding it.
- **`provider_message_id` is absent from every existing turn model** (grep: zero hits) — a concrete missing field the new model must add.

## 3. Orchestration / durability — `prismatic` app owns it

- **Oban 2.23** runs on **`Prismatic.Repo`** (`config/config.exs:200-238`). Durable run/task lifecycle patterns already exist (`Prismatic.Societies.SocietyRun`, `Prismatic.Agents.Schema.AgentExecution`).
- `prismatic_agents.MissionOrchestrator` is **ETS-only** (not restart-durable) — a coordination facade to wrap, not the state owner.
- **MCP**: tools are added via the `__mcp_tools__/0` convention + JSON-schema `tool_contract.ex` + role-based permissions (`orchestrator | specialist | auditor`).
- **`PrismaticClaude.Repo` is a null-object stub** ([`repo.ex`](../../apps/prismatic_claude/lib/prismatic_claude/repo.ex)) — `prismatic_claude` declares `ecto`/`oban` deps but has **no wired DB**. The primary durable Repo is `Prismatic.Repo`; migrations live at `apps/prismatic/priv/repo/migrations/`.

## 4. Bridge / packaging / archive tooling

- `chatgpt_bridge.ex` is a **standard OpenAI REST client (KEEP)** — no cookies, no browser.
- **`pack-sources.sh` is a strong deterministic packer (REUSE)**: sorted members, pinned mtime, SHA-256 manifest, git-tracked-only sourcing, post-pack secret-scrub that fails on `.env`/`*.pem`/`id_rsa`/`kubeconfig`.
- **One genuinely unsafe path**: `scripts/chatgpt-project-sync.sh:353-484` Playwright method injects a `__Secure-next-auth.session-token` **session cookie** into `chat.openai.com` → **QUARANTINE**.
- **No safe archive-ingestion pipeline exists** (build-new). `downloader.ex:119-135` extracts remote archives with `unzip -o` / `tar -xzf` and **no path-traversal validation** (zip-slip/tar-slip risk).

---

**Conclusion → canonical owner**: the **`prismatic` app** (real `Prismatic.Repo` + Oban + existing durable-run patterns), with provider logic reused via `ProviderBehaviour` and tools surfaced through `prismatic_mcp`. See [gap analysis](./ai-collaboration-bus-gap-analysis.md) and [architecture](./ai-collaboration-bus.md).
