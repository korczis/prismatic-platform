# Modul Koordinace Agentů (Agent Coordination Module)

## 🇨🇿 Manažerské shrnutí

Modul **Agent Coordination** definuje architekturu, autoritní hierarchii a routing patterny pro 552-agent ekosystém platformy Prismatic. Načítá se při všech úkolech vyžadujících orchestraci více agentů — komplexní cross-domain mise, eskalace, paralelní execution napříč doménami nebo výběr správného specialisty pro daný úkol.

Ekosystém obsahuje **552 AIAD agentů** napříč všemi doménami, z nichž **223 je runtime agentů** (aktivních za běhu) a **20 color-team agentů** rozdělených do 6 bezpečnostních týmů. K dispozici je **228 AIAD příkazů** pro jejich invokaci. Hlavní vstupní body koordinace jsou tři: `/mycelialize "task"` (Living Intelligence, doporučeno pro 95 % úkolů — používá mycelial network propagaci), `/orchestrate "task"` (AI-powered routing, legacy compatible) a `/archer-supreme "mission"` (COSMIC CLEARANCE pro nemožné mise s nejvyšší autoritou a strict quality enforcement).

Autoritní hierarchie je čtyřvrstvá: **ARCHER SUPREME** (COSMIC CLEARANCE) pro nemožné mise → **Supreme Commander** (SUPREME) pro multi-domain koordinaci → **Strategic Command** (COMMAND) pro cross-domain workflows → **Domain Specialists** (SPECIALIST) pro doménové úkoly. Eskalační cesta jde zdola nahoru: `/orchestrate` → domain specialists → coordinators → supreme commanders → ARCHER SUPREME. Discovery agentů je dynamický přes `./.aiad/bin/aiad index` a verifikace přes `mix stats --summary`.

Typické use-cases: nasazení 16 paralelních agentů pro Credo cleanup marathon, koordinace red-team + blue-team v purple-team cvičení, `/mycelialize` pro autonomní propagaci performance optimalizace napříč 142 umbrella aplikacemi, ARCHER SUPREME pro plné platform audity. Návaznost: agenti orchestrují všechny ostatní moduly — [Security](../security/security.md) (color teams), [Features](../features/features.md) (OSINT toolbox), [Quality](../quality.md) (quality gates), [Evolution](../evolution/evolution.md) (mycelial propagation). Plný katalog v [Agent Registry](../../AGENT_REGISTRY.md).

## Original English content

## Ecosystem Scale
- 552 AIAD agents across all domains
- 223 runtime agents
- 20 color-team agents across 6 security teams
- 228 AIAD commands

## Primary Coordination Commands
```bash
/mycelialize "task"        # Living Intelligence (95% of tasks)
/orchestrate "task"        # AI-powered routing (legacy compatible)
/archer-supreme "mission"  # COSMIC CLEARANCE (impossible missions)
```

## Authority Hierarchy
1. ARCHER SUPREME (COSMIC CLEARANCE) - Impossible missions
2. Supreme Commander (SUPREME) - Multi-domain coordination
3. Strategic Command (COMMAND) - Cross-domain workflows
4. Domain Specialists (SPECIALIST) - Domain-specific tasks

## Escalation Path
Start with `/orchestrate` > domain specialists > coordinators > supreme commanders > ARCHER SUPREME

## Agent Discovery
```bash
./.aiad/bin/aiad index     # Index all agents
mix stats --summary        # Agent count verification
```

## Cross-References
- [Agent Registry](../../AGENT_REGISTRY.md) - Complete catalog
- [AIAD Standard](../../../.aiad/README.md) - Agent specification format
- [Command Registry](../../COMMAND_REGISTRY.md) - Command patterns
