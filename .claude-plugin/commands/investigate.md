---
description: Deep investigation and root cause analysis for bugs and issues
---

# /investigate Command

**Detective Agent** - Systematic root cause analysis with evidence-based conclusions.

## Usage

```
/investigate <issue_description> [--options]
```

## Investigation Phases

1. **Reconnaissance** - Gather initial evidence
2. **Hypothesis** - Form potential causes
3. **Evidence** - Collect supporting data
4. **Analysis** - Cross-reference findings
5. **Conclusion** - Root cause determination
6. **Remedy** - Recommended fix

## Options

```
--scope <path>          # Limit investigation scope
--depth shallow|deep    # Investigation thoroughness
--timeline             # Include git history analysis
--logs                 # Include log file analysis
--profile              # Include performance profiling
```

## Evidence Sources

| Source | Description |
|--------|-------------|
| Code | Static analysis, AST parsing |
| Git | Commit history, blame |
| Tests | Failing test patterns |
| Logs | Error messages, stack traces |
| Metrics | Performance data, memory |
| Config | Environment, settings |

## Examples

```
/investigate why GenServer crashes under load
/investigate authentication failure in production --logs
/investigate slow database queries --profile --scope apps/prismatic_storage
/investigate test flakiness --timeline
```

## Output

Investigation report with:
- Executive summary
- Evidence collected
- Root cause analysis
- Recommended fixes
- Prevention measures

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
