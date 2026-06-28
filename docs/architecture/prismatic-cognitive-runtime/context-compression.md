# Context Compression Architecture

> 🇨🇿 **Klíčové zjištění**: Context compression **NENÍ wired do live IR/PVM exekuční pipeline.**
> Je to samostatný, převážně archivní concern v `prismatic_claude`. IR/PVM se v něm objevuje
> jen jako **archivní formát** pro stárnoucí session data, ne jako cíl runtime komprese.

## Kde komprese existuje (3 oddělené concerny)

### A. Session Context Compressor — implemented
`apps/prismatic_claude/lib/prismatic_claude/session_context/compressor.ex`

- Komprimuje: session markdown (`.claude/session-context/*.md`) — logy Claude práce.
- Pipeline (`compress/2`:80): `Parser.parse` → `Extractor.extract_critical` → `Summarizer.summarize_verbose` → `Formatter.format`.
- Target ratio: **10:1**.
- **Preserves** (lossless): decisions 100%, file modifications 100%, ticket IDs 100%, quality metrics 100%.
- **Loses** (lossy): verbose action logs, narrative.
- Validation: `validate_preservation/3` (:123) `MapSet` rovnost na decisions/files/tickets.
- Reconstruction: **žádná** decompression funkce; narrativa je nenávratná.

### B. 4-Level Aging Pipeline — partial (scheduling stub)
`apps/prismatic_claude/lib/prismatic_claude/session_context/compression_pipeline.ex`

| Level | Přechod | Po | Mechanismus |
|---|---|---|---|
| 1→2 | Markdown → Summary | 30 dní | `Compressor.compress/2` |
| 2→3 | Summary → **IR JSON** | 60 dní | `IRGenerator.generate_from_markdown/1` |
| 3→4 | IR JSON → **PVM binary** | 90 dní | `PVMCompiler.compile/1` + `PVMStorage.store/2` |

- IR/PVM tu slouží jako **archivní storage formát**, ne jako live kognitivní reprezentace.
  `.ir.json` v `.claude/session-context/ir/`, `.pvm.bin` v `.claude/session-context/pvm/` (:84-88).
- Scheduling: `Oban.Worker` (:75), ale `schedule_recurring_job/3` (:597-603) je **stub** (jen loguje). Oban cron není wired → denní joby (02:00/03:00/04:00 UTC) se reálně neenqueují.
- Reconstruction z PVM: **žádný disassembler** → na Level 4 je obsah opaque.

### C. Darwinization Genome Compressor — partial
`apps/prismatic_ir_pvm/lib/darwinization/mendel/genome_compressor.ex`

- Komprimuje: IR „genomy" (IR.Case jako evoluční jedinci) pro blackboard mezi generacemi.
- Strategie: full (`term_to_binary` level 9), delta (diff vs parent), reference-based, streaming.
- Doména: pouze genetický algoritmus; **ne** prompt/execution/session context.

## Co komprese cílí (odpověď na prompt otázky)

| Otázka | Odpověď |
|---|---|
| Cílí prompt context? | **Ne** — žádná token-level komprese promptu v IR/PVM. |
| Cílí IR context? | Jen archivně (Level 2→3 generuje IR z summary, ne komprese existujícího IR). |
| Cílí graph context? | Ne (genome compressor je GA-specifický). |
| Cílí session context? | **Ano** — to je primární doména (Compressor + 4-level aging). |
| Cílí execution context? | **Ne** — runtime state se nekomprimuje. |
| Jak přežívá provenance? | Strukturované artefakty (decisions/files/tickets) lossless; narrativa ztracena. Při Level 2→3 se generuje **nové** IR (`author: :llm`), původní evidence chain se nepřenáší. |
| Jak přežívá uncertainty? | Nepřežívá kompilací do PVM (instrukce nemají confidence). |
| Jak funguje rekonstrukce? | Lossless jen pro strukturované; Level 4 PVM je opaque (no disassembler). |

## Co chybí (vs „cognitive runtime" ambice)

- **Token-aware IR komprese pro live LLM context** — neexistuje. Pokud má být „context compression" prodejní vlastnost runtime, je to **research/glue gap**, ne hotová funkce.
- **Provenance-preserving komprese** — Level 3/4 ztrácí evidence chain.
- **Decompression / replay z PVM bin** — chybí disassembler.

→ Priority v [gap-analysis.md](gap-analysis.md): G-COMP (P1).

## Vztah k REPL „token savings"

REPL `/admin/llm-pvm-repl` zobrazuje „token savings" z `Prismatic.LlmPvm.Compiler` — to je
**jiný** mechanismus (LLM-PVM macro komprese promptů v app `prismatic`), oddělený od session-context
compression výše. Viz [repl-demo-path.md](repl-demo-path.md). Tyto dva „compression" světy nejsou propojené — další pojmová kolize.
