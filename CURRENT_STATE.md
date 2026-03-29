# Prismatic Platform - Authoritative Current State

**Generated**: 2026-03-29 (ARCHER SUPREME pass, bash-verified)
**Method**: Direct `find` / `wc -l` / `grep -c` commands — zero agent intermediation
**Authority**: This file is the single source of truth. All other docs MUST match these numbers.

## Core Metrics

| Metric | Count | Verification Command |
|--------|-------|---------------------|
| Umbrella apps (apps/*/mix.exs) | **94** | `ls -d apps/*/mix.exs \| wc -l` |
| Lib files (.ex in apps/*/lib/) | **6,229** | `find apps/*/lib -name '*.ex' \| wc -l` |
| Test files (.exs in apps/*/test/) | **6,330** | `find apps/*/test -name '*.exs' \| wc -l` |
| Source files (.ex+.exs in apps/) | **14,978** | `find apps/ \( -name '*.ex' -o -name '*.exs' \) \| wc -l` |
| Mix task modules | **448** | `find apps/*/lib/mix/tasks -name '*.ex' \| wc -l` |
| LiveView modules | **14** | `grep -rl 'use.*Phoenix.LiveView' apps/ --include='*.ex' \| wc -l` |
| READMEs in apps/ | **95** | `find apps/ -maxdepth 2 -name README.md \| wc -l` |
| Hex dependencies | **237** | `grep -c '"' mix.lock` |

## AIAD Metrics

| Metric | Count | Verification Command |
|--------|-------|---------------------|
| AIAD agents (excl. backups) | **552** | `find .aiad/agents/ -name '*.agent.md' -not -path '*/backups/*' \| wc -l` |
| AIAD agent backups | **539** | `find .aiad/agents/backups/ -name '*.agent.md' \| wc -l` |
| AIAD commands | **228** | `find .aiad/commands/ -name '*.cmd.md' \| wc -l` |
| AIAD pipelines | **37** | `wc -l < .aiad/pipelines/registry.jsonl` |
| Workflows (.claude/) | **47** | `find .claude/workflows/ -type f \| wc -l` |
| Workflows (.aiad/) | **40** | `find .aiad/workflows/ -type f \| wc -l` |
| Workflows (total) | **87** | Sum of above |
| Skill definitions | **230** | `find .claude/skills/ -name '*.md' \| wc -l` |
| Prompts | **13** | From statistics.json |

## Infrastructure Metrics

| Metric | Count | Verification Command |
|--------|-------|---------------------|
| Hook scripts (.claude/hooks/) | **7** | `ls .claude/hooks/ \| wc -l` |
| Hook scripts (.aiad/hooks/) | **2** | `ls .aiad/hooks/ \| wc -l` |
| Hook scripts (total) | **9** | Sum of above |

## Doctrine Enforcement

| Layer | Count | Details |
|-------|-------|---------|
| Declared pillars | **18** | 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE |
| Pre-commit blocking | **9** | ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DOCS/DEPS/RDME |
| CI enforced | **17** | All except 3NL (no enforcement module) |

## Verification Warning

Agent-based glob counts are UNRELIABLE for "umbrella apps" — nested directories like `apps/prismatic_ir_pvm/apps/` cause overcounting. Always verify with `ls -d apps/*/mix.exs | wc -l`.
