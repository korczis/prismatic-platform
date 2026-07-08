# Prismatic Meta Registry — Registr registrů (`prismatic_meta_registry`)

## Manažerské shrnutí

Tato aplikace je sjednocený cross-system registr entit a vzorců, který propojuje subsystémy OSINT, Academy a Due Diligence v rámci Prismatic Platform. Poskytuje meta-vrstvu pro objevování entit, vzorců a vztahů napříč všemi platformními registry, umožňuje federované dotazy a cross-doménový pattern matching skrze dedikované bridge moduly. Slouží jako platformní "registr registrů".

V praxi se jedná o meta-vrstvu, která dotazy z jediné fasády dispečuje na vhodné subsystémové registry (Academy témata, OSINT nástroje, DD zdroje), normalizuje výsledky do sjednoceného entitního schématu a identifikuje cross-system vzorce. Aplikace běží jako supervidovaný OTP systém s ETS-backed entity cache a per-bridge GenServery sledujícími dostupnost subsystémů. Pozičně koordinuje namespace mezi aplikacemi a umožňuje cross-app discovery.

Klíčové funkce: univerzální vyhledávání entit, retrieval entit (přes ID i source), cross-system pattern discovery (workflow, complementary, alternative, hierarchical, temporal), federovaná dotazová vrstva s faceted search, real-time synchronizace registrů přes Phoenix.PubSub a sémantické propojování vztahů. Cross-pillar návaznost na `prismatic_osint_core`, `prismatic_academy`, `prismatic_dd`, `prismatic_api`.

---

## 1. Teoretické základy

### 1.1 Prostor problému

Velké platformy s více subsystémy (OSINT, DD, Academy) udržují každý vlastní registr. Cross-system dotazy vyžadují meta-registr, který rozumí schématu a přístupovým vzorům každého subsystémového registru a dokáže federovat dotazy napříč nimi.

### 1.2 Algoritmický přístup

- **Bridge Pattern**: Dedikované bridge moduly překládají mezi subsystémově specifickými schématy
- **Meta-Pattern Matching**: Cross-registry objevování vzorců přes sjednocenou reprezentaci entit
- **Federované dotazy**: Jediné dotazové rozhraní, které dispečuje na vhodné subsystémové registry

---

## 2. Architektura & návrh

### 2.1 Skladba systému

```mermaid
graph TD
    A[Meta Registry Facade] --> B[Meta Registry Core]
    B --> C[Academy Bridge]
    B --> D[OSINT Bridge]
    B --> E[DD Bridge]
    B --> F[Meta Pattern Engine]
    B --> G[Entity Store]
    C --> H[Prismatic Academy]
    D --> I[Prismatic OSINT Core]
    E --> J[Prismatic DD]
```

### 2.2 Strom supervize

Meta Registry běží jako supervidovaný GenServer s bridge moduly inicializovanými při spuštění. Entity store poskytuje lokální cachování pro cross-system rozlišování entit.

### 2.3 Tok dat

1. Cross-system dotazy přicházejí na fasádu Meta Registry
2. Meta Registry Core dispečuje na vhodné bridge moduly
3. Bridge moduly překládají dotazy do subsystémově specifických formátů
4. Výsledky jsou normalizovány do sjednoceného entitního schématu
5. Meta Pattern Engine identifikuje cross-system vzorce
6. Federované výsledky vraceny s trasováním provenience

---

## 3. Detaily implementace

### 3.1 Klíčové moduly

- `PrismaticMetaRegistry`: Hlavní fasádový modul
- `PrismaticMetaRegistry.Application`: OTP application supervisor
- `PrismaticMetaRegistry.MetaRegistry`: Centrální registry GenServer
- `PrismaticMetaRegistry.Entity`: Sjednocené entitní schéma
- `PrismaticMetaRegistry.MetaPattern`: Cross-system definice vzorců
- `PrismaticMetaRegistry.Bridges.AcademyBridge`: Bridge na registr Academy témat
- `PrismaticMetaRegistry.Bridges.OsintBridge`: Bridge na registr OSINT nástrojů
- `PrismaticMetaRegistry.Bridges.DdBridge`: Bridge na registr DD zdrojů

### 3.2 Správa stavu

- **Registry Cache**: ETS-backed cache sjednocených entit
- **Bridge State**: Per-bridge GenServer stav sledující dostupnost subsystémů
- **Pattern Index**: Zkompilované vzorce pro efektivní cross-system matching

---

## 4. Specifikace API

### 4.1 Veřejné rozhraní

```elixir
@spec search(query :: String.t(), opts :: keyword()) :: {:ok, [entity()]} | {:error, reason()}
@spec get_entity(id :: String.t(), source :: atom()) :: {:ok, entity()} | {:error, reason()}
@spec find_patterns(criteria :: map()) :: {:ok, [meta_pattern()]} | {:error, reason()}
```

---

## 5. Integrace s platformou

- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: Bridge na registr OSINT nástrojů
- **[Prismatic Academy](../prismatic_academy/README.md)**: Bridge na registr témat
- **[Prismatic DD](../prismatic_dd/README.md)**: Bridge na registr zdrojů
- **[Prismatic API](/api)**: REST endpointy na `/api/v1/meta_registry/*`

---

## 6. Implementace & použití

### 6.1 Instalace

```elixir
{:prismatic_meta_registry, in_umbrella: true}
```

### 6.2 Konfigurace

```elixir
config :prismatic_meta_registry,
  cache_ttl: :timer.minutes(5),
  bridges: [:academy, :osint, :dd]
```

---

## 7. Reference

- [Federated Information Systems](https://en.wikipedia.org/wiki/Federated_database_system)
- [Service Registry Pattern](https://microservices.io/patterns/service-registry.html)

---

## Spojte se a přispějte

**Vytvořil [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source pod licencí [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Kontakt](mailto:korczis@gmail.com)
- [Vývojářský portál](/developers/) | [Architektura](/architecture/) | [Seznamte se s autorem](/about/author/)


---

[Zpět na přehled aplikací](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticMetaRegistry`
- `PrismaticMetaRegistry.Application`
- `PrismaticMetaRegistry.Bridges.AcademyBridge`
- `PrismaticMetaRegistry.Bridges.DdBridge`
- `PrismaticMetaRegistry.Bridges.OsintBridge`
- `PrismaticMetaRegistry.Entity`
- `PrismaticMetaRegistry.MetaPattern`
- `PrismaticMetaRegistry.MetaRegistry`
<!-- /RDME:MODULE-INDEX -->
