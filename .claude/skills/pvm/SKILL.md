---
name: pvm
description: PVM (Process Virtual Machine) hub pro prismatic_ir_pvm — kompilace IR do bytecode, spuštění a trasování instrukcí. Načíst při ladění PVM runtime nebo před tvrzením, že workflow "opravdu běží".
argument-hint: [compile|execute|trace|benchmark] <program>
---

# /pvm — Process Virtual Machine Hub

Jednotný vstupní bod pro `PVM.*` vrstvu `apps/prismatic_ir_pvm` — kompilaci validního IR do
bytecode a jeho spuštění. Nahrazuje tři samostatné skilly: `pvm-compile`, `pvm-execute`,
`pvm-trace`. Pro přípravu vstupu (generování/lint/validace IR) použij `/ir`.

## Co je reálné vs aspirační — DŮLEŽITÉ

`PVM.Compiler`, `PVM.Runtime`, `PVM.Tracer`, `PVM.Program`, `PVM.Instruction` jsou skutečné,
zdokumentované moduly (`apps/prismatic_ir_pvm/lib/pvm/`). Kompilátor (`lib/pvm/compiler.ex`)
provádí skutečný osmi-krokový proces (validace → topological sort → detekce paralelních skupin
→ alokace registrů → kompilace uzlů → kompilace guardů → paralelní markery → sestavení programu).

**Ale exekuční vrstva (`lib/pvm/executor.ex`) je z velké části simulovaná, ne reálná exekuce.**
Klíčové handlery obsahují doslovné komentáře "Simulate data fetch" / "Simulate transformation" /
"Simulate aggregation" / "Simulate write" a vrací vymyšlená data (`"simulated_data_#{id}"`,
`"transformed_#{id}"`). `execute_branch/3` má **natvrdo zapsané** `condition_result = true` —
podmínky se ve skutečnosti nevyhodnocují. `execute_call_tool/3` vrací mock výsledek, pokud
`opts[:mcp_enabled]` není zapnuto. Jediný handler, který je skutečně propojen na produkční logiku,
je `mcp_call` přes `LLM.MCPIntegration.execute/2`.

Nikdy netvrď, že `/pvm execute` "spustí workflow proti reálným backendům" — mimo `mcp_call` jde o
simulaci s deterministicky vymyšlenými hodnotami. Pokud uživatel potřebuje ověřit skutečné chování,
řekni to explicitně a nasměruj ho na `lib/pvm/executor.ex` k ověření aktuálního stavu handleru.

## Subcommand Routing

| Vstup | Akce |
|-------|------|
| `/pvm compile <ir.json>` | `PVM.Compiler.compile/1` — IR → bytecode |
| `/pvm execute <program>` | `PVM.Executor` — spusť zkompilovaný program (viz upozornění výše) |
| `/pvm trace <program>` | `PVM.Tracer` — krokové trasování instrukcí |
| `/pvm benchmark` | `mix pvm.benchmark` (real CLI task v `prismatic_ir_pvm`) |

---

## COMPILE

```elixir
{:ok, ir_case} = IR.Examples.E2EOSINT.build()
{:ok, pvm_program} = PVM.Compiler.compile(ir_case)
```

Vstup MUSÍ projít `IR.Validator.validate/1` (viz `/ir validate`) — kompilátor neopakuje plnou
validaci jako první krok. Výstupem je `PVM.Program` se stack-based instrukcemi
(`READ`, `WRITE`, `CALL`, `BRANCH`, `LOOP`, `PARALLEL`, `JOIN`, `CHECKPOINT`, `RETURN`) uloženými
v `lib/pvm/instruction.ex`.

---

## EXECUTE

```elixir
{:ok, runtime} = PVM.Executor.run(program, opts)
```

Fetch-decode-execute cyklus přes `lib/pvm/runtime.ex` + `lib/pvm/executor.ex`. Podporované opcody:
`read_data`, `transform`, `aggregate`, `write_data`, `write_output`, `branch`, `call_tool`,
`mcp_call`, `parallel_begin`, `parallel_end`, `log`, `assert`. Neznámý opcode vrací
`{:error, "Unknown instruction opcode: ..."}`.

Před laděním problému v exekuci nejdřív zkontroluj, zda handler daného opcode v
`lib/pvm/executor.ex` skutečně dělá to, co uživatel očekává, nebo jestli je stále v simulovaném
stavu popsaném výše.

---

## TRACE

```elixir
PVM.Tracer.trace(program, runtime_opts)
```

Poskytuje krokové trasování (`step_id`, `instruction_id`, `op`, `status`, `inputs`, `outputs`,
`duration_ms`, `fault`, `timestamp`) s deterministickou replay schopností. Použij při hledání, kde
se program odchýlil od očekávání — zejména užitečné právě proto, že exekuce je částečně simulovaná,
takže trace ukáže přesně jaká vymyšlená data handler vrátil.

---

## BENCHMARK

```bash
mix pvm.benchmark
mix pvm.baseline
mix pvm.estimate
```

Tři reálné mix tasky v `apps/prismatic_ir_pvm/lib/mix/tasks/` (`pvm.benchmark.ex`,
`pvm.baseline.ex`, `pvm.estimate.ex`). Pro širší cross-app benchmark použij `/ir benchmark`
(`mix benchmark.unified`).

---

## Rules

- Nikdy neprezentuj simulované handlery jako plně funkční runtime — ověř aktuální stav v
  `lib/pvm/executor.ex` před tvrzením o hotové exekuci.
- Vstup do `/pvm compile` musí projít `/ir validate`.
- Mix task CLI existuje jen pro benchmark/baseline/estimate — compile/execute/trace jsou pouze
  Elixir API, ne samostatné mix tasky.
