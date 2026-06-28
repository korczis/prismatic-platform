# PVM ISA Draft — Prismatic Virtual Machine Instruction Set

> 🇨🇿 **Evidence-based** ISA draft. Opcody nejsou vymyšlené — odvozeny z `PVM.Instruction`
> (`lib/pvm/instruction.ex:85`, typ `op` :65-118) a dispatch tabulky executoru
> (`lib/pvm/executor.ex:171`). Maturita: `implemented` (má dispatch + reálné chování),
> `simulated` (má dispatch, ale stub tělo), `defined` (opcode existuje + validace, ale BEZ dispatch handleru).

## Instruction format

```elixir
%PVM.Instruction{op: atom, id: string, node_id: string,
                 args: map, inputs: [reg], outputs: [reg], metadata: map}
```

Operandy = klíče do `PVM.Program.registers`. Stav: handler čte `inputs` registry, zapisuje `outputs`.
Trace: každá instrukce emituje `PVM.Tracer` step_trace. Failure: handler → `{:error, reason}`
přeruší `execute_loop`.

## Category: CORE (11+1) — `instruction.ex:65-76`, dispatched `executor.ex:171`

| Mnemonic | Účel | Operands | Maturita | Důkaz |
|---|---|---|---|---|
| `read_data` | Fetch z external source (IR `:input`) | args.source → out reg | **simulated** (`"simulated_data_#{id}"`) | executor.ex:194 |
| `transform` | Process přes fn/agent | in regs → out reg | **simulated** | executor.ex:219 |
| `aggregate` | Combine vstupy | in regs → out reg | **simulated** | executor.ex:245 |
| `write_data` | Persist / side effect | in reg → sink | **simulated** | executor.ex:267 |
| `write_output` | Finální výstup | in reg → output | implemented | executor.ex |
| `branch` | Podmíněný skok | args.condition | **simulated** (vždy `true`) | executor.ex:294 |
| `call_tool` | Volání MCP tool | args.tool | **simulated** (jen `mcp_enabled:true`, jinak stub) | executor.ex:310 |
| `mcp_call` | Volání MCP serveru | node metadata tags | **implemented** (JSON-RPC HTTP) | executor.ex:334 → mcp_integration.ex |
| `parallel_begin` | Start paralelní skupiny | group id | implemented | executor.ex |
| `parallel_end` | Konec paralelní skupiny | group id | implemented | executor.ex |
| `log` | Audit log | args.message | implemented | executor.ex |
| `assert` | Runtime assertion | args.condition | **simulated** (vždy projde) | executor.ex:416 |

> Jediná end-to-end reálná instrukce s externím efektem: **`mcp_call`**. Ostatní core handlery
> simulují. `branch`/`assert` mají hardcoded výsledek → deterministické, ale ne sémanticky funkční.

## Category A: IO / CRAWLING (12) — `instruction.ex:78-90` — **defined, NO executor dispatch**

`http_fetch`, `browser_script`, `pagination`, `rate_limit`, `proxy_rotate`, `session_manage`,
`download_file`, `upload_data`, `websocket_connect`, `api_auth`, `retry_logic`, `timeout_handle`

- Mají `@type op` zápis + `validate_op_specific/1` + popis, ale `dispatch_instruction_impl/3` je nemá → runtime `{:error, "Unknown instruction opcode"}`.
- Částečně implementovány v **odpojeném** `PVM.MCPBridge` (`lib/pvm/mcp_bridge.ex`): `execute_browser_script/2` (:133, real puppeteer), `execute_http_fetch/2` (:84, Req fallback raises — HTTPoison není dep), `execute_parse_html/2` (:301, Floki real). **MCPBridge ale není volán z executoru** → orphaned.

## Category B: EXTRACTION / PARSING (10) — `instruction.ex:91-100` — **defined, NO dispatch**

`parse_html`, `extract_pattern`, `normalize_entity`, `json_transform`, `csv_parse`,
`xml_extract`, `pdf_extract`, `image_ocr`, `validate_format`, `schema_validate`

- Stubs v MCPBridge: `xml_extract`→`{extracted: []}` (:435), `pdf_extract`→`{text: ""}` (:457), `image_ocr`→`{text: "", confidence: 0.0}` (:477), `json_transform` „would use JMESPath" (:390).

## Category C: SESSION CONTEXT (17) — `instruction.ex:101-118` — **defined, NO dispatch**

`session_start`, `session_end`, `file_create`, `file_modify`, `file_delete`, `ticket_create`,
`ticket_complete`, `ticket_update`, `quality_check`, `test_run`, `benchmark`, `git_commit`,
`git_push`, `record_decision`, `squad_deploy`, `squad_aggregate`, `external_issue_tracking`

- Plně specifikované (validace + popis), ale bez exekučních handlerů a bez compiler cesty, která by je emitovala (`map_node_kind_to_op/1` mapuje jen 6 core opcodů).

## Functional grouping (požadované prompt kategorie → reálné opcody)

| Prompt kategorie | Reálné opcody | Maturita |
|---|---|---|
| control flow | `branch`, `parallel_begin`, `parallel_end` | branch simulated; parallel impl |
| data flow | `read_data`, `transform`, `aggregate`, `write_data`, `write_output` | simulated (kromě write_output) |
| context operations | `session_start/end` (Cat C) | defined |
| evidence operations | — (žádný opcode; evidence žije v IR.Evidence side-channel) | missing |
| graph operations | — (graf přes IR.Case/GraphMemory, ne opcody) | n/a |
| LLM operations | `mcp_call`, `call_tool` | mcp_call implemented |
| tool operations | `call_tool`, Cat A/B | partial/defined |
| compression operations | — (compression mimo PVM, viz context-compression.md) | missing |
| verification operations | `assert`, `quality_check`/`test_run` (Cat C) | assert simulated; Cat C defined |
| tracing operations | `log` + PVM.Tracer (mimo ISA) | implemented |
| state/checkpoint operations | PVM.Checkpoint (mimo ISA — runtime, ne opcode) | implemented |
| error/recovery operations | `retry_logic`, `timeout_handle` (Cat A) | defined |
| orchestration operations | `squad_deploy`, `squad_aggregate` (Cat C) | defined |
| output/artifact operations | `write_output`, `file_create` (Cat C) | write_output impl; Cat C defined |

## ISA verdict

- **Reálná ISA**: 12 core opcodů s dispatch loopem, registry, instruction pointer → **je to skutečná VM ISA**, ne workflow DSL.
- **Specifikovaná, neimplementovaná ISA**: 38 opcodů (A/B/C) — roadmap, ne realita.
- **Chybějící první-třídní koncepty**: evidence/compression nemají opcody (jsou side-channel/mimo VM).

Completeness scoring → [gap-analysis.md](gap-analysis.md).
