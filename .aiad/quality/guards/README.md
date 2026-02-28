# Quality Infrastructure Guards

**Version**: 1.0.0  
**Doctrine**: NO MERCY, NO DOUBTS  
**Authority**: AIAD Six Sigma PSYCHO MODE

## Overview

This directory contains the tamper protection guards for the Mycelial Quality Organism (MQO). These guards enforce CODEOWNERS rules and prevent unauthorized modifications to quality infrastructure.

## Authority Levels

| Level | Role | Permissions |
|-------|------|-------------|
| **L1** | Regular Developers | Cannot modify quality infrastructure |
| **L2** | Quality Engineers | Can modify gates but not enforcement |
| **L3** | Platform Architects | Can modify contracts and enforcement |
| **L4** | Supreme Authority | Can modify core tamper detection |

## Components

### Elixir Modules

| Module | Purpose | Authority Required |
|--------|---------|-------------------|
| `authority_validator.ex` | Validates user authority levels | L4 to modify |
| `permission_enforcer.ex` | Enforces file-level permissions | L3 to modify |
| `bypass_detector.ex` | Detects bypass attempts | L4 to modify |
| `tamper_guard.ex` | Comprehensive tamper protection | L4 to modify |

### Shell Scripts

| Script | Purpose | Integration Point |
|--------|---------|------------------|
| `pre-commit-codeowners-guard.sh` | Pre-commit authority validation | `.githooks/pre-commit` |
| `install-codeowners-guard.sh` | Installation script | Manual execution |

### Mix Tasks

```bash
# Check tamper protection status
mix aiad.quality.guard check

# Validate staged changes against CODEOWNERS
mix aiad.quality.guard validate

# List protected files and authority requirements
mix aiad.quality.guard list

# Create baseline for tamper detection
mix aiad.quality.guard baseline

# Generate full security report
mix aiad.quality.guard report --json
```

## Protected Files

### L4 (Supreme Authority Required)

- `.aiad/quality/contract.yml` - Quality contract
- `.aiad/quality/contract.sha256` - Contract digest
- `.aiad/quality/lib/prismatic/aiad/quality/tamper_detector.ex` - Tamper detection
- `.aiad/quality/lib/prismatic/aiad/quality/digest_calculator.ex` - Digest calculation
- `.github/CODEOWNERS` - CODEOWNERS file itself

### L3 (Platform Architect Required)

- `.aiad/quality/guards/*` - All guard scripts and modules
- `.githooks/pre-commit*` - Pre-commit hooks
- `.githooks/pre-push*` - Pre-push hooks
- `.gitlab-ci.yml` - CI configuration
- `.gitlab-ci/quality.yml` - Quality CI jobs
- `.gitlab-ci/six-sigma.yml` - Six Sigma enforcement

### L2 (Quality Engineer Required)

- `.aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex`
- `.aiad/quality/lib/prismatic/aiad/quality/adaptive_strictness_engine.ex`
- `.aiad/quality/lib/prismatic/aiad/quality/historical_analyzer.ex`
- `.aiad/quality/lib/mix/tasks/*`

## Installation

```bash
# Install the CODEOWNERS guard
./.aiad/quality/guards/install-codeowners-guard.sh

# Verify installation
mix aiad.quality.guard check
```

## Bypass Detection

The guards detect and block the following bypass attempts:

### Environment Variables (BLOCKED)

- `SKIP_QUALITY_GATES`
- `NO_VERIFY`
- `BYPASS_QUALITY`
- `SKIP_QUALITY`
- `DISABLE_QUALITY`
- `SKIP_GATES`
- `NO_GATES`
- `FORCE_COMMIT`

### File Patterns (BLOCKED)

- `exit 0  # bypass`
- `--no-verify`
- `allow_failure: true` (in quality context)
- `skip_quality_gates = true`

### Git History (FLAGGED)

- `--no-verify` in commit messages
- "skip quality" mentions
- "bypass gate" mentions
- "force push" mentions

## Enforcement Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     PRE-COMMIT HOOK                             │
├─────────────────────────────────────────────────────────────────┤
│ 1. Check bypass environment variables                          │
│    └── BLOCKED if any detected                                  │
│                                                                 │
│ 2. Verify contract integrity                                    │
│    └── BLOCKED if digest mismatch                               │
│                                                                 │
│ 3. Validate staged files against CODEOWNERS                     │
│    └── BLOCKED if L4 files without L4 authority                 │
│    └── WARNING if L3 files (enforced at push)                   │
│                                                                 │
│ 4. Check for bypass patterns in staged files                    │
│    └── BLOCKED if bypass patterns detected                      │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                     PRE-PUSH HOOK                               │
├─────────────────────────────────────────────────────────────────┤
│ 1. All pre-commit checks                                        │
│                                                                 │
│ 2. Validate L3 files have CODEOWNERS approval                   │
│    └── BLOCKED if missing required approvals                    │
│                                                                 │
│ 3. Verify commit messages for bypass patterns                   │
│    └── BLOCKED if bypass patterns in messages                   │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                     CI PIPELINE                                 │
├─────────────────────────────────────────────────────────────────┤
│ 1. Full tamper detection scan                                   │
│                                                                 │
│ 2. CODEOWNERS approval verification                             │
│                                                                 │
│ 3. Evidence bundle creation                                     │
│                                                                 │
│ 4. Chain hash validation                                        │
└─────────────────────────────────────────────────────────────────┘
```

## Incident Escalation

When a tamper attempt is detected:

1. **BLOCK** - Commit/push is immediately blocked
2. **LOG** - Incident is logged with full details
3. **ALERT** - Notification sent to platform architects
4. **ESCALATE** - Repeated attempts escalate to supreme authority

## Audit Trail

All guard operations create audit entries including:

- Timestamp
- User identity
- Files involved
- Authority level required
- Authority level provided
- Result (pass/block)
- Reason for block (if applicable)

## Emergency Procedures

For legitimate emergency situations requiring bypass:

1. Contact L4 (Supreme Authority)
2. Provide justification
3. L4 creates temporary exception with:
   - Expiration time
   - Specific files allowed
   - Audit logging enabled
4. After emergency, full audit review conducted

**NOTE**: There are NO automatic bypass mechanisms. All bypasses require human L4 approval.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
