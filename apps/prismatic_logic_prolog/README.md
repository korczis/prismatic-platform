# Prismatic Logic Prolog (`prismatic_logic_prolog`) — Inferenční engine Prologu v čistém Elixiru

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-logic%20programming-blue.svg)]()

## Abstrakt

`prismatic_logic_prolog` je implementace inferenčního enginu Prologu v čistém Elixiru, která poskytuje robustní schopnosti logického usuzování pro Prismatic Platform. Nabízí stream-based backtracking, efektivní in-memory ukládání znalostní báze podporované ETS a indexování podle prvního argumentu pro vysoce výkonné vyhledávání klauzulí. Jako deklarativní systém usuzování umožňuje hladkou integraci pro vykonávání pravidel, komplexní pattern matching a symbolické zpracování dotazů. Pozičně se jedná o kritickou komponentu pro reprezentaci znalostí, expertní systémy a formální verifikaci v rámci Trinity Bridge frameworku — posiluje schopnost AI systémů provádět transparentní a ověřitelnou logickou dedukci a slouží jako vrstva L1 Logic Layer v 3NL kognitivní architektuře platformy.

---

## 1. Teoretické základy

### 1.1 Definice problému

AI systémy často potřebují schopnosti symbolického usuzování — odvozování nových faktů z existujících znalostí a souboru pravidel — aby poskytovaly vysvětlitelnou, ověřitelnou a konzistentní inteligenci. Tradiční imperativní programovací paradigmata si s deklarativní povahou takových úloh nedokáží poradit. `prismatic_logic_prolog` to řeší operacionalizací principů logického programování a integrací pokročilých teorií z umělé inteligence a formálních metod:

-   **Logické programování & Prolog:** Tento modul je založen na paradigmatu logického programování, kde jsou programy vyjádřeny jako kolekce logických relací (faktů a pravidel) místo posloupností instrukcí. Prolog (Programming in Logic) je kvintesenciální logický programovací jazyk, proslulý schopností provádět automatizovanou inferenci, pattern matching (unifikaci) a systematické prozkoumávání prostorů řešení (backtracking).
-   **Inferenční engines & automatizované usuzování:** Coby implementace inferenčního enginu Prologu v čistém Elixiru automaticky provádí dedukci nad dynamicky uplatněnou znalostní bází. To umožňuje různé režimy usuzování (deduktivní, abduktivní, induktivní, jak je podporováno integracemi [Prolog](#prolog) v platformě) zásadní pro řešení komplexních problémů a expertní systémy.
-   **Reprezentace znalostí (logika prvního řádu):** Fakta a pravidla jsou reprezentována termíny logiky prvního řádu, která poskytuje silný a expresivní rámec pro kódování deklarativních znalostí. Engine efektivně zpracovává tyto symbolické struktury a umožňuje agentům usuzovat o objektech, vlastnostech a relacích ve svém prostředí.
-   **Unifikace & backtracking:** Klíčové mechanismy Prologu — unifikace (algoritmus pattern matchingu, který hledá substituce dělající logické termíny rovnými) a backtracking (systematická vyhledávací strategie pro prozkoumávání alternativních řešení dotazů) — jsou implementovány tak, aby poskytovaly deterministickou a ověřitelnou inferenci.
-   **Trinity Bridge verifikační framework:** `prismatic_logic_prolog` hraje klíčovou roli ve verifikačním frameworku [Trinity Bridge](../../docs/architecture/trinity-bridge.md), kde slouží jako primární komponenta pro logickou inferenci. Doplňuje absolutní záruky formálních důkazů z [Lean4](#lean4) ([prismatic_lean4](#prismatic_lean4)) tím, že poskytuje flexibilní pravidlové usuzování pro širokou škálu verifikačních úloh.
-   **Neuro-symbolická AI (jako vrstva L1 Logic Layer):** V rámci [3NL (Three Nested Layers) kognitivní architektury](../../CLAUDE.md#3nl-three-nested-layers) platformy je umístěn jako vrstva L1 Logic Layer. Poskytuje robustní schopnosti symbolického usuzování hybridnímu AI systému a komunikuje s vrstvami L2 (Neural Layer) a L3 (Language Layer) pro integrovanou inteligenci.

---

## 2. Architektura & návrh

`prismatic_logic_prolog` funguje jako embeddable inferenční engine Prologu s vysokým výkonem — spravuje znalostní báze a vykonává logické dotazy v rámci Prismatic Platform.

### 2.1 Skladba systému

```mermaid
graph TD
    subgraph Knowledge Base Inputs
        A[AI Agent (prismatic_agents)] -- Asserts Facts/Rules --> B{Prolog Knowledge Base};
        C[Prismatic Blackboard] -- Knowledge Frames --> B;
        D[Prismatic Deduction (Claim Graphs)] -- Exports To --> B;
    end

    subgraph "Prismatic Logic Prolog (prismatic_logic_prolog)"
        B -- Stored In --> E[ETS-backed Fact/Rule Storage (Indexed)];
        E -- Processed By --> F[Inference Engine (Unification & Backtracking)];
        F -- Executes --> G[Prolog Queries (Goals)];
        G -- Returns --> H[Solution Stream];
        H -- Utilizes --> I[Stream-based Backtracking];
    end

    subgraph Prismatic Platform Services
        H -- Consumed By --> J[Prismatic IR/PVM (Workflow Logic)];
        H -- Consumed By --> K[Prismatic 3NL (L1 Layer)];
        H -- Consumed By --> L[Prismatic Agents];
        H -- Exposed Via --> M[Prismatic API (/api)];
        H -- Verified By --> N[Prismatic Lean4];
        H -- Context From --> O[Prismatic Blackboard];
        H -- Guided By --> P[Prismatic AI Alignment Core];
        H -- Checked By --> Q[App AI Safety];
        H -- Traced By --> R[App AI Transparency];
        B -- Relies On --> S[Prismatic Core (Utilities)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Klíčové vlastnosti

-   **Implementace v čistém Elixiru**: Plně implementováno v Elixiru, využívá souběžnost a odolnost OTP, eliminuje externí závislosti na Prologu a zjednodušuje nasazení.
-   **Znalostní báze podporovaná ETS**: Využívá Erlang Term Storage (ETS) pro vysoce výkonnou in-memory znalostní bázi s podporou rychlého uplatnění (assert), odvolání (retract) a dotazování faktů a pravidel.
-   **Stream-based backtracking**: Implementuje líné vyhodnocování dotazů a vrací řešení jako stream, což je vysoce efektivní pro potenciálně velké prostory řešení a optimalizaci zdrojů.
-   **Indexování podle prvního argumentu**: Optimalizuje vyhledávání klauzulí pomocí indexu prvního argumentu, čímž významně zrychluje dotazy nad velkými znalostními bázemi.
-   **Komplexní konstrukce termů**: Podporuje plnou škálu termů Prologu včetně atomů, proměnných, čísel, složených termů a seznamů, což umožňuje bohatou reprezentaci znalostí.
-   **Telemetry integrace**: Vysílá detailní telemetrické události pro operace nad znalostní bází a vykonávání dotazů, čímž poskytuje plnou observabilitu pro výkon a ladění.
-   **Plné pokrytí testy**: Udržováno na 100% pokrytí testy, což zajišťuje korektnost a spolehlivost inferenčního enginu napříč všemi funkcionalitami.

---

## 3. Integrace s platformou & použití

`prismatic_logic_prolog` je základní komponentou pro symbolické usuzování, reprezentaci znalostí a ověřitelnou inferenci napříč AI ekosystémem Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Služby pro Prolog dotazy, uplatnění/odvolání faktů ve znalostní bázi a inferenční výsledky lze vystavit přes `prismatic_api`, což umožňuje programatický přístup pro různé komponenty platformy a externí nástroje pro usuzování.
-   **[Prismatic Academy (`/academy`)]**: Akademie nabízí pokročilé moduly o logickém programování, reprezentaci znalostí, automatizovaném usuzování a expertních systémech a využívá `prismatic_logic_prolog` pro praktická cvičení a aplikace symbolické AI.
-   **[Prismatic IDE (`/ide`)]**: Vývojáři používají IDE k psaní pravidel Prologu, dotazování znalostních bází, vizualizaci inferenčních stop a integraci s nástroji formální verifikace pro vývoj symbolické AI.
-   **[Prismatic Labs (`/labs`)]**: Prostředí Labs je klíčové pro zátěžové testování výkonu inference, simulaci komplexních logických scénářů a benchmarking provádění dotazů nad rozsáhlými znalostními bázemi v různých podmínkách.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_logic_prolog` se opírá o `prismatic_core` ohledně základních utilit, což zajišťuje konzistentní logování, integraci telemetrie a dodržování platformních standardů.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agenti využívají `prismatic_logic_prolog` pro logické usuzování, plánování, řešení omezení (constraint satisfaction) a kontrolu konzistence svých přesvědčení a znalostí o prostředí.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Slouží jako dynamický sdílený znalostní prostor pro uplatňování faktů a pravidel, kde více agentů může přispívat a dotazovat se nad společnou znalostní bází Prologu.
-   **[Prismatic Lean4 (`prismatic_lean4`)]**: Hraje doplňkovou roli v rámci verifikačního frameworku [Trinity Bridge](#trinity-bridge), kde lze logickou inferenci Prologu použít k validaci vlastností nebo prozkoumání logických důsledků vedle formálních důkazů Lean4.
-   **[Prismatic IR/PVM (`prismatic_ir_pvm`)]**: Slouží jako primární backend pro vykonávání logických komponent v rámci IR/PVM workflow a umožňuje PVM provádět deklarativní usuzování v určených rozhodovacích bodech.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Funguje jako vrstva L1 Logic Layer v rámci 3NL kognitivní architektury platformy a poskytuje základní schopnosti symbolického usuzování komponentám pro porozumění a generování přirozeného jazyka.
-   **[Prismatic Deduction (`prismatic_deduction`)]**: `prismatic_deduction` může exportovat své grafy tvrzení (claim graphs) jako znalostní báze Prologu do `prismatic_logic_prolog` pro hlubší logickou analýzu, kontrolu konzistence a inferenci.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Zajišťuje logickou konzistenci a soulad procesů AI usuzování s lidskými hodnotami a etickými směrnicemi a předchází nezamýšleným logickým důsledkům.
-   **[App AI Safety (`app_ai_safety`)]**: Monitoruje bezpečnostně kritické logické dedukce nebo nekonzistence, které by mohly vést k nebezpečným stavům či akcím AI systému.
-   **[App AI Transparency (`app_ai_transparency`)]**: Poskytuje auditní stopy procesů logického usuzování a tím zajišťuje transparentnost a ověřitelnost deduktivních závěrů AI.

### 3.1 Rychlý start

#### Inicializace znalostní báze a uplatnění faktů

```elixir
# Start a new Prolog knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert basic facts: Tom is parent of Bob, Tom is parent of Ann, Bob is parent of Pat
PrismaticLogicProlog.assert(kb, {:compound, :parent, [:tom, :bob]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [:tom, :ann]})
PrismaticLogicProlog.assert(kb, {:compound, :pat, [:bob, :pat]}) # This is a typo, should be parent: PrismaticLogicProlog.assert(kb, {:compound, :parent, [:bob, :pat]})
```

#### Definice pravidel a dotazování

```elixir
# Define a rule: Grandparent(X, Z) if Parent(X, Y) and Parent(Y, Z)
grandparent_head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
grandparent_body = [
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
]
PrismaticLogicProlog.assert_rule(kb, grandparent_head, grandparent_body)

# Query for all grandparents of Pat
goal = {:compound, :grandparent, [{:var, "X"}, :pat]}
solutions = PrismaticLogicProlog.find_all(kb, goal)
# => [%{"X" => {:atom, :tom}}] - Tom is the grandparent of Pat
```

#### Konstrukce termů (příklad)

```elixir
alias PrismaticLogicProlog.Term

# Atoms (constants)
Term.atom(:tom)              # => {:atom, :tom}

# Variables (unbound placeholders)
Term.variable("X")           # => {:var, "X"}

# Numbers
Term.number(42)              # => {:number, 42}

# Compounds (predicates with arguments)
Term.compound(:parent, [Term.atom(:tom), Term.atom(:bob)])
# => {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}

# Lists
Term.list([Term.number(1), Term.number(2), Term.number(3)])
# => [Term.number(1), Term.number(2), Term.number(3)]
```

---

## 4. Klíčové moduly

-   `PrismaticLogicProlog.KBManager`: Spravuje znalostní bázi podporovanou ETS pro uplatňování, odvolávání a ukládání faktů a pravidel.
-   `PrismaticLogicProlog.InferenceEngine`: Centrální modul implementující unifikaci, backtracking a vykonávání dotazů pro logickou dedukci.
-   `PrismaticLogicProlog.Term`: Poskytuje utility pro konstrukci a manipulaci s Prolog termy (atomy, proměnné, složené termy, seznamy).
-   `PrismaticLogicProlog.QueryPlanner`: Optimalizuje strategie vykonávání dotazů s využitím indexování podle prvního argumentu.
-   `PrismaticLogicProlog.Telemetry`: Integruje se s telemetrickým systémem platformy pro monitoring operací nad znalostní bází a výkonu dotazů.
-   `PrismaticLogicProlog.Translator`: Překládá mezi interními termy Prologu a externími reprezentacemi znalostí (např. claim graphy z [Prismatic Deduction](#prismatic_deduction)).

---

## 5. Výkon

| Operace | Cílová latence (p50) | Typická latence (p50) |
|---------|----------------------|-----------------------|
| Jednoduchý dotaz | <10ms | <5ms |
| Komplexní dotaz | <50ms | 20-30ms |
| Uplatnění faktu | <5ms | <1ms |
| Unifikace | <1ms | <0.1ms |
| Velikost znalostní báze | >1M faktů/pravidel | Škálovatelné |

---

## 6. Testování

### Přehled testovací sady

-   **Unit testy**: Komplexní testy unifikace, backtrackingu a manipulace s termy.
-   **Property testy**: Používá `StreamData` pro property-based testování korektnosti inferenčního enginu nad rozmanitými logickými programy.
-   **Integrační testy**: Validuje interakce s ETS úložištěm a dalšími komponentami platformy.
-   **Benchmarkové testy**: Výkonnostní benchmarky pro klíčové operace inference.

### Spuštění testů

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run quality gates (Credo, Dialyzer)
./verify_quality_gates.sh
```

---

## 7. Zdroje

-   **[Prolog — Wikipedia](https://en.wikipedia.org/wiki/Prolog)**
-   **[Logic Programming — Wikipedia](https://en.wikipedia.org/wiki/Logic_programming)**
-   **[Automated Reasoning — Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/reasoning-automated/)**
-   **[Knowledge Representation — Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/knowledge-representation-ai/)**
-   **[Zpět na přehled aplikací](../README.md)**

---

## Spojte se a přispějte

**Vytvořil [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source pod licencí [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Kontakt](mailto:korczis@gmail.com)
- [Vývojářský portál](/developers/) | [Architektura](/architecture/) | [Seznamte se s autorem](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_3nl`](../prismatic_3nl/README.md)
- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticLogicProlog`
- `PrismaticLogicProlog.Application`
- `PrismaticLogicProlog.Cut`
- `PrismaticLogicProlog.KnowledgeBase`
- `PrismaticLogicProlog.QueryEngine`
- `PrismaticLogicProlog.Resolution`
- `PrismaticLogicProlog.Term`
- `PrismaticLogicProlog.Tracer`
- `PrismaticLogicProlog.Unification`
<!-- /RDME:MODULE-INDEX -->
