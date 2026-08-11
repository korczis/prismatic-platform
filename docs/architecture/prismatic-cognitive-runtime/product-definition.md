# Product Definition — Prismatic Cognitive Runtime

> 🇨🇿 Technická produktová definice (ne marketing). Odvozeno z reálného kódu, ne z aspirací.

## What it is

Prismatic Cognitive Runtime je **kompilátor + virtuální stroj pro kognitivní workflow**:
deklarativní záměr (mission / NL) se kompiluje přes IR vrstvy (HIR→MIR→LIR→IR) do **PVM bytecode**
a vykonává ve VM s registry, instruction pointerem, schedulerem, tracerem, checkpointy a cost
modelem. LLM volání jsou **instrukce** (`:mcp_call`), ne řídicí vrstva.

Jádrová teze: **„LLM je backend target, ne architektura."** Determinismus, traceability a
cost-awareness pochází z VM; inteligence z LLM/MCP nástrojů volaných jako instrukce.

## What it is NOT

- **Není to agent framework** typu „LLM smyčka s tools" — má skutečný compiler a bytecode ISA.
- **Není to prompt-engineering knihovna** — prompt je vstup do generace IR, ne produkt.
- **Není to workflow engine** typu YAML-DSL — `Orchestrator.Workflow` (YAML) je *jiná*, oddělená vrstva; cognitive runtime je instruction-level VM.
- **Není to (zatím) plně funkční execution engine** — 38/50 opcodů a 6/12 core handlerů jsou stub/missing (viz [gap-analysis.md](gap-analysis.md)). Je to **VM skeleton s funkční kompilací**.

## Target users

- **Intelligence/DD analytici** — deklarativní mise → deterministická, trasovatelná exekuce s cost odhadem.
- **Platform engineers** — IR jako stabilní mezivrstva mezi NL/agenty a heterogenními nástroji (OSINT, formal verification, storage).
- **Compliance/audit** — každá exekuce má tracer, audit trail, provenance na IR úrovni.

## Technical differentiation

| Vs. | Rozdíl Prismatic Cognitive Runtime |
|---|---|
| Agent frameworks (LangChain/AutoGPT) | Skutečný IR + bytecode + dispatch loop místo ad-hoc LLM smyčky; cost model a topo-sort při kompilaci |
| Prompt engineering | Prompt → generovaný IR (validovaný, lintovaný, serializovaný), ne ručně laděný řetězec |
| Workflow engines (Airflow/Temporal) | Instruction-level VM s registry a parallel groups, ne jen DAG task scheduler; LLM/MCP jako první-třídní instrukce |
| Compiler/runtime architektury | Doménově kognitivní (evidence, hypothesis, belief network jako IR primitiva), ne general-purpose |

## Relation to LLMs

LLM se objevuje na **dvou** místech, obě jako *služba*, ne architektura:
1. **Generace IR**: `LLM.IRGenerator` (NL → IR.Case, refinement loop). Volitelné — existují i programmatic builders (`LLM.OsintIRGenerator`).
2. **Exekuce**: instrukce `:mcp_call` → `LLM.MCPIntegration` (JSON-RPC na MCP server).

Mezi tím je runtime deterministické. To je klíčový diferenciátor: **LLM je vyměnitelný backend target.**

## What can be demoed NOW

- **Decision Runtime Pipeline** (`/hub/dd/decisions/runtime`) — 10-stage trace, µs timings, verdict. Reálné, bez seedů. → [repl-demo-path.md](repl-demo-path.md) Demo A.
- **LLM-PVM REPL** (`/admin/llm-pvm-repl`) — IR JSON + token savings + macro expansion (partial).
- **MCP tools** (`ir.execute`, `pvm.compile`, `pvm.trace`) — programmatic.
- **Compile pipeline** — `IR.Case → PVM.Program` end-to-end (bytecode reálně vzniká).

## What requires GLUE (hodiny–dny)

- Wire `PVM.MCPBridge` (Cat A/B handlery) do executor dispatch → odemkne ~22 IO/parsing opcodů.
- Fix tenant context v `prismatic_ir_pvm_web` → zprovozní `/workflows` `/executions` UI.
- `mix pvm.status` task (architecture status surface) — Phase 12, chybí ekvivalent.
- Oprava doc drift (`prismatic_ir_pvm_web/CLAUDE.md` fabrikované routy).

## What requires RESEARCH (týdny+)

- Reálné sémantiky core opcodů (read_data/transform/aggregate/branch/assert) místo simulace.
- Provenance/uncertainty **skrz** IR→PVM kompilaci (dnes stripped).
- Token-aware IR komprese pro live LLM context (dnes neexistuje).
- Deterministická bytecode stabilita + versioning + disassembler/replay.

## One-line positioning

> **Prismatic Cognitive Runtime**: deterministický IR/bytecode VM pro kognitivní mise, kde
> LLM je instrukce — ne pilot. Dnes: silná kompilace, demonstrovatelný trace, stub-backed exekuce.
