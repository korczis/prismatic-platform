# Drift Report - 2026-03-29 (ARCHER SUPREME)

**Method**: Direct bash verification vs documented claims
**Scope**: 12 files patched, 19 stale claims corrected
**Verification**: All numbers from `find`/`wc -l`/`grep -c` — zero agent intermediation

## All Corrections Applied

| Metric | Was (stale) | Now (verified) | Files Patched |
|--------|------------|----------------|---------------|
| Source files | 14,817 | **14,978** | README, CLAUDE, .aiad/README |
| Test files | 6,066 | **6,330** | README, CLAUDE, .aiad/README |
| Mix tasks | 506 | **448** | README |
| Pre-commit hooks | 21 | **9** | README, AGENTS, .aiad/registries/doctrine-enforcement.json |
| Workflows (AIAD dir) | 79 | **40** | README (tree comment) |
| Workflows (Claude dir) | 43 | **47** | README (tree comment) |
| Workflows total | 79 | **87** | AGENTS, KNOWLEDGE_INDEX, COMMAND_REGISTRY, AGENT_REGISTRY |
| RDME coverage | 110/94 | **95/94** | CLAUDE |
| Commands (approx) | 225+ | **228** | .claude/README, docs/applications/_index.md, EMERGENCY_DEPLOYMENT |
| Agents (stale) | 1,084 / 1,090+ | **552** | ULTIMATE_BEST_PRACTICES, EMERGENCY_DEPLOYMENT |
| Apps (stale) | 139-142 | **94** | AGENT_REGISTRY, COMMAND_REGISTRY, KNOWLEDGE_INDEX, ULTIMATE_BEST_PRACTICES |
| Source (stale) | 17,613 | **14,978** | AGENT_REGISTRY |
| Tests (stale) | 6,379 | **6,330** | AGENT_REGISTRY |
| Pipelines | 40-45 | **37** | KNOWLEDGE_INDEX, manifest.toml |
| statistics.json | 538/217/28 | **552/228/87** | .aiad/statistics.json (full rewrite) |
| manifest.toml | 45/36/1414 | **37/87/917** | .aiad/manifest.toml |

## Confirmed Correct (No Drift)

| Metric | Value |
|--------|-------|
| Umbrella apps | 94 |
| AIAD agents | 552 |
| AIAD commands | 228 |
| Hex dependencies | 237 |
| Doctrine pillars | 18 declared / 9 pre-commit / 17 CI |

## Files Patched (12 total)

1. README.md — source, test, mix tasks, hooks, workflow tree comments
2. CLAUDE.md — source, test, RDME coverage
3. AGENTS.md — hooks, workflow count
4. .aiad/README.md — source, test
5. .aiad/statistics.json — full rewrite with current counts
6. .aiad/manifest.toml — pipelines, workflows, total
7. .aiad/registries/doctrine-enforcement.json — hooks count
8. .claude/AGENT_REGISTRY.md — workflows, apps, source, test
9. .claude/COMMAND_REGISTRY.md — workflows, apps
10. .claude/KNOWLEDGE_INDEX.md — pipelines, workflows, prompts, commands, apps
11. .claude/README.md — commands
12. docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md — agents, commands, tasks, apps
13. EMERGENCY_DEPLOYMENT_CHECKLIST.md — agents, commands (x2)
14. docs/applications/_index.md — commands

## Wave 2 Fixes (ARCHER SUPREME deep sweep)

15. GLOSSARY.md — agents 285->552 (x2), apps 48->94, workflows 101->87
16. .claude/COMMAND_REGISTRY.md — commands 225->228
17. .claude/KNOWLEDGE_INDEX.md — agents 1,090->552 (x2), commands 225->228, workflows 89->87
18. .claude/AGENT_REGISTRY.md — workflows 79->87

**Total: 29 stale claims corrected across 17 files**

## Root Causes

- **Organic growth**: 161 new source files, 264 new test files since last sync
- **Restructuring**: Mix tasks reorganized (506->448), hooks consolidated (21->9)
- **Stale snapshots**: statistics.json last generated 2026-03-02 (27 days stale)
- **Historical overcounts**: AGENT_REGISTRY/COMMAND_REGISTRY/KNOWLEDGE_INDEX never updated after agent dedup (1,091->552) and app count stabilization
- **Copy-paste drift**: ULTIMATE_BEST_PRACTICES_GUIDE frozen at 2026-03-13 snapshot
