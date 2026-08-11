# /discover — Latent Value Extraction Command

**ID**: discover
**Version**: 1.0.0
**Category**: developer-experience
**Classification**: LATENT_VALUE_EXTRACTION
**Priority**: P1

> 🇨🇿 **Účel**: Objevit skryté schopnosti, nedokončené poklady a kompozice, které vytvoří
> viditelnou hodnotu bez psaní nového jádra. Discovery, ne implementace.

## Synopsis

```bash
/discover [--scope DOMAIN] [--maps M1,M2,...] [--depth poc|full] [--write]
```

## Options

| Flag | Default | Popis |
|---|---|---|
| `--scope DOMAIN` | (celý repo) | Omez na jednu doménu (osint, graph, dd, agents, …) |
| `--maps LIST` | all | Vyber mapy: `capability,topology,value,narrative,attention,leverage` |
| `--depth poc\|full` | full | `poc` = vzorek na jedné doméně (10–15 min), `full` = celý atlas (30–60 min) |
| `--write` | off | Zapíše versioned atlas do `.claude/session-context/` |

## Behavior

1. Načte protokol [.aiad/prompts/discover.prompt.md](../prompts/discover.prompt.md) (závazná pravidla).
2. Vytěží existující discovery engine (`git_trees`, `agents.discover`, knowledge graph, registry, grafy).
3. Provede 8-krokový exploration algorithm (GROUND → TOPOLOGY → CAPABILITY → LATENT →
   COMPOSITION → SURFACE → CRITIQUE → SYNTHESIZE).
4. Vyprodukuje Repository Atlas se 12 sekcemi, každá položka s `path:line` evidence.

## Invariants (auto-reject při porušení)

- Evidence contract: tvrzení bez `path:line` se nezapisuje (NMND/NCLB).
- No greenfield: zakázán rewrite/migrace/nový framework/DB/frontend/AI stack/jazyk.
- No quotas: žádné „Top N" kvůli číslu.
- No fabrication: žádné vymyšlené moduly/routy/testy/produkty/metriky.

## Functional Layer

- Skill: [.claude/skills/discover/SKILL.md](../../.claude/skills/discover/SKILL.md)
- Prompt: [.aiad/prompts/discover.prompt.md](../prompts/discover.prompt.md)
- Workflow: [.aiad/workflows/discovery.workflow.md](../workflows/discovery.workflow.md)

## Related

- `/route-align` — route-driven topology (sdílí evidence-first filozofii)
- `/analyze` — system analysis
- `/architect` — design decisions (downstream konzument atlasu)
