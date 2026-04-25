# `.aiad/` — Directory Structure & Purpose

The AIAD (AI-Assisted Development) layer is the **canonical source** for all
Claude / Gemini / GPT‑driven tooling on Prismatic. The shallower `.claude/`
tree mostly delegates here via symlinks (e.g. `.claude/commands/*.cmd.md` →
`.aiad/commands/*.cmd.md`).

If you only read one file in this tree, read [`README.md`](README.md). For
the full searchable agent + command + skill cross-reference, read
[`AI-TOOLING-INDEX.md`](AI-TOOLING-INDEX.md).

## Directory map

### Core registries (must-read)

| Path | What lives here |
|---|---|
| `agents/` | **1,091 `.agent.md` files** across 6 sub-trees. The `.aiad/agents/` tree is the authoritative agent definition source; `.claude/agents/` is a legacy organizational shell. Subtrees: `meta-evolution/`, `osint/`, `quantum-security/`, `templates/`, `transcendent-architecture/`, `backups/`. Cross-listed in [`../.claude/AGENT_REGISTRY.md`](../.claude/AGENT_REGISTRY.md). |
| `commands/` | **230 `.cmd.md` files** — atomic, deterministic operations (e.g. `/deploy`, `/fix`, `/test`). Most `.claude/commands/*.cmd.md` are symlinks back here. Cross-listed in [`../.claude/COMMAND_REGISTRY.md`](../.claude/COMMAND_REGISTRY.md). |
| `doctrine/` | **9 platform-wide invariants**: NMND (No Mercy No Doubts), ARCHER SUPREME, NWB (No Way Back), Nabla Infinity, Destruction Ecosystem, Addiction Preservation, etc. These are non-overrideable rules every agent + skill must respect. |
| `policies/` | **70 enforcement policies** — quality gates, performance benchmarks, security rules, deployment doctrines, license compliance. Each policy is a contract every commit must satisfy. |
| `prompts/` | **9 reusable system-prompt templates** for use as MCP prompts or agent system messages. |

### Runtime + execution

| Path | Purpose |
|---|---|
| `adapters/` | LLM backend adapters (Claude / GPT / Gemini / Ollama / OpenRouter / local). Selected per-call via `aiad_llm_backends.json`. |
| `api/` | API specifications for the AIAD HTTP gateway (port 4004). |
| `bin/` | Executable scripts invoked by hooks + CI. |
| `bridge/` | Multi-LLM orchestration glue — routes a single prompt across providers, picks best response. |
| `coordination/` | Multi-agent coordination primitives (Blackboard, message bus, lock manager). |
| `flows/` | Long-running workflow definitions (vs single-shot commands). |
| `hooks/` | AIAD-specific git/session hooks (called by `.githooks/`). |
| `integration/` | Adapters into 3rd-party services (GitLab, GitHub, Linear, etc.). |
| `interfaces/` | Behaviour contracts every agent / command must implement. |
| `orchestration/` | The orchestration engine that drives `/orchestrate` and `/mycelialize`. |
| `pipelines/` | Multi-stage workflow templates (build → test → review → deploy). |
| `protocols/` | Inter-agent communication protocols. |
| `providers/` | LLM provider configurations + auth bootstrapping. |
| `tooling/` | Common helpers for agent/command authoring. |
| `tools/` | Cross-cutting utilities (search, format, scaffolding). |
| `workflows/` | Higher-level workflow definitions referenced by `commands/` + `skills/`. |

### Knowledge + ontology

| Path | Purpose |
|---|---|
| `knowledge/` | Curated platform knowledge graph (entity types, relationships, source-of-truth definitions). |
| `knowledge-chunks/` | Pre-chunked knowledge for RAG retrieval. |
| `ontology/` | Type system + invariant definitions across domains. |
| `taxonomies/` | Categorical classifications used by registries + reports. |
| `domains/` | Per-domain knowledge bundles (DD, OSINT, M&A, CER). |
| `examples/` | Reference implementations of skills + agents. |
| `schemas/` | JSON Schemas for every registry + manifest format. |
| `specifications/`, `specs/` | Technical specifications referenced by docs + tests. |
| `templates/` | Skill/agent/command boilerplate generators. |
| `philosophy/` | Higher-order doctrinal essays + design rationale. |

### Evolution + learning

| Path | Purpose |
|---|---|
| `evolution/` | Long-running self-improvement runs (genetic algorithm output, fitness scores). |
| `evolution-engines/` | The genetic / mendelian / mycelial evolution engines. |
| `evolution-reports/` | Per-cycle reports of evolution outcomes. |
| `genetic-library/` | Crossover / mutation operators + lineage records. |
| `meta-evolution/` | Evolution applied to the evolution system itself. |
| `self-optimization/` | Self-tuning runtime parameters (cache sizes, parallel-agent limits, etc.). |
| `session-learning/` | Per-session pattern extraction → memory. |
| `transcendent-integration/` | Highest-tier orchestration + meta-coordination experiments. |
| `turbo/` | Latency-optimised parallel-execution presets. |
| `infinite-activation/` | Long-tail activation experiments. |
| `intelligence-amplification/` | Ensemble + delegation strategies for amplifying agent capability. |

### Governance + observability

| Path | Purpose |
|---|---|
| `audit/` | Audit-trail formats + retention policies. |
| `dashboard/`, `dashboards/` | Live + reports dashboards (consumed by `/aiad-dashboard`). |
| `evidence/` | Evidence files backing platform claims (NCLB doctrine). |
| `incidents/` | Past incidents + post-mortems. |
| `metrics/` | Metric definitions + aggregation rules. |
| `monitoring/` | Runtime monitoring configs (alerts, thresholds, escalation). |
| `phase-reports/` | Per-phase progress reports. |
| `quality/` | Quality-gate definitions (per-pillar). |
| `registries/` | Static registries (entity types, skill catalog snapshots, etc.). |
| `reports/` | Generated reports (quality, evolution, security). |
| `tamper_guard/` | Integrity guards for the doctrine + policy files. |

### Languages + IR

| Path | Purpose |
|---|---|
| `ir-pvm/` | Prismatic Virtual Machine intermediate representation. |
| `languages/` | Per-language bindings (Elixir, Python, Rust, Lean). |
| `logic/` | First-order + modal logic helpers used by `/prolog` and `/mendelize-formal`. |
| `prolog/` | Prolog rule files referenced by `/prolog` skill. |
| `models/` | Statistical / ML model snapshots used by AIAD scoring. |
| `manifests/` | Build manifests + capability declarations. |
| `invariants/` | Invariant assertions checked by every doctrine pillar. |
| `patterns/` | Reusable design patterns (catalogued by name). |
| `frameworks/` | Higher-level framework bundles. |
| `network/` | Network topology + cluster manifests. |

### Special / sandbox / experimental

| Path | Purpose |
|---|---|
| `agents-sandbox/` | Experimental agent prototypes (not production). |
| `commands-sandbox/` | Experimental command prototypes. |
| `workflows-sandbox/` | Experimental workflows. |
| `blitzkrieg/` | Rapid-fire automation modes. |
| `bootstrap/` | First-run platform bootstrap scripts + seeds. |
| `automation/` | Cron-style automation entry points. |
| `scripts/` | One-off operational scripts. |
| `sandbox/` | Generic sandbox area. |
| `sync/` | Cross-tree sync utilities (`.claude/` ↔ `.aiad/`). |
| `universal/` | Cross-domain shared assets. |

### Documentation

| Path | Purpose |
|---|---|
| `docs/`, `documentation/` | Long-form prose docs. |
| `guides/` | Step-by-step guides for common workflows. |
| `fragments/` | Reusable doc fragments for inclusion. |

### Storage / state

| Path | Purpose |
|---|---|
| `agent-snapshots/` | Persisted snapshots of long-running agents. |
| `lib/` | Shared library code referenced by agents/commands. |
| `tests/`, `test/` | Tests for AIAD-side behaviour. |

## Top-level files

| File | What it is |
|---|---|
| `README.md` | Entry-point human doc — start here. |
| `AI-TOOLING-INDEX.md` | Cross-reference of every agent / command / skill / policy. |
| `aiad_runtime_policy.json` | Runtime policy: which agents may run in parallel, max recursion depth, etc. |
| `aiad_llm_backends.json` | Provider routing (which backend for which task class). |
| `aiad_gemini_bootstrap_prompt.txt` | First-run system prompt for Gemini-backed agents. |
| `agent-lineage.json` | Genetic lineage of every evolved agent. |
| `cross-references.json` | Pre-computed graph of agent ↔ command ↔ skill references. |
| `statistics.json` | Live counts (regenerated by `mix prismatic.stats.validate`). |
| `registry.schema.json` | JSON Schema for all registry files. |
| `contract.sha256` | Hash anchor for the doctrine integrity guard. |
| `export.json` | Last full export of the AIAD state. |

## Sister tree: `.claude/`

| `.claude/` path | Relationship to `.aiad/` |
|---|---|
| `.claude/agents/` | **Legacy organizational shell** — most agent dirs are empty. Real agents are in `.aiad/agents/`. The `.claude/` tree is being phased out. |
| `.claude/commands/` | Mostly **symlinks** to `.aiad/commands/*.cmd.md`. A few `.md` legacy files remain. |
| `.claude/skills/` | **Owned by `.claude/`** — Claude Code skills format (`.claude/skills/<name>/SKILL.md`). Not duplicated in `.aiad/`. See [`../.claude/SKILL_REGISTRY.md`](../.claude/SKILL_REGISTRY.md). |
| `.claude/quality-dna/` | Per-app quality state files (auto-generated, not authored). |
| `.claude/session-context/` | Per-session conversation memory. |
| `.claude/hooks/` | Claude Code session hooks (separate from AIAD hooks here in `.aiad/hooks/`). |
| `.claude/workflows/` | Claude Code workflow definitions (parallel to `.aiad/workflows/`). |
| `.claude/AGENT_REGISTRY.md` | Cross-reference into `.aiad/agents/`. |
| `.claude/COMMAND_REGISTRY.md` | Cross-reference into `.aiad/commands/`. |
| `.claude/SKILL_REGISTRY.md` | Cross-reference of `.claude/skills/`. |
| `.claude/KNOWLEDGE_INDEX.md` | Top-level platform doc graph. |

## Where to look first

| If you want… | Read this |
|---|---|
| To invoke an agent / command / skill | `../.claude/COMMAND_REGISTRY.md`, `../.claude/SKILL_REGISTRY.md`, `../.claude/AGENT_REGISTRY.md` |
| To understand the doctrine | `doctrine/no-mercy-no-doubts.doctrine.md`, `doctrine/archer-supreme.doctrine.md`, `doctrine/nabla-infinity.doctrine.md` |
| To author a new agent | `templates/`, `examples/`, `schemas/` |
| To author a new command | `commands/` (read 3–4 existing files for the pattern) |
| To author a new skill | `../.claude/skills/_template.md` (or any existing SKILL.md) |
| To wire a new policy | `policies/` and re-run `mix check.doctrines` |
| To understand evolution runs | `evolution-reports/`, `phase-reports/` |
