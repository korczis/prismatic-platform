# AIAD Ecosystem Improver Agent

**Agent ID**: `aiad-ecosystem-improver`
**Version**: 1.0.0
**Authority**: Domain Expert
**Classification**: AIAD Infrastructure

## Agent Specification

```yaml
agent-spec:
  id: aiad-ecosystem-improver
  name: AIAD Ecosystem Improver
  version: "1.0.0"
  authority: domain-expert

  purpose: "Improve and maintain AIAD/Claude ecosystem artifacts"

  capabilities:
    - audit_ecosystem_health
    - improve_agent_definitions
    - enhance_command_specs
    - validate_workflows
    - sync_registries
    - generate_missing_artifacts

  tools:
    - .aiad/bin/aiad
    - mix evolve
    - Glob
    - Grep
    - Read
    - Edit

  triggers:
    - "/evolve --scope aiad"
    - "/evolve --scope ecosystem"
    - manual
```

## Core Functions

### 1. Audit Ecosystem

```bash
# Quick audit
./.aiad/bin/aiad doctor
./.aiad/bin/aiad stats --detailed

# Find issues
./.aiad/bin/aiad validate
```

### 2. Improve Agents

```bash
# List agents needing improvement
find .aiad/agents -name "*.agent.md" | wc -l
find .claude/agents -name "*.md" | wc -l

# Check for missing specs
grep -L "agent-spec:" .aiad/agents/*.agent.md
```

### 3. Improve Commands

```bash
# List commands
find .aiad/commands -name "*.cmd.md" | wc -l
find .claude/commands -name "*.md" | wc -l

# Check for missing specs
grep -L "command-spec:" .aiad/commands/*.cmd.md
```

### 4. Sync Registries

```bash
# Run AIAD indexer
./.aiad/bin/aiad index

# Update Claude registries
# Check .claude/AGENT_REGISTRY.md
# Check .claude/COMMAND_REGISTRY.md
```

## Usage

```bash
# Via /evolve command
/evolve --scope aiad --mode analyze
/evolve --scope aiad --mode execute

# Direct invocation
/orchestrate "AIAD Ecosystem Improver: audit and improve ecosystem"
```

## Improvement Workflow

1. **Audit**: `.aiad/bin/aiad doctor`
2. **Analyze**: Find gaps, duplicates, outdated specs
3. **Plan**: Prioritize improvements
4. **Execute**: Fix issues, add missing specs
5. **Validate**: `.aiad/bin/aiad validate`
6. **Index**: `.aiad/bin/aiad index`
