# NMND Enforcement Skill

The Prismatic Platform operates under the NO MERCY, NO DOUBTS doctrine. This skill documents the enforcement requirements and verification commands.

## Core Doctrine

**NO MERCY** - Zero tolerance for incomplete implementations, quality violations, or untested code.
**NO DOUBTS** - Full investigation before acting, decisive execution after deciding.

## Enforcement Block (REQUIRED in all AIAD components)

Every agent, command, workflow, policy, and fragment MUST include:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Verification Commands

```bash
# Quick compliance check
/nmnd

# Full status with details
/nmnd-status

# Check specific scope
/nmnd-status --scope agents
/nmnd-status --scope commands
/nmnd-status --scope workflows

# Verbose output with violation details
/nmnd-status --verbose

# Auto-fix missing enforcement blocks
/nmnd-fix

# Dry run to preview fixes
/nmnd-fix --dry-run
```

## Violation Levels

| Level | Description | Action |
|-------|-------------|--------|
| L1 | Minor deviation (missing version) | Warning + Immediate correction |
| L2 | Quality violation (missing block) | Block + Required correction |
| L3 | Incomplete delivery | Rejection + Restart |
| L4 | Doubt-compromised decision | Rejection + Supreme Review |

## Forbidden Actions

- Stubs, mocks, placeholders in lib/ code
- TODO/FIXME/XXX comments in lib/ code
- Hardcoded values (use config/env)
- `raise "not implemented"` patterns
- Naive or temporary implementations

## Integration Points

### Pre-Commit Hook

```bash
# Phase in .githooks/pre-commit
/nmnd-status
if [ $? -ne 0 ]; then
  echo "NMND violations detected"
  exit 1
fi
```

### Quality Gates

NMND compliance is checked as part of `mix quality.gates`.

## Mantras

| Phase | Mantra |
|-------|--------|
| Pre-Execution | "I will execute without mercy. I will act without doubt." |
| During Execution | "No shortcuts. No compromises. No excuses." |
| Post-Execution | "Verified. Validated. Victorious." |

## Key Files

- `.aiad/doctrine/no-mercy-no-doubts.doctrine.md` - Full doctrine specification
- `.aiad/policies/no-mercy-no-doubts-enforcement.policy.md` - Enforcement policy
- `.aiad/commands/nmnd-status.cmd.md` - Status command specification
- `.aiad/commands/nmnd-fix.cmd.md` - Auto-fix command specification
- `.aiad/commands/nmnd.cmd.md` - Quick alias command

## Rules (NON-NEGOTIABLE)

- Every AIAD component MUST have enforcement block
- Doctrine version MUST be 2.0.0
- Compliance MUST be "mandatory"
- Violations BLOCK all merges
- No bypass flags permitted

## Related Skills

- `quality-gates.md` - Quality verification workflow
- `testing-patterns.md` - Test requirements
- `aiad-standard.md` - AIAD component structure
