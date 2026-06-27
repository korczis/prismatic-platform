---
name: discover
description: Evidence-backed latent value discovery — maps hidden capabilities, compositions, and demo-ready surfaces from existing code without writing new core
argument-hint: "[--scope DOMAIN] [--maps capability,value,leverage] [--depth poc|full] [--write]"
allowed-tools: Task, Read, Grep, Glob, Bash, Write
version: 1.0.0
category: developer-experience
classification: LATENT_VALUE_EXTRACTION
operational-authority: Repository-Wide Capability Cartography
mission-type: Capability discovery, composition synthesis, demo/surface inventory, brutal review
auto-routing: Explore + architecture + analyze + qa
output: REPOSITORY ATLAS (capability/topology/value/narrative/attention/leverage maps)
requires-user-input: false
interactive: false
estimated-duration: 10-60 minutes (poc 10-15, full 30-60)
success-metrics: Every claim cites path:line; zero greenfield recommendations; leverage shortlist actionable
quality-gates: evidence contract, existing-engine grounding, no-quota discipline, SCTX-compliant output
---

# Discover Skill — Latent Value Extraction

> **Operační mandát**: Objevit skryté schopnosti a kompozice, které vytvoří viditelnou hodnotu
> **bez psaní nového jádra**. `max(viditelná hodnota) / min(nový kód)`. Porozumění před implementací.

## Funkce

Repository-wide capability cartography která:
1. **Vytěží existující discovery engine** (`git_trees`, `agents.discover`, knowledge graph, registry, grafy) — nezačíná od nuly
2. **Přemapuje filesystem → schopnosti** nezávisle na hranicích aplikací
3. **Najde buried treasures** — vysoký engineering, nízká viditelnost, malé glue
4. **Syntetizuje kompozice** — existující A+B+C → produkt, odhad JEN glue
5. **Inventarizuje demo-ready surfaces** — LiveViews, dashboardy, grafy, API
6. **Brutálně reviewuje** — duplicity, dead code, opuštěné prototypy
7. **Zapíše versioned atlas** do `.claude/session-context/<date>-discovery-atlas-<scope>.md`

**Protokol**: [.aiad/prompts/discover.prompt.md](../../../.aiad/prompts/discover.prompt.md) — závazná pravidla,
evidence contract, exploration algorithm, scoring model, output spec.

## Usage Patterns

```bash
/discover                                    # full repo atlas (30-60 min)
/discover --scope osint --depth poc          # proof-of-concept na jedné doméně (10-15 min)
/discover --scope graph --maps capability,leverage
/discover --depth full --write               # full + zapíše versioned atlas
```

## Operational Workflow

Skill exekuuje 8-krokový algoritmus z protokolu (sekce 2):

### STEP A — GROUND
- Načti `.claude/{KNOWLEDGE_INDEX,AGENT_REGISTRY,COMMAND_REGISTRY}.md` + `.claude/graphs/*`
- Zaznamenej baseline z `mix prismatic.stats.validate` (žádné odhady — citovaná čísla)

### STEP B — TOPOLOGY
- Z `git_trees` AST cache + `apps/*/mix.exs` deps + supervision trees → dependency mapa
- Identifikuj bounded contexts, shared infra, reusable engines

### STEP C — CAPABILITY
- Přemapuj moduly → schopnosti (ignoruj hranice apps). Každá: `{název, path:line, stav, evidence}`

### STEP D — LATENT
- Skóruj (engineering_cost / visibility / presentation / commercial / glue / demo)
- Vyzdvihni high-engineering + low-visibility

### STEP E — COMPOSITION
- Najdi nepropojené dvojice/trojice schopností. Odhadni glue v hodinách, NE nový engine

### STEP F — SURFACE
- Inventarizuj LiveViews (`*_live.ex`), dashboardy, grafy (Chart.js/Cytoscape/p5), API routy

### STEP G — CRITIQUE
- Duplicitní domény, dead code, opuštěné prototypy, chybějící integrace, accidental complexity

### STEP H — SYNTHESIZE
- Sestav atlas (protokol sekce 5). Seřaď podle leverage, ne podle počtu. Zapiš (při `--write`)

## Agent Coordination

Pro full-repo běh paralelizuj přes `Explore` agenty (read-only fan-out), jeden na doménu:

```
Task(Explore): "Inventory <domain> capabilities with path:line evidence, no greenfield"
```

Syntéza zůstává u hlavní smyčky. Agenti vrací strukturovaná data, ne prózu pro člověka.

## Output Formats

### Capability entry (sekce 3 atlasu)
```
Capability: Entity Resolution
  Modules:    apps/prismatic/lib/.../entity_resolver.ex:42  (evidence)
  State:      production | prototype | disabled | orphaned
  Scores:     eng=5 vis=2 present=4 commercial=4 glue=8h demo=yes
  Leverage:   HIGH — high engineering, near-zero visibility
```

### Composition entry (sekce 6)
```
Composition: OSINT + Graph + Timeline → Signal Reactor
  Uses:       <module path:line>, <module path:line>, <module path:line>
  New core:   NONE (forbidden)
  Glue:       ~12h (wire timeline feed into graph view)
  Demo value: HIGH (5-min investor demo)
  Confidence: medium
```

## Doctrine Compliance

- **Evidence contract**: každé tvrzení cituje `path:line` — jinak vyřazeno (NMND/NCLB)
- **No greenfield**: zakázán rewrite/migrace/nový framework/DB/frontend/AI stack/jazyk
- **No quotas**: žádné „Top N" kvůli číslu — jen evidence-backed položky
- **SCTX**: výstup `.claude/session-context/<YYYY-MM-DD>-discovery-atlas-<scope>.md`
- **CZE**: lidská prosa CZ, identifikátory EN

## Limitations

- Discovery, ne implementace — žádný kód se nepíše (protokol to zakazuje do dokončení mapy)
- Kvalita závisí na pokrytí čtení — `--depth poc` je vzorek, ne kompletní atlas
- Skóre jsou evidence-backed odhady s `confidence`, ne přesné metriky

---

**Classification**: LATENT_VALUE_EXTRACTION
**Authority Level**: Repository-Wide Cartography
**Integration**: Compositional with /architect, /analyze, /investigate, /route-align
**Protocol**: [.aiad/prompts/discover.prompt.md](../../../.aiad/prompts/discover.prompt.md)
**Quality Assurance**: Evidence contract, existing-engine grounding, no-quota discipline
