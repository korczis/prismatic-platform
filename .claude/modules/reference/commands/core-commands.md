# Reference jádrových příkazů (Core Commands Reference)

## 🇨🇿 Manažerské shrnutí

Tento reference dokument katalogizuje 228 AIAD příkazů Prismatic Platform organizovaných podle frequency a use-case. Primární příkazy pokrývají 95 % typických úkolů — `/mycelialize` pro AI-asistovanou orchestraci, `/orchestrate` pro multi-agent koordinaci, `/archer-supreme` pro strict quality enforcement mode. Sekundární a specialized příkazy řeší konkrétní operace v doménách OSINT, M&A, due-diligence, security, deployment, atd.

V praxi: když uživatel nebo AI agent neví, který příkaz použít, prostuduje tento reference. Příkazy jsou organizovány hierarchicky — nejprve podle frequency (primární/sekundární/specialized), pak podle domény. Každý příkaz má svou vlastní specifikaci v `.aiad/commands/<jméno>.cmd.md`, kde je detailní popis parametrů, behavior a integration.

Tento reference je tier-3 lookup tabulka — nikdo ji nečte celou, agent ji načte když potřebuje konkrétní příkaz. Pro discovery existuje slash-command interface, který automaticky filtruje podle current context (agent typing matches, recent usage, doménová relevance).

## Original English content

## Primary Commands (95% of tasks)
```bash
/mycelialize "mission"    # Living Intelligence orchestration (RECOMMENDED)
/orchestrate "task"       # AI-powered agent routing
/archer-supreme "mission" # COSMIC CLEARANCE (impossible missions)
```

## Development Commands
```bash
/code "feature"           # Code generation
/fix "bug"                # Bug resolution + regression tests
/test "requirements"      # Test generation
/optimize "target"        # Performance optimization
/refactor "improvement"   # Code restructuring
/explain "code/concept"   # Code explanation
```

## Quality & Validation
```bash
just quality              # Standard quality gates
just quality-ultimate     # Ultimate enforcement
just validate-doctrine    # 17-pillar doctrine check
just test                 # Full test suite
```

## Deployment
```bash
just deploy-production    # Full deploy pipeline
just smoke-test prod      # Quick health check
just production-status    # Current status
just production-recover   # Emergency recovery
```

## Intelligence & Investigation
```bash
/investigate "target"     # General intelligence
/osint-investigate "target" # OSINT operations
/ma-analyze "deal"        # M&A due diligence
/presales "RFP"           # Pre-sales coordination
```

## Platform Management
```bash
mix stats --summary       # Platform overview
mix aiad.index --dry-run  # Agent discovery
mix nclb.validate         # Claim validation
/evolve "mission"         # Platform evolution
/debrief                  # Session debrief
```

## Full Command Registry
See [Command Registry](../../COMMAND_REGISTRY.md) for all 225 commands.
