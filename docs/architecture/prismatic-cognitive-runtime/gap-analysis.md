# Gap Analysis — Prismatic Cognitive Runtime

> 🇨🇿 Co chybí, aby PVM bylo plnohodnotné VM-like runtime. Priority: **P0** blocker · **P1**
> important · **P2** polish · **P3** future research. Vše evidence-backed.

## P0 — Blockers (runtime není reálně exekuční bez nich)

| ID | Gap | Důkaz | Akce |
|---|---|---|---|
| G-CORE | 6/12 core opcodů simuluje (`read_data`/`transform`/`aggregate`/`write_data`/`branch`/`assert`) | executor.ex:194,219,245,267,294,416 | Implementovat reálné handlery; `branch` evaluovat podmínku místo `true` |
| G-DISPATCH | 38/50 opcodů (Cat A/B/C) bez executor dispatch → runtime `{:error, "Unknown opcode"}` (executor.ex:185) | instruction.ex:78-118 vs executor.ex:171 | Buď wire handlery, nebo opcody označit `@experimental` a vyřadit z compileru |
| G-BRIDGE | `PVM.MCPBridge` (Cat A/B impl) **není volán z executoru** — orphaned | mcp_bridge.ex existuje; executor.ex dispatch ho nevolá | Propojit dispatch → MCPBridge (odemkne ~22 opcodů reálně) |

## P1 — Important (VM funguje, ale nedůvěryhodně / neúplně)

| ID | Gap | Důkaz | Akce |
|---|---|---|---|
| G-PROV | Provenance/uncertainty stripped při IR→PVM kompilaci | IR.Node/PVM.Instruction nemají confidence; IR.Evidence/Hypothesis side-channel | Přidat `confidence`/`evidence_ref` do instruction metadata, nést skrz compile |
| G-COMP | Context compression NENÍ wired do live pipeline; Level-4 PVM opaque, no disassembler | compression_pipeline.ex:597 stub; žádný PVM disassembler | Rozhodnout: je „context compression" produkt? Pokud ano → wire + replay |
| G-TYPES | TypeSystem existuje, ale není vynucen v exekuci | type_system.ex implemented; executor neověřuje register types za běhu | `validate_register_types/2` zapojit do dispatch |
| G-TEST | 100% coverage cíl, ale kryje stub cesty (simulované handlery) | mix.exs:23 `minimum_coverage: 100`; executor testy ověřují status, ne sémantiku | Přidat sémantické testy reálných handlerů (po G-CORE) |
| G-WEB | `prismatic_ir_pvm_web` `/workflows` `/executions` vždy prázdné (random UUID tenant) | workflow_live/index.ex:215-216 | Real tenant context z session/auth |

## P2 — Polish (UX, dokumentace, discoverability)

| ID | Gap | Důkaz | Akce |
|---|---|---|---|
| G-DOCDRIFT | `prismatic_ir_pvm_web/CLAUDE.md` claimuje neexistující routy `/ir-pvm*` + `IrPvmLive` | router nemá tyto routy; modul neexistuje | Opravit/smazat fabrikovanou doc sekci |
| G-STATUS | Žádný `mix pvm.status` / `ir.status` task | jen pvm.baseline/benchmark/estimate | Přidat status task (Phase 12 kandidát) |
| G-NAMING | Pojmové kolize: `IR.Packet` (=Internal Routing), `Orchestrator.Workflow` vs `HIR.Workflow`, `Canonical.IRCase` vs `IR.Case` | viz ir-duplication-report.md | Rename (po grepu callerů + testy) — samostatná mise |
| G-LIRSHIM | LIR→PVM jde přes `IR.Case` shim, ne nativně | lir/case.ex:136 | Nativní LIR→PVM compile, retire shim |

## P3 — Future research

| ID | Gap | Akce |
|---|---|---|
| G-DETERM | Deterministická sémantika napříč běhy (replay/determinism verification jen claimed v Traceru) | Formalizovat + ověřit |
| G-STABLE | Bytecode stability + versioning (žádná verze ISA, žádná backward-compat politika) | Definovat ISA verzování |
| G-DEBUG | Debugger / step-through (REPL má `pvm.step` MCP tool, ale ne plný debugger UI) | Vizuální debugger |
| G-LEARN | Learning loop / adaptivní optimalizace (roadmap, ne kód) | Research |

## Dimenze hodnocení (prompt Phase 11)

| Dimenze | Stav | Skóre |
|---|---|---|
| Formal ISA completeness | 12/50 opcodů reálných | 2/5 |
| Deterministic semantics | loop deterministický; handlery simulují | 2/5 |
| Type system completeness | bohatý, nevynucený | 3/5 |
| Test coverage | vysoké %, ale stub-backed | 3/5 |
| Bytecode stability | žádné versioning | 1/5 |
| Runtime observability | Tracer + telemetry solidní | 4/5 |
| Debugger support | pvm.step MCP, žádné UI | 2/5 |
| REPL maturity | /admin/llm-pvm-repl partial | 3/5 |
| Versioning | struct `version` pole; žádná ISA verze | 2/5 |
| Backward compat | nedeklarováno | 1/5 |
| Schema validation | IR.Validator silný | 4/5 |
| Documentation | tato složka + prismatic_ir_pvm/CLAUDE.md | 3/5 (po této misi) |
| Public API | MCP 19 tools | 4/5 |
| Examples | LlmPvm.Examples + IR generators | 3/5 |
| Benchmarks | pvm.benchmark/baseline | 4/5 |

## Doporučené pořadí prací

1. **G-BRIDGE** (P0, nejvyšší leverage — wire existující MCPBridge → +22 opcodů reálně, malé glue).
2. **G-CORE** (P0 — reálné core handlery; bez nich je exekuce simulace).
3. **G-WEB** (P1 — fix tenant → zprovozní UI demo surface).
4. **G-DOCDRIFT + G-STATUS** (P2 — levné, zvyšují důvěryhodnost; Phase 12 scope).
5. **G-PROV / G-COMP** (P1/research — strategické rozhodnutí o produktu).
