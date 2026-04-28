# Modulární systém — Prismatic Platform (Module System)

## 🇨🇿 Manažerské shrnutí

Tento README slouží jako vstupní bod do modulárního systému Prismatic Platform pro LLM agenty. Architektura je třívrstvá: Tier 1 jádro (vždy načtené první), Tier 2 doménové moduly (načítají se podle typu úkolu), Tier 3 reference materiály (lookup tabulky, command registry, protocol details). Tato hierarchie umožňuje hyper-efektivní LLM consumption — agent načte jen ty moduly, které potřebuje, a šetří context window.

V praxi: pokud agent dostane úkol "implementuj feature X", začne načtením Tier 1 core (platform statistics, current state), pak vybere relevantní Tier 2 doménový modul (development, features, security, atd.), a zatímco zpracovává úkol, případně načte Tier 3 referenci (konkrétní command spec, protocol detail). Žádný agent nezačíná tím, že načte všech 30+ modulů — to by zhoršilo kvalitu odpovědí.

Modular systém koresponduje s doctrine pillar architekturou — Tier 1 obsahuje pillar definice (3NL/NMND/NWB/atd.), Tier 2 dokumentuje, jak se pillars projevují v jednotlivých doménách, Tier 3 poskytuje validation commands a debugging recipes. Celkově ~30 modulů, postupně přibývají s vývojem platformy.

CZE pilíř je integrován — tier 1 + tier 2 moduly jsou bilingvní (CZ executive summary + EN technical body), tier 3 reference může být primárně EN (lookup tabulky s Czech translations kde dává smysl). Tento README je sám tier-1 a slouží jako rozcestník.

## Original English content

Three-tier modular architecture for hyper-efficient LLM consumption.

## Tier 1: Core (Always Load First)
- [core/core-platform.md](core/core-platform.md) - Platform statistics, achievements, current state

## Tier 2: Domains (Load by Task Type)
- [domains/development/development.md](domains/development/development.md) - Elixir/OTP standards
- [domains/features/features.md](domains/features/features.md) - OSINT, Academy, API, Perimeter, DD
- [domains/security/security.md](domains/security/security.md) - Color-team ops, threat analysis
- [domains/agents/](domains/agents/) - Agent coordination, specialized, infrastructure, color-team
- [domains/infrastructure/infrastructure.md](domains/infrastructure/) - Architecture, deployment
- [domains/evolution/evolution.md](domains/evolution/) - SEADF, auto-evolution, quality
- [domains/quality.md](domains/quality.md) - Quality gates, enforcement

## Tier 3: Reference
- [reference/commands/core-commands.md](reference/commands/core-commands.md) - Platform commands
- [reference/protocols/core-enforcement-protocols.md](reference/protocols/core-enforcement-protocols.md) - Doctrine enforcement
