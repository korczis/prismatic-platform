# Prismatic Cognitive Runtime

**Status**: Architecture recovery (evidence-backed), 2026-06-28
**Canonical home**: [`apps/prismatic_ir_pvm/`](../../../apps/prismatic_ir_pvm/)
**Classification**: Architecture canonicalization — no rewrite, no new IR, no new VM

> 🇨🇿 **Co to je**: Prismatic Cognitive Runtime je **kompilační a exekuční pipeline**, která
> převádí záměr (mission / natural language) přes vrstvy IR až na **PVM bytecode** a ten
> vykonává ve skutečné VM se zásobníkem registrů, instruction pointerem a fetch-decode-execute
> smyčkou. Není to nový framework — je to **pojmenování a sjednocení toho, co už v repu existuje**.

> ⚠️ **Tato dokumentace odděluje realitu od aspirace.** Každé tvrzení odkazuje na `path:line`.
> Tam, kde kód je stub, je to označeno `partial`/`missing`. Žádné fabrikace.

---

## 1. Conceptual overview

Prismatic Cognitive Runtime = **IR/PVM compiler + virtual machine** pro „kognitivní" workflow
(investigace, due-diligence, OSINT, rozhodování). Místo aby LLM byl architektura, je LLM
**backend target** — jeden druh instrukce (`:mcp_call`) mezi mnoha. Runtime je deterministické
jádro; LLM/MCP jsou volané nástroje.

Reálný řetězec (ověřeno v kódu):

```
Mission / NL intent
   │  LLM.IRGenerator (LLM)  nebo  programmatic builders
   ▼
HIR.Workflow      lib/hir/workflow.ex        (intent + strategy)
   │  HIR.Compiler.compile_to_mir/1          lib/hir/compiler.ex:73
   ▼
MIR.Plan          lib/mir/plan.ex            (phases + operations + cost)
   │  MIR.Compiler.compile_to_lir/1          lib/mir/compiler.ex:47
   ▼
LIR.Case          lib/lir/case.ex            (DAG nodes/edges; wrapper of IR.Case)
   │  LIR.Case.to_ir_case/1                  lib/lir/case.ex:136
   ▼
IR.Case           lib/ir/case.ex:31          (CANONICAL declarative DAG)
   │  PVM.Compiler.compile/1                 lib/pvm/compiler.ex:46
   ▼  (Kahn topo-sort → parallel groups → register alloc → emit)
PVM.Program       lib/pvm/program.ex:41      (linear bytecode + registers + parallel_groups)
   │  PVM.Executor.execute/1                 lib/pvm/executor.ex:67
   ▼  (fetch-decode-execute loop, executor.ex:118)
Runtime state / registers / tracer / artifacts
   │  → MCP tools, PostgreSQL, ETS blackboard, graph memory
   ▼
(feedback into IR via LLM.IRGenerator refinement loop)
```

---

## 2. Document index

| Doc | Účel |
|---|---|
| [evidence-index.md](evidence-index.md) | Kompletní soubor-po-souboru evidence (path, modul, vrstva, maturita) |
| [canonical-architecture-map.md](canonical-architecture-map.md) | Vrstvy, lifecycle, compile/execute pipeline, diagramy |
| [ir-dialect-inventory.md](ir-dialect-inventory.md) | Všech ~18 IR-like reprezentací napříč repem |
| [ir-duplication-report.md](ir-duplication-report.md) | Překryvy/duplicity + doporučená akce (no risky consolidation) |
| [ir-schema-map.md](ir-schema-map.md) | HIR/MIR/LIR/IR/bytecode struktury (defstruct + pole) |
| [pvm-isa-draft.md](pvm-isa-draft.md) | PVM Instruction Set — 50 opcodů, maturita každého |
| [runtime-model.md](runtime-model.md) | Executor, scheduler, state manager, tracer, checkpoint, cost, types |
| [context-compression.md](context-compression.md) | Jak (ne)souvisí context compression s IR/PVM |
| [repl-demo-path.md](repl-demo-path.md) | Nejrychlejší viditelné demo + přesné cesty/příkazy |
| [product-definition.md](product-definition.md) | „Cognitive Runtime" jako technický produkt |
| [gap-analysis.md](gap-analysis.md) | Co chybí, aby PVM bylo plnohodnotné VM (P0-P3) |
| [validation-report.md](validation-report.md) | Spuštěné validace + výsledky |

---

## 3. The one-paragraph truth

Existuje **skutečná VM** s fetch-decode-execute smyčkou, registry, topologickým řazením a
5-stupňovou kompilační pipeline ([executor.ex:118](../../../apps/prismatic_ir_pvm/lib/pvm/executor.ex),
[compiler.ex:46](../../../apps/prismatic_ir_pvm/lib/pvm/compiler.ex)). **Ale** sémantika instrukcí
je z velké části stub: 6 z 12 core opcodů „simuluje" výsledek, 38 z 50 opcodů (kategorie A/B/C)
nemá v executoru žádný dispatch handler. Jediná end-to-end reálná instrukce je `:mcp_call`
([mcp_integration.ex](../../../apps/prismatic_ir_pvm/lib/llm/mcp_integration.ex)). Pipeline tedy
**kompiluje reálně, vykonává převážně nasimulovaně.** To je VM skeleton s funkční kompilací a
stub-backed exekucí — ne workflow-step orchestrátor přestrojený za VM.

Detaily a důkazy → ostatní dokumenty v této složce.
