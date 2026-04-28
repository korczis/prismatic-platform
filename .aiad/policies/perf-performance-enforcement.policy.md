# PERF — Plot výkonového inženýrství za běhu (Performance Engineering Runtime Fence)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/24-perf-enforcement`
**Status**: ACTIVE (AKTIVNÍ)

---

## 🇨🇿 Manažerské shrnutí

PERF je doktrína, která vynucuje výkonové standardy detekcí antipatternů přímo v okamžiku commitu. Cílem není mikrooptimalizovat každou řádku, ale zachytit konkrétní vzory, o kterých je dlouhodobě prokázáno, že způsobují degradaci výkonu pod zátěží — vzory, které v unit testu vypadají nevinně, ale v produkci s reálným objemem dat sestřelí latenci a paměť.

Šest kontrol pokrývá nejčastější antipatterny. **N+1 queries** se objevují, když je `Repo.get` zavolán uvnitř `Enum.map` — místo jednoho dotazu nad seznamem identifikátorů (`from p in Profile, where: p.user_id in ^ids`) se vykoná N dotazů, což zatíží databázi a zničí latenci. **Unbounded queries** — volání `Repo.all(query)` bez `limit/2` — mohou vrátit miliony řádků a vyčerpat paměť uzlu, takže každý `Repo.all` vyžaduje explicitní limit. **String concat v cyklu** přes `<>` operátor způsobuje binární kopírování O(n²), kde řešením je iodata nebo `IO.iodata_to_binary/1`. **List append přes `++ [item]`** je O(n) operace a v cyklu degraduje na O(n²) — místo toho se používá prepend a finální reverse. **`GenServer.call` v `handle_info`/`handle_cast`** blokuje async handler a může způsobit deadlock — místo toho se používá `GenServer.cast` nebo asynchronní task. **`Enum.count == 0`** projede celý seznam jen aby zjistilo prázdnost — `list == []` je O(1) pattern match a `Enum.empty?/1` je rovněž O(1).

Tyto vzory jsou v Elixir/Erlang kontextu obzvlášť zákeřné, protože neimperativní syntaxe často skrývá výpočetní složitost. `length(list) == 0` vypadá idiomaticky, ale na lokálním seznamu o pěti prvcích projde celý seznam — což v cyklu nad miliony záznamů znamená kvadratickou degradaci. Stejně tak `++ [item]` vypadá symetricky k `[item | rest]`, ale fundamentálně se chová odlišně, protože musí najít konec seznamu. Pre-commit hook `24-perf-enforcement` tyto vzory detekuje statickou analýzou a blokuje commit, čímž tlačí autory k idiomatickému funkcionálnímu stylu, který je v BEAM virtuálním stroji nativně rychlý.

Když je vzor opodstatněný — například `Repo.all` nad bounded statickou tabulkou kategorií, nebo `++` na malém seznamu konstant — používají se `# PERF:*` markery se zdůvodněním. Markery jsou auditovatelné a jejich nadužívání spouští review, protože opakované zdůvodňování stejného antipatternu obvykle indikuje strukturální problém v designu kódu. PERF tedy není jen technická kontrola, ale i nástroj k udržení konzistentní výkonové kultury napříč celou platformou.

## Original English specification

## Purpose

Enforce performance best practices by detecting anti-patterns: N+1 queries, unbounded queries, inefficient string/list operations, and blocking async handlers.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **N+1_QUERY** | Repo call inside Enum iteration | Database overload |
| 2 | **UNBOUNDED_QUERY** | `Repo.all` without limit clause | Memory exhaustion |
| 3 | **STRING_CONCAT_LOOP** | `<>` inside Enum iteration | Binary copying overhead |
| 4 | **LIST_APPEND** | Multiple `++ [` operations | O(n) list traversal |
| 5 | **SYNC_IN_ASYNC** | `GenServer.call` in `handle_info/cast` | Process blocking |
| 6 | **ENUM_COUNT_EMPTY** | `Enum.count == 0` or `> 0` | Full list traversal |

## Compliance Markers

```elixir
# PERF:EXEMPT             - Exempt from all PERF checks
# PERF:N_PLUS_ONE_OK      - Allow Repo in Enum (batch not feasible)
# PERF:UNBOUNDED_OK       - Allow Repo.all without limit (bounded dataset)
# PERF:STRING_CONCAT_OK   - Allow <> in loop (small dataset)
# PERF:LIST_APPEND_OK     - Allow ++ appends (small lists)
# PERF:SYNC_IN_ASYNC_OK   - Allow GenServer.call in async handler
```

## Integration

```bash
just validate-perf    # Run PERF validation
```
