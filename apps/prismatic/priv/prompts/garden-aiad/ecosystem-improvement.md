+++
title = "AIAD/Claude Ecosystem Improvement Prompts"
description = "Praktické prompty pro vylepšování .aiad/ a .claude/ ekosystému."
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "ecosystem-improvement"]
source = "aiad/prompts"
source_file = ".aiad/prompts/ecosystem-improvement.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 380
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# AIAD/Claude Ecosystem Improvement Prompts

Praktické prompty pro vylepšování .aiad/ a .claude/ ekosystému.

## Quick Audit

```
Proveď rychlý audit AIAD ekosystému:
1. Spusť: ./.aiad/bin/aiad doctor
2. Spusť: ./.aiad/bin/aiad stats --detailed
3. Reportuj nalezené problémy
```

## Agent Improvement

```
Vylepši agent definice:
1. Najdi agenty bez agent-spec: grep -L "agent-spec:" .aiad/agents/*.agent.md
2. Pro každý chybějící spec přidej YAML blok
3. Validuj: ./.aiad/bin/aiad validate agents
```

## Command Improvement

```
Vylepši command definice:
1. Najdi commands bez command-spec: grep -L "command-spec:" .aiad/commands/*.cmd.md
2. Pro každý chybějící spec přidej YAML blok
3. Validuj: ./.aiad/bin/aiad validate commands
```

## Registry Sync

```
Synchronizuj registry:
1. Spusť: ./.aiad/bin/aiad index
2. Porovnej .aiad/aiad-index.json s .claude/AGENT_REGISTRY.md
3. Aktualizuj nesrovnalosti
```

## Full Ecosystem Evolution

```
/evolve --scope aiad --mode full

Nebo manuálně:
1. ./.aiad/bin/aiad doctor
2. ./.aiad/bin/aiad validate
3. Oprav nalezené problémy
4. ./.aiad/bin/aiad index
5. Aktualizuj CLAUDE.md statistiky
```

## Add New Agent

```
Vytvoř nového agenta:
1. Zkopíruj template: cp .aiad/agents/_template.agent.md .aiad/agents/my-agent.agent.md
2. Uprav agent-spec YAML
3. Přidej capabilities a usage
4. Validuj: ./.aiad/bin/aiad validate agents
5. Indexuj: ./.aiad/bin/aiad index
```

## Add New Command

```
Vytvoř nový command:
1. Zkopíruj template: cp .aiad/commands/_template.cmd.md .aiad/commands/my-command.cmd.md
2. Uprav command-spec YAML
3. Přidej parameters a examples
4. Validuj: ./.aiad/bin/aiad validate commands
5. Indexuj: ./.aiad/bin/aiad index
```

## Quality Check

```
Zkontroluj kvalitu ekosystému:
1. Agents with specs: grep -l "agent-spec:" .aiad/agents/*.agent.md | wc -l
2. Commands with specs: grep -l "command-spec:" .aiad/commands/*.cmd.md | wc -l
3. Total agents: find .aiad/agents -name "*.agent.md" | wc -l
4. Total commands: find .aiad/commands -name "*.cmd.md" | wc -l
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
