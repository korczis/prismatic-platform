---
name: ir
description: IR pipeline hub pro prismatic_ir_pvm — generování z přirozeného jazyka, lint, validace, příklady a benchmark Intermediate Representation programů (HIR/MIR/LIR). Načíst při práci s IR case soubory před kompilací do PVM bytecode.
argument-hint: [generate|lint|validate|examples|benchmark] <program.json>
---

# /ir — Intermediate Representation Hub

Jednotný vstupní bod pro práci s IR vrstvou `apps/prismatic_ir_pvm`. IR je strukturovaný popis
workflow (uzly, hrany, artefakty) mezi přirozeným jazykem a PVM bytecode — viz `/pvm` pro
kompilaci a exekuci. Tento hub nahrazuje pět samostatných skillů: `ir-generate`, `ir-lint`,
`ir-validate`, `ir-examples`, `ir-benchmark`.

## Co je v `apps/prismatic_ir_pvm` reálné

- `LLM.IRGenerator.generate/2` (`lib/llm/ir_generator.ex`) — generuje IR z přirozeného jazyka
  přes prompt + parse + refinement loop; modul explicitně počítá s "mock/real" LLM backendem,
  takže bez nakonfigurovaného providera vrací mock výstup.
- `IR.Validator` (`lib/ir/validator.ex`) — strukturální validace, konzistence artefaktů,
  acyklicita grafu, kontrola constraints (timeout/retry/idempotency).
- `IR.Linter` (`lib/ir/linter.ex`) + mix task `mix ir.lint` (`lib/mix/tasks/ir.lint.ex`) — jediný
  z této skupiny, který má reálné CLI: `mix ir.lint priv/cases/example.json --rules naming,structure
  --format json`. Exit kódy 0/1/2 podle závažnosti.
- `IR.Examples.*` (`lib/ir/examples/`) — hotové IR case struktury (např. `E2EOSINT`) použitelné
  jako šablony.
- `mix benchmark.unified` (`apps/prismatic/lib/mix/tasks/benchmark.unified.ex`) — sdílený Benchee
  runner napříč umbrella apps, reálný a spustitelný.

**Co reálné není**: samostatné mix tasky `ir.generate`, `ir.validate`, `ir.examples` neexistují —
generování a validace se volají programaticky z Elixiru (`LLM.IRGenerator`, `IR.Validator`), ne
z příkazové řádky. Pokud uživatel chce CLI, jediná skutečná cesta je `mix ir.lint`.

## Subcommand Routing

| Vstup | Akce |
|-------|------|
| `/ir generate "popis workflow"` | Vygeneruj IR přes `LLM.IRGenerator.generate/2` |
| `/ir lint <soubor>` | Spusť `mix ir.lint <soubor>` |
| `/ir validate <soubor>` | Zavolej `IR.Validator.validate/1` nad IR case |
| `/ir examples [kategorie]` | Ukaž hotové vzory z `lib/ir/examples/` |
| `/ir benchmark [target]` | Spusť `mix benchmark.unified` |

---

## GENERATE

Natural-language → IR case. Interní tok: prompt → LLM (mock nebo skutečný provider dle
`local-llm`/`openrouter` konfigurace) → JSON parse → `IR.Validator.validate/1` → refinement loop.

```elixir
{:ok, ir_case, metrics} =
  LLM.IRGenerator.generate("Search for email breaches and reputation data", max_iterations: 3)
```

`metrics` obsahuje počet iterací, úspěšnost a validation errors. Bez nakonfigurovaného LLM
providera generátor vrací mock IR — nepředstírej, že jde o produkční generaci, pokud provider
není ověřen (viz `/llm-providers`).

---

## LINT

Jediná podpora se skutečným CLI:

```bash
mix ir.lint priv/cases/example.json
mix ir.lint --rules naming,structure --format json
mix ir.lint --verbose
```

Kategorie pravidel: naming (`n<number>_<name>`), structure (dead nodes, unreachable outputs,
redundant edges), performance. Exit 0 = čisto, 1 = warnings, 2 = errors (blokuje deployment).

---

## VALIDATE

```elixir
case IR.Validator.validate(ir_case) do
  :ok -> # pokračuj ke kompilaci přes /pvm compile
  {:error, errors} -> # oprav a znovu validuj
end
```

Pět vrstev: struktura, konzistence artefaktů, acyklicita/dosažitelnost grafu, constraints,
type safety. Spusť VŽDY před předáním do `/pvm compile` — kompilátor validaci sám znovu
nevynucuje jako první krok, ale očekává validní vstup.

---

## EXAMPLES

Prohlédni `apps/prismatic_ir_pvm/lib/ir/examples/` — obsahuje hotové `IR.Examples.*` moduly
(např. `E2EOSINT`) použitelné jako šablony pro `generate`/`lint`/`validate`. Nový příklad přidávej
jako další modul v tomto adresáři, ne jako samostatný soubor mimo strukturu.

---

## BENCHMARK

```bash
mix benchmark.unified --category all
mix benchmark.unified --app prismatic_ir_pvm
mix benchmark.unified --quick --category core
```

Sdílený Benchee runner (`apps/prismatic/lib/mix/tasks/benchmark.unified.ex`) napříč umbrella apps.
Pro úzce zaměřený PVM benchmark použij `/pvm benchmark`, který volá specifický
`mix pvm.benchmark` task uvnitř `prismatic_ir_pvm`.

---

## Rules

- Vždy validuj (`IR.Validator`) před předáním výstupu do `/pvm compile`.
- Necituj `ir.generate`/`ir.validate`/`ir.examples` jako mix tasky — neexistují, jsou to Elixir
  API volání.
- Pro exekuci zkompilovaného programu použij `/pvm`, ne tento hub.
