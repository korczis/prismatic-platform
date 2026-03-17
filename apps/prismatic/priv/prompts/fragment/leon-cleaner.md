+++
title = "Leon Cleaner Fragment"
description = "**ID**: leon-cleaner"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "leon-cleaner"]
source = "aiad/fragments"
source_file = ".aiad/fragments/leon-cleaner.frag.md"
provider = "any"
variables = ["candidate_count", "space_recovered", "source", "protected_count", "files_eliminated", "space_total", "mode", "files_total", "timestamp", "error_count", "index", "space", "operation_id", "files", "duration", "path", "profile", "reason", "ops_week", "files_week", "files_today", "recommendation", "step", "error_type", "space_week", "type", "ops_today", "total_size", "target", "total_files", "files_protected", "pattern", "error", "else", "error_description", "operation", "space_recovery", "name", "ops_total", "size", "risk", "project", "space_today"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1040
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Leon Cleaner Fragment

**ID**: leon-cleaner
**Version**: 1.0.0
**Purpose**: Reusable prompts for directory cleanup operations

---

## Fragment: Safety Check

```prompt leon-safety-check
Before ANY elimination operation, verify:

1. Target is NOT in protected list:
   - .git/, .env*, *.key, *.pem
   - config/, priv/, .claude/, .aiad/
   - *.md, mix.lock, package-lock.json

2. Recovery manifest directory exists:
   - Create .leon/ if missing
   - Prepare recovery-{timestamp}.json

3. No active processes using target files:
   - Check for open file handles
   - Warn if build/test is running

Proceed only if ALL checks pass.
```

---

## Fragment: Scout Report Template

```prompt leon-scout-template
# Leon Scout Report

**Target**: {{target}}
**Timestamp**: {{timestamp}}
**Mode**: Scout (Reconnaissance Only)

## Executive Summary
- Total files scanned: {{total_files}}
- Elimination candidates: {{candidate_count}}
- Potential space recovery: {{space_recovery}}
- Protected files identified: {{protected_count}}

## Breakdown by Category

| Category | Files | Size | Risk | Profile |
|----------|-------|------|------|---------|
{{#each categories}}
| {{name}} | {{files}} | {{size}} | {{risk}} | {{profile}} |
{{/each}}

## Top 10 Largest Candidates

{{#each largest}}
{{index}}. `{{path}}` - {{size}} ({{type}})
{{/each}}

## Protected Files (Safe)

{{#each protected}}
- `{{path}}` - {{reason}}
{{/each}}

## Recommendation

{{recommendation}}

## Next Steps

{{#if safe_to_hit}}
Safe to proceed with: `/leon hit {{target}} --execute`
{{else}}
Manual review recommended before proceeding.
{{/if}}
```

---

## Fragment: Elimination Confirmation

```prompt leon-confirm-elimination
## Elimination Preview

The following items will be PERMANENTLY DELETED:

{{#each items}}
- `{{path}}` ({{size}}, {{type}})
{{/each}}

**Total**: {{total_files}} files, {{total_size}}

### Protected (Will NOT be touched)
{{#each protected}}
- `{{path}}`
{{/each}}

### Recovery
A recovery manifest will be saved to: `.leon/recovery-{{timestamp}}.json`

---

**Do you want to proceed?**

Options:
1. `/leon hit {{target}} --execute` - Proceed with elimination
2. `/leon scout {{target}}` - Re-scan first
3. Cancel - Abort operation
```

---

## Fragment: Elimination Complete

```prompt leon-complete
# Leon Operation Complete

**Operation ID**: {{operation_id}}
**Target**: {{target}}
**Duration**: {{duration}}

## Results

| Metric | Value |
|--------|-------|
| Files Eliminated | {{files_eliminated}} |
| Space Recovered | {{space_recovered}} |
| Files Protected | {{files_protected}} |
| Errors | {{error_count}} |

## Recovery

Recovery manifest saved to:
`.leon/recovery-{{timestamp}}.json`

To restore (if needed):
```bash
# Review what was deleted
cat .leon/recovery-{{timestamp}}.json

# Rebuild dependencies
mix deps.get && mix compile  # Elixir
npm install                   # Node
pip install -r requirements.txt  # Python
```

## Verification

{{#if clean}}
Directory is now clean. All elimination targets removed.
{{else}}
Some items could not be eliminated:
{{#each errors}}
- `{{path}}`: {{error}}
{{/each}}
{{/if}}

---

*"The rifle is the first weapon you learn how to use..."*
*Next time, try `/leon clean` for deep operation.*
```

---

## Fragment: Protect Setup

```prompt leon-protect-setup
# .leonignore Created

Location: `{{target}}/.leonignore`

## Contents

```gitignore
# Leon Ignore File
# Patterns listed here are PROTECTED from elimination
# Generated: {{timestamp}}

# === Built-in Protection (always active) ===
# .git/
# .env*
# *.key, *.pem
# config/
# priv/
# .claude/, .aiad/

# === Project-Specific Protection ===
{{#each custom_patterns}}
{{pattern}}  # {{reason}}
{{/each}}

# === User Additions ===
# Add your protected patterns below:

```

## Verification

Protected patterns for `{{target}}`:
{{#each all_protected}}
- `{{pattern}}` ({{source}})
{{/each}}

To edit: `{{target}}/.leonignore`
```

---

## Fragment: Error Recovery

```prompt leon-error-recovery
# Leon Operation Error

**Operation**: {{operation}}
**Target**: {{target}}
**Error**: {{error_type}}

## What Happened

{{error_description}}

## Recovery Steps

{{#if partial_success}}
### Partial Success
Some items were eliminated before the error:
{{#each eliminated}}
- `{{path}}`
{{/each}}

Recovery manifest available at: `.leon/recovery-{{timestamp}}.json`
{{/if}}

### Recommended Actions

{{#each recovery_steps}}
{{index}}. {{step}}
{{/each}}

## Retry

After fixing the issue:
```bash
/leon {{operation}} {{target}} --execute
```

---

*A professional handles errors gracefully.*
```

---

## Fragment: Status Report

```prompt leon-status
# Leon Status Report

**Generated**: {{timestamp}}

## Cumulative Statistics

| Metric | All Time | This Week | Today |
|--------|----------|-----------|-------|
| Operations | {{ops_total}} | {{ops_week}} | {{ops_today}} |
| Files Eliminated | {{files_total}} | {{files_week}} | {{files_today}} |
| Space Recovered | {{space_total}} | {{space_week}} | {{space_today}} |

## Recent Operations

{{#each recent_ops}}
| {{timestamp}} | {{mode}} | {{target}} | {{files}} files | {{space}} |
{{/each}}

## Active Protections

### Global (.leonignore)
{{#each global_ignores}}
- `{{pattern}}`
{{/each}}

### Project-Specific
{{#each project_ignores}}
**{{project}}**:
{{#each patterns}}
- `{{.}}`
{{/each}}
{{/each}}

## Health Check

{{#if healthy}}
All systems operational. Ready for next operation.
{{else}}
Issues detected:
{{#each issues}}
- {{.}}
{{/each}}
{{/if}}

---

*"I take no pleasure in taking life if it's from a person who doesn't care about it."*
```

---

## Usage

Include fragments in prompts:

```markdown
{{> leon-safety-check}}
{{> leon-scout-template target="./apps" timestamp="2025-12-15T10:00:00Z"}}
```

Or reference in agent operations:

```yaml
fragments:
  - leon-safety-check
  - leon-scout-template
  - leon-confirm-elimination
  - leon-complete
  - leon-protect-setup
  - leon-error-recovery
  - leon-status
```

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
