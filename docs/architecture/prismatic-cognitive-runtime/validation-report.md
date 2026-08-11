# Validation Report — Prismatic Cognitive Runtime Canonicalization

> 🇨🇿 Tato mise je **documentation-only** — žádné `.ex`/`.exs` soubory nezměněny. Validace je
> proto zaměřena na **evidence integrity** (existence citovaných cest + ověření load-bearing
> tvrzení proti kódu), ne na compile/test (nebylo co kompilovat).

## Scope of change

- Vytvořeno: 13 markdown dokumentů v `docs/architecture/prismatic-cognitive-runtime/` + 1 session-context.
- Změněno: 0 zdrojových souborů. 0 testů. 0 routes. 0 config.

## Commands run

| Command | Účel | Výsledek |
|---|---|---|
| `for f in <25 cited paths>; do [ -f "$f" ]` | Existence citovaných souborů | **25/25 OK** |
| `grep -n "execute_loop\|Unknown instruction opcode\|Simulate" executor.ex` | Ověření dispatch loop + stubs | OK — loop :118, unknown :185, simulate :194/219/245/267/294 |
| `grep -n "defstruct" ir/case.ex pvm/instruction.ex pvm/program.ex hir/workflow.ex` | Ověření schema řádků | OK — :31 / :85 / :41 / :80 (přesně) |
| `grep -n "def compile" pvm/compiler.ex` | Ověření compile/1 | `compile/1` :46 (doc opraveny z :37) |
| `grep -n "llm-pvm-repl\|dd/decisions/runtime" router.ex` | Ověření routes | **OK — :1576 / :1297 přesně** |
| `grep -rn "get_tenant_id\|Ecto.UUID.generate" workflow_live/index.ex` | Ověření tenant bug | OK — :215-216 přesně |
| `grep "pvm.compile" pvm_execution.ex` | Ověření MCP tool | OK |
| internal cross-link check (12 docs) | Odkazy mezi dokumenty | **12/12 OK** |
| stale-ref grep (`:90-107`, `:140-153`, `compiler.ex:37`, `executor.ex:51`) | Po opravě | **0 leftover** |

## Corrections applied during validation

| Tvrzení v draftu | Realita (ověřeno) | Akce |
|---|---|---|
| `execute_loop` @ executor.ex:90-107 | reálně :118 | opraveno ve všech docs |
| `dispatch_instruction_impl` @ :140-153 | reálně :171 (unknown-opcode guard :185) | opraveno |
| `PVM.Executor.execute/1` @ :51 | reálně :67 | opraveno |
| `PVM.Compiler.compile/1` @ :37 | reálně :46 | opraveno |

## Line-number precision caveat

Číselné odkazy na **definice funkcí** (`def`/`defp`) mohou driftovat o ±~10–30 řádků oproti
realitě, protože `@spec`/`@doc`/`@moduledoc` bloky předcházejí definici a strom se vyvíjí.
**Autoritativní jsou názvy symbolů** (`execute_loop`, `dispatch_instruction_impl`,
`PVM.Compiler.compile/1`), ne přesná čísla. Odkazy na `defstruct` byly ověřeny jako **přesné**
(31/85/41/80). Hlavní citace (executor, compiler) byly opraveny na ověřené řádky; vnitřní
sub-funkce (Kahn sort, register alloc) jsou přibližné (±10).

## Not run (a proč)

| Validace | Proč ne |
|---|---|
| `mix format --check-formatted` | Žádný `.ex` soubor změněn — nic k formátování |
| `mix compile --warnings-as-errors` | Žádná změna kódu |
| `mix test` | Žádná změna chování; nové testy nebyly přidány (mise je dokumentační) |
| `mix check.doctrines` | Spustí se v pre-commit při `/commit` tohoto docs balíku |

## Evidence integrity verdict

✅ **PASS** — všech 25 vzorkovaných citovaných cest existuje; všechna load-bearing tvrzení
(dispatch loop, stub handlery, opcode set, routes, tenant bug, MCP tools) ověřena proti kódu;
všechny vnitřní cross-linky rozlišeny; po opravě 0 zastaralých řádkových odkazů. Číselná
přesnost u function-def řádků je „indicative" (symboly autoritativní), u `defstruct` „exact".

## Doctrine note (pre-commit expectation)

Tento docs balík při `/commit` projde stejným gauntletem jako discover skill: hook spustí
`mix check.precommit` (plná kompilace umbrella). Truth-validace by **neměla** driftovat (žádné
nové appy/příkazy/agenti). NLLB (broken links) gate ověří markdown odkazy — všechny interní
odkazy v této složce byly ověřeny jako rozlišitelné.
