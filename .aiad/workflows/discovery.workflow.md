# Discovery Workflow — Latent Value Extraction

**Workflow ID**: discovery
**Version**: 1.0.0
**Drives**: `/discover` skill
**Protocol**: [.aiad/prompts/discover.prompt.md](../prompts/discover.prompt.md)

> 🇨🇿 Resumable 8-krokový pipeline pro evidence-backed objevování skryté hodnoty.
> Každý krok zapisuje dílčí evidenci → běh lze přerušit a navázat.

## Pipeline

```
STEP A — GROUND
  in:  .claude/{KNOWLEDGE_INDEX,AGENT_REGISTRY,COMMAND_REGISTRY}.md, .claude/graphs/*
       mix prismatic.stats.validate
  out: baseline.json {apps, agents, commands, source_files} — citovaná čísla, žádné odhady

STEP B — TOPOLOGY
  in:  git_trees AST cache, apps/*/mix.exs deps, supervision trees
  out: dependency map, bounded contexts, shared engines

STEP C — CAPABILITY
  in:  STEP B + targeted code reads
  out: capability[] {name, modules[path:line], state, evidence}

STEP D — LATENT (scoring)
  in:  capability[]
  out: scored[] {eng_cost, visibility, presentation, commercial, glue, demo, leverage}

STEP E — COMPOSITION
  in:  scored[]
  out: composition[] {uses[path:line], glue_hours, demo_value, confidence} — JEN glue

STEP F — SURFACE
  in:  Glob(*_live.ex), routers, assets (Chart.js/Cytoscape/p5), API routes
  out: surface[] {liveviews, dashboards, graphs, apis} — demo/screenshot kandidáti

STEP G — CRITIQUE
  in:  full repo view
  out: critique[] {duplicates, dead_code, abandoned, missing_integrations}

STEP H — SYNTHESIZE
  in:  all above
  out: Repository Atlas (12 sekcí) → .claude/session-context/<date>-discovery-atlas-<scope>.md
```

## Parallelization

Full-repo běh: jeden `Explore` agent na doménu (read-only fan-out), STEP C–F paralelně.
Syntéza (STEP H) zůstává v hlavní smyčce. Agenti vrací strukturovaná data, ne prózu.

## Scope modes

- `--depth poc --scope <domain>`: STEP A–H jen nad jednou doménou (validační vzorek)
- `--depth full`: celý repo, všech 95+ apps

## Quality gates

- [ ] Každá položka v sekcích 3–11 má `path:line` evidence
- [ ] Žádné greenfield doporučení
- [ ] Baseline čísla citovaná z `mix prismatic.stats.validate`, ne odhadnutá
- [ ] Output SCTX-compliant (datum v názvu)
- [ ] Termination: „nelze najít další evidence-backed schopnost"

## Termination

Workflow končí, až nelze najít další schopnost podloženou důkazem v rozsahu.
Žádné dopisování do počtu, žádné spekulace na konec.
