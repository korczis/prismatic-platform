# REPL / Demo Path — Prismatic Cognitive Runtime

> 🇨🇿 Nejrychlejší viditelná cesta k demo IR/PVM. Vše ověřeno proti `router.ex`.
> Pozor: surfaces vyžadují auth a běžící backend; „prázdné stuby se nepočítají".

## Demo A (DOPORUČENO): Decision Runtime Pipeline — nejlepší WOW

- **Route**: `GET /hub/dd/decisions/runtime` — [router.ex:1297](../../../apps/prismatic_web/lib/prismatic_web/router.ex)
- **Modul**: `PrismaticWeb.DD.RuntimePipelineLive` ([runtime_pipeline_live.ex](../../../apps/prismatic_web/lib/prismatic_web/live/dd/runtime_pipeline_live.ex))
- **Auth**: `:secure_authenticated_browser` (přihlášený uživatel, bez speciální role).
- **Seeds/config**: **žádné** — používá hardcoded `@example_raw_input` / `@example_actor_input`.
- **Co uvidíš**: „Load Example" → předvyplní český DD text + 2 actory → „Run Pipeline" volá
  `PrismaticDd.DecisionEngine.run_runtime_pipeline/1` → vykreslí:
  - barevný verdict banner (PROCEED / HALT / CAUTION)
  - risk level, confidence %, overall score /100
  - signal analysis (strength/noise/coherence/manipulation %)
  - actor profiles (driver, fear vector, compliance probability, volatility)
  - uncertainty (epistemic/aleatoric/reducibility)
  - **10-stage reasoning trace s per-stage µs timings** + total duration
- **Maturita**: implemented (UI plně wired, reálný backend výstup).

### Demo skript A
```
1. mix phx.server   (port 4000)
2. Přihlas se (admin/uživatel)
3. Otevři http://localhost:4000/hub/dd/decisions/runtime
4. Klikni "Load Example" → "Run Pipeline"
5. Ukaž 10-stage trace + µs timings (story: "deterministic 10-stage reasoning engine")
```
**Screenshot-worthy**: ✅ verdict banner + 10-stage trace s mikrosekundovými časy.

## Demo B: LLM-PVM REPL — nejlepší koncept (token savings + IR JSON)

- **Route**: `GET /admin/llm-pvm-repl` — [router.ex:1576](../../../apps/prismatic_web/lib/prismatic_web/router.ex)
- **Modul**: `PrismaticWeb.Admin.LlmPvmReplLive`
- **Auth**: `:secure_authenticated_browser` + **admin** login.
- **Co uvidíš**: textarea (default `HYGIENE_CHECK → COMPILE → VALIDATE → REPORT`), „Compile" volá
  `Prismatic.LlmPvm.Compiler.compile/1` (35s timeout async) → IR JSON preview, **token savings**
  (original → compressed, % úspory), macro expansion list, MCP mode toggle (`pvm.compile`,
  `pvm.validate_macros`, `pvm.tokenize`), export IR JSON/YAML.
- **Maturita**: partial-implemented — wiring je tam; reálnost výstupu závisí na `Prismatic.LlmPvm.Compiler` (neověřeno do hloubky v tomto auditu — viz uncertainty).
- **Screenshot-worthy**: ✅ token savings panel (`"#{orig} → #{comp} tokens (X% savings)"`), pokud Compiler vrací data.

### Demo skript B
```
1. mix phx.server
2. Přihlas se jako admin
3. http://localhost:4000/admin/llm-pvm-repl
4. "Load Example" → "Compile" → ukaž token savings + IR JSON + macro expansion
```

## Demo C: MCP tools (programmatic, no UI)

19 IR/PVM MCP nástrojů (`pvm.*` 9, `ir.*` 10) v `apps/prismatic_mcp`. Lze demovat přes MCP klienta:
`ir.execute` (NL → IR → PVM → výsledek), `pvm.compile`, `pvm.trace`. Guarded `Code.ensure_loaded?`
— vyžaduje běžící `prismatic_ir_pvm`.

## ⚠️ NEDOPORUČENO k demu (prázdné stuby)

- `prismatic_ir_pvm_web` `/workflows`, `/executions` — **vždy prázdné** kvůli random-UUID tenant bugu ([workflow_live/index.ex:215](../../../apps/prismatic_ir_pvm_web/lib/prismatic_ir_pvm_web_web/live/workflow_live/index.ex)). Bez auth, ale bez dat.
- `/hub/playground` Agent Network / Analytics / Heatmap panely — JS hook stuby s placeholder textem / `:rand.uniform()` daty. (Blackboard Stream panel je výjimka — reálný feed, pokud systém běží.)

## Troubleshooting

| Problém | Příčina | Řešení |
|---|---|---|
| `/workflows` prázdné | random UUID tenant (index.ex:215) | known bug — nepoužívat k demu; fix = real tenant context |
| MCP tool `MODULE_NOT_LOADED` | `prismatic_ir_pvm` nenastartován | spustit plný umbrella, ne izolovaný MCP |
| REPL „Compile" timeout | 35s async cap | zkrátit vstup nebo ověřit `Prismatic.LlmPvm.Compiler` |
| `/ir-pvm` 404 | route **neexistuje** (doc drift) | použít skutečné routy výše; viz [evidence-index.md](evidence-index.md) doc drift |

## Demo recording checklist

- [ ] Umbrella běží (`mix phx.server`, port 4000), DB migrace OK
- [ ] Přihlášen admin (pro REPL) / uživatel (pro decision runtime)
- [ ] Demo A: verdict banner + 10-stage trace viditelné
- [ ] Demo B: token savings panel renderuje (ověřit Compiler)
- [ ] Žádné prázdné `/workflows` ve záběru
- [ ] Screenshot: 10-stage µs trace (nejsilnější vizuál)
