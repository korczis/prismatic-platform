# Archiv: legacy prompt-korpus `docs/prompts/` (Cognitive OS design intent)

> 🇨🇿 **Účel**: Governed archiv zrušeného dokumentačního korpusu `docs/prompts/**` (33 skeleton
> adresářů, 66 souborů). Korpus byl v Phase 02B (2026-07-19) dispozicován dle
> [ADR-026](../../architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md): unikátní znalosti jsou
> zachovány zde, 63 redundantních šablonových souborů bylo smazáno (plná evidence:
> [deletion ledger](../../reports/prompt-system/phase-02b/08-deletion-ledger.md)).

> **Status**: HISTORICAL — nic v tomto adresáři nepopisuje současný kód.
> **Provenance**: bulk import commit `a98472df48` (2025-09-30 00:49, Tomáš Korcak; pravděpodobně
> z `~/dev/prismatic-legacy/docs/prompts/`). Obsah nebyl od importu nikdy revidován.
> **Checklist semantics**: VOID — případné checkbox značky v archivovaných souborech jsou inertní
> historický text, nikoli stavová tvrzení.
> **Validation**: `just validate-docs-prompt-corpus` (`scripts/validate-docs-prompt-corpus.sh`).

## Contents

| File | What it preserves |
|------|-------------------|
| [PROMPT-TEMPLATE.txt](PROMPT-TEMPLATE.txt) | jediná kanonická kopie generační šablony (bývalých 33 instancí `PROMPT.txt`, lišily se jen jménem modulu) |
| [agent-README.md](agent-README.md) | návrh GenServer LLM agentů (identita, persona, strategie, middleware, blackboard) |
| [kernel-README.md](kernel-README.md) | návrh primitiv „Cognitive OS": `%Plan{}`, `%Flow{}`, `%Thought{}`, `%Context{}`, DSL `defplan/defthought/defflow`, lenses |
| [kernel-protocol-README.md](kernel-protocol-README.md) | návrh 9 typeclass protokolů `Prismatic.Protocol.*` (Flowable, Composable, Reflectable, Scoreable, Mutable, Observable, Injectable, Inferable, Lensable) |

**Runtime reality check (2026-07-19)**: žádný z výše popsaných konstruktů nebyl v tomto repozitáři
implementován (viz [runtime alignment](../../reports/prompt-system/phase-02b/05-runtime-alignment.md)
— 20 z 33 domén ASPIRATIONAL, protokoly nikdy nedefinovány).

## Domain map (jediný unikátní obsah 30 smazaných README — one-liner per doména)

| doména | popis | runtime alignment (2026-07-19) |
|--------|-------|-------------------------------|
| actor | Actor system: generic abstractions for entities that act or reason independently | ASPIRATIONAL |
| actuator | Executable physical/logical responses triggered by agent plans or decisions | ASPIRATIONAL |
| agent | GenServer-based stateful LLM agents (identity, memory, context, reasoning) | MISNAMED → `PrismaticAgents.*`, `Prismatic.Agents.*` |
| blackboard | Distributed memory and queryable state storage with TTL and PubSub | CURRENT → `Prismatic.Blackboard` |
| code | AST manipulation, mutation, reflection, live patching, and generation | ASPIRATIONAL |
| crawler | Autonomous crawlers with scoring and analysis strategies | PARTIALLY_CURRENT → `Prismatic.Crawler.*` |
| executor | Flow + task + plan + strategy executor engine | ASPIRATIONAL |
| interpreter | Interpreter engines for flows, logical languages, AST trees | ASPIRATIONAL |
| kernel | Foundational primitives of the Cognitive OS | MISNAMED → `PrismaticKernel` app |
| kernel/protocol | Core typeclass-style protocols | ASPIRATIONAL |
| live | LiveView interfaces: flow designers, timeline viewers, training GUI | MISNAMED → `PrismaticWeb.*` |
| llm | LLM orchestration, prompt composition, multi-client abstraction | CURRENT → `Prismatic.LLM` (82 souborů) |
| model | Shared domain-specific models (personality, memory, behavior, schema) | ASPIRATIONAL |
| nlp | NLP processing: annotation, fallacy detection, scoring, context modulation | ASPIRATIONAL |
| observer | Generic event, state, or metric observer | ASPIRATIONAL |
| orchestrator | High-level coordination of agents, plans, and simulation flows | CURRENT → `Prismatic.Orchestrator` (64 souborů) |
| persona | Trait collections, generators, style-aware profiles | ASPIRATIONAL |
| planner | Scenario planner composing/adapting/mutating plans | ASPIRATIONAL |
| reactor | Reactive logic responding to events, stimuli, blackboard changes | ASPIRATIONAL |
| reasoning | Cog, Prolog, and hybrid logic/inference evaluation | PARTIALLY_CURRENT → `Prismatic.Reasoning.*` |
| runtime | Supervision trees, runtime registry, background processes | PARTIALLY_CURRENT → `Prismatic.Runtime.*` |
| runtime/registry | Tracking and dynamic naming of agents, plans, traits | ASPIRATIONAL |
| runtime/telemetry | Hooks and metrics for runtime monitoring | CURRENT → `Prismatic.Runtime.Telemetry` |
| scheduler | Timing/orchestration of cognitive cycles, plans, agent execution | ASPIRATIONAL |
| scoring | Metric evaluation, trait scoring, profile modeling, trust/conflict mapping | CURRENT → `Prismatic.Scoring` (top only) |
| scoring/matrix | Trait interaction matrices and synergy/antagonism models | ASPIRATIONAL |
| scoring/prediction | Trait trajectory, psychological forecasting, adaptive intervention | ASPIRATIONAL |
| seeder | Composable, protocol-based data ingestion and transformation | ASPIRATIONAL |
| simulation | Annihilation scenarios, interactive trainers, cognitive simulators | ASPIRATIONAL |
| strategy | Manipulation, defense, learning, decision-making strategies | ASPIRATIONAL |
| stream | Real-time annotations, feedback loops, streaming to LiveView/UI | ASPIRATIONAL |
| task | Cognitive or operational unit of work executable by agents or flows | ASPIRATIONAL |
| util | Generic helper functions, macro utilities, DSL helpers, type guards | PARTIALLY_CURRENT → `Prismatic.Util.CSV` |

## Lifecycle & process (ADR-026)

- Stavy: `ACTIVE | SPECIFICATION | HISTORICAL | DEPRECATED | GENERATED | ARCHIVED`; vše zde je
  `HISTORICAL`.
- **Přidání do archivu**: pouze soubory s hlavičkou `Status: HISTORICAL` + provenance + disclaimer;
  poté `just validate-docs-prompt-corpus` musí projít.
- **Odstranění z archivu**: přes deletion ledger v příslušné phase-report složce.
- **Aktivní prompt artefakty** patří výhradně do `.aiad/prompts/` dle
  [ADR-025](../../architecture/adr/ADR-025-aiad-prompt-artifact-contract.md); `docs/prompts/` nesmí
  být znovu vytvořen (validátor to blokuje).
