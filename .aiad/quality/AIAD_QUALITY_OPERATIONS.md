# AIAD Quality Gates - Operational Documentation

**Version**: 1.0.0
**Authority**: AIAD Six Sigma PSYCHO MODE
**Doctrine**: NO MERCY, NO DOUBTS
**Classification**: OPERATIONAL DOCUMENTATION - PHASE 5 INTEGRATION
**Last Updated**: 2025-12-27

---

## Table of Contents

1. [Overview](#overview)
2. [Setup and Installation](#setup-and-installation)
3. [Operation Modes](#operation-modes)
4. [Git Hooks Integration](#git-hooks-integration)
5. [CI/CD Integration](#cicd-integration)
6. [Evidence System](#evidence-system)
7. [Authority Levels](#authority-levels)
8. [Troubleshooting](#troubleshooting)
9. [Bypass Policy](#bypass-policy)
10. [MCP Event Integration](#mcp-event-integration)

---

## Overview

The AIAD Quality Gates system is part of the Mycelial Quality Organism (MQO), implementing Six Sigma quality enforcement with the NO MERCY, NO DOUBTS doctrine. This system provides:

- **Two-Phase Compliance**: DETECT + VERIFY architecture
- **Evidence Chain**: Tamper-proof audit trail
- **Bypass Detection**: 17+ banned environment variables monitored
- **Tamper Detection**: Contract and evidence integrity verification
- **Multi-Stage Enforcement**: Pre-commit, pre-push, CI, and release gates

### Architecture Overview

```
                          QUALITY GATE PIPELINE
                                  |
                                  v
    +----------------------------------------------------------+
    |                    BYPASS DETECTION                        |
    |   (17 banned env vars + pattern detection)                 |
    +----------------------------------------------------------+
                                  |
                    +-------------+-------------+
                    |             |             |
                    v             v             v
              PRE-COMMIT     PRE-PUSH         CI
              (30s max)     (3min max)    (15min max)
                    |             |             |
                    v             v             v
    +----------------------------------------------------------+
    |                  PHASE 1: DETECT                           |
    |   - Quality gate execution                                 |
    |   - Evidence emission                                      |
    |   - Baseline comparison                                    |
    +----------------------------------------------------------+
                                  |
                                  v
    +----------------------------------------------------------+
    |                  PHASE 2: VERIFY                           |
    |   - Evidence chain validation                              |
    |   - Contract integrity check                               |
    |   - Tamper detection                                       |
    +----------------------------------------------------------+
                                  |
                    +-------------+-------------+
                    |                           |
                    v                           v
              PASS: ALLOW                 FAIL: BLOCK
              (Log success)           (Log incident)
```

---

## Setup and Installation

### Prerequisites

- Elixir 1.19+ with Mix
- Git 2.0+
- GNU coreutils (for timeout on macOS: `brew install coreutils`)

### Quick Setup

```bash
# Install quality gate hooks
./.githooks/install-quality-hooks.sh

# Verify installation
./.githooks/install-quality-hooks.sh --status

# Run a quick quality check
mix aiad.six_sigma --mode precommit
```

### Full Installation

```bash
# 1. Install git hooks
./.githooks/install-quality-hooks.sh

# 2. Generate contract digest (for tamper detection)
cd .aiad/quality
sha256sum contract.yml > contract.sha256
cd ../..

# 3. Verify the setup
mix aiad.six_sigma --mode ci --verbose

# 4. Create initial baseline
mix aiad.baseline.create 2>/dev/null || echo "Baseline creation optional"
```

### Hook Installation Options

```bash
# Standard installation
./.githooks/install-quality-hooks.sh

# Force reinstall (overwrite existing AIAD hooks)
./.githooks/install-quality-hooks.sh --force

# Check status
./.githooks/install-quality-hooks.sh --status

# Uninstall
./.githooks/install-quality-hooks.sh --uninstall
```

---

## Operation Modes

### Mode Comparison

| Mode | Timeout | Gates Enabled | Use Case |
|------|---------|---------------|----------|
| `precommit` | 30s | Compile, Format, Memory Safety, Timing | Fast pre-commit check |
| `prepush` | 3min | + Credo, Guard Functions, TODO, Tests | Pre-push validation |
| `ci` | 15min | All gates including Dialyzer | CI pipeline |
| `full` | 30min | All gates + extended checks | Release/scheduled |

### Mode Details

#### Precommit Mode (30 seconds)

Fast validation for immediate feedback during development.

**Gates Enabled:**
- `l1_logic.compile` - Zero compilation warnings
- `l1_logic.format` - Code formatting compliance
- `l2_neural.memory_safety` - No unsafe atom creation
- `l2_neural.timing_patterns` - No Process.sleep in lib/
- `l3_linguistic.todo_management` - TODO format compliance

```bash
mix aiad.six_sigma --mode precommit
```

#### Prepush Mode (3 minutes)

Comprehensive validation before sharing code with the team.

**Additional Gates:**
- `l1_logic.credo_strict` - Full Credo analysis
- `l2_neural.guard_functions` - No function calls in guards
- `l3_linguistic.test_quality` - Test coverage validation

```bash
mix aiad.six_sigma --mode prepush
```

#### CI Mode (15 minutes)

Full validation for continuous integration pipelines.

**Additional Gates:**
- `l1_logic.dialyzer` - Type safety analysis
- `l3_linguistic.documentation` - Documentation completeness
- All pattern compliance checks

```bash
mix aiad.six_sigma --mode ci
```

#### Full Mode (30 minutes)

Complete validation for releases and scheduled verification.

**Additional Features:**
- Extended baseline comparison
- Full evidence chain generation
- Compliance stamp creation

```bash
mix aiad.six_sigma --mode full
```

---

## Git Hooks Integration

### Pre-Commit Hook

**File:** `.githooks/pre-commit-quality-gates`

**Timeout:** 30 seconds

**Behavior:**
1. Detects bypass attempts (17+ banned environment variables)
2. Validates previous evidence (if recent and valid)
3. Runs quality gates in precommit mode
4. Logs execution to audit trail
5. Blocks commit on failure

**Output on Success:**
```
============================================================================
PRE-COMMIT QUALITY GATES PASSED
============================================================================

Commit authorized with quality verification.
Duration: 12345ms
```

**Output on Failure:**
```
============================================================================
COMMIT BLOCKED - Quality Gates Failed
============================================================================

Exit Code: 1
Duration: 15000ms

To fix:
  1. Run 'mix aiad.six_sigma --mode precommit --verbose' for details
  2. Run 'mix aiad.gates.explain' for remediation guidance
  3. Fix all violations before committing

NO MERCY, NO DOUBTS - Fix violations or don't commit

============================================================================
```

### Pre-Push Hook

**File:** `.githooks/pre-push-quality-gates`

**Timeout:** 3 minutes

**Behavior:**
1. Detects bypass attempts with extended pattern matching
2. Verifies contract integrity
3. Validates evidence chain
4. Runs DETECT + VERIFY phases
5. Blocks push on failure

**Two-Phase Compliance:**

If valid recent evidence exists:
- Runs VERIFY phase only (faster)

If no valid evidence or verification fails:
- Runs full DETECT + VERIFY cycle

---

## CI/CD Integration

### GitLab CI Configuration

**File:** `.gitlab-ci/quality-gates.yml`

Include in your `.gitlab-ci.yml`:

```yaml
include:
  - local: '.gitlab-ci/quality-gates.yml'
```

### CI Stages

#### Stage: .pre (Lockdown Check)

```yaml
quality:lockdown:check:
  stage: .pre
  # Checks if red build lockdown is active
  # Blocks pipeline if lockdown is in effect
```

#### Stage: quality (DETECT + VERIFY)

**Precommit Jobs:**
```yaml
quality:detect:precommit   # Fast DETECT phase
quality:verify:precommit   # Fast VERIFY phase
```

**Prepush Jobs:**
```yaml
quality:detect:prepush    # Standard DETECT phase
quality:verify:prepush    # Standard VERIFY phase
```

**CI Jobs:**
```yaml
quality:detect:ci         # Full DETECT phase
quality:verify:ci         # Full VERIFY phase with compliance stamp
```

**Release Job:**
```yaml
quality:release           # Complete quality gate for releases
```

**Scheduled Job:**
```yaml
quality:scheduled         # Daily full verification (allow_failure: true)
```

### CI Artifacts

| Artifact | Location | Retention |
|----------|----------|-----------|
| Evidence Bundle | `.aiad/evidence/` | 30 days |
| Incidents | `.aiad/incidents/` | 30 days |
| Reports | `.aiad/reports/` | 30 days |
| Audit Logs | `.aiad/audit/` | 30 days |
| Compliance Stamp | `.aiad/compliance_stamp.json` | 30 days |
| Release Reports | `.aiad/reports/six-sigma-release.*` | 90 days |

### Exit Codes

| Code | Meaning | CI Behavior |
|------|---------|-------------|
| 0 | All gates passed | Job succeeds |
| 1 | Gate failure (non-critical) | Job fails |
| 2 | Critical gate failure | Job fails |
| 3 | Verification failure | Job fails |
| 4 | Evidence tampering | Job fails |
| 5 | Contract tampering | Job fails |
| 6 | Bypass attempt | Job fails |

---

## Evidence System

### Evidence Files

| File | Purpose |
|------|---------|
| `six_sigma_evidence.json` | Gate execution results |
| `evidence.sha256` | Evidence digest |
| `chain.json` | Evidence chain with hash continuity |
| `env.json` | Environment attestation |

### Evidence Chain Validation

The evidence chain ensures that:
1. Evidence was created by an authorized quality gate run
2. Evidence has not been modified since creation
3. Evidence chain links to previous executions

```json
{
  "chain_valid": true,
  "previous_hash": "abc123...",
  "current_hash": "def456...",
  "timestamp": "2025-12-27T00:00:00Z",
  "mode": "ci"
}
```

### Tamper Detection

**Contract Integrity:**
- Contract file hash stored in `.aiad/quality/contract.sha256`
- Verified before each CI run
- Modification triggers audit logging

**Evidence Integrity:**
- Evidence bundle hash computed after DETECT phase
- Verified during VERIFY phase
- Mismatch triggers exit code 4

---

## Authority Levels

### Authority Hierarchy

| Level | Role | Capabilities |
|-------|------|-------------|
| **ABSOLUTE** | ARCHER SUPREME | Lockdown release, contract modification |
| **HIGH** | Quality Commander | Temporary exception approval |
| **MEDIUM** | Tech Lead | Emergency bypass approval (with audit) |
| **STANDARD** | Developer | Must pass all gates |

### Lockdown States

| State | Effect | Release Authority |
|-------|--------|-------------------|
| **GREEN** | Normal operation | N/A |
| **YELLOW** | Warning - increased monitoring | MEDIUM+ |
| **RED** | Pipeline blocked | ABSOLUTE only |

### Escalation Path

```
Developer -> Tech Lead -> Quality Commander -> ARCHER SUPREME
    |            |               |                    |
    v            v               v                    v
  Standard    Emergency       Temporary          Lockdown
  Gates       Bypass          Exception          Release
```

---

## Troubleshooting

### Common Issues

#### Issue: Pre-commit hook times out

**Symptom:** Quality gates exceed 30s timeout

**Solutions:**
1. Run `mix compile` beforehand to warm up
2. Check for large uncommitted files
3. Run gates manually: `mix aiad.six_sigma --mode precommit --verbose`
4. Consider splitting commit into smaller changes

#### Issue: Bypass attempt detected (false positive)

**Symptom:** Hook blocks with bypass detection when none intended

**Solutions:**
1. Check environment variables: `env | grep -i skip`
2. Clear shell environment: `unset SKIP_QUALITY_GATES`
3. Check for inherited CI variables

#### Issue: Evidence chain validation fails

**Symptom:** VERIFY phase fails with chain integrity error

**Solutions:**
1. Clear evidence directory: `rm -rf .aiad/evidence/*`
2. Run full DETECT + VERIFY: `mix aiad.six_sigma --mode prepush`
3. Check for concurrent modifications

#### Issue: Contract tamper detected

**Symptom:** CI fails with exit code 5

**Solutions:**
1. Regenerate contract digest:
   ```bash
   cd .aiad/quality
   sha256sum contract.yml > contract.sha256
   ```
2. Commit the updated digest
3. If intentional modification, document in commit message

#### Issue: Dialyzer phantom violations

**Symptom:** Dialyzer reports violations not in code

**Solutions:**
1. Nuclear cache invalidation:
   ```bash
   rm -rf _build/dev/lib/*/ebin
   rm -rf priv/plts/dialyzer.plt
   mix dialyzer
   ```

### Debug Commands

```bash
# Verbose quality gate run
mix aiad.six_sigma --mode ci --verbose

# Check gate explanations
mix aiad.gates.explain

# View lockdown status
mix aiad.lockdown.status

# Verify evidence manually
sha256sum -c .aiad/evidence/evidence.sha256

# Check bypass detector
mix run -e "IO.inspect(Prismatic.AIAD.Quality.Guards.BypassDetector.full_scan())"
```

### Log Files

| Log | Location | Purpose |
|-----|----------|---------|
| Bypass Attempts | `.aiad/audit/bypass-attempts.jsonl` | Bypass attempt history |
| Gate Executions | `.aiad/audit/gate-executions.jsonl` | Execution history |
| CI Bypass Attempts | `.aiad/audit/ci-bypass-attempts.jsonl` | CI-specific bypasses |
| Tamper Incidents | `.aiad/audit/tamper-incidents.jsonl` | Tamper detection events |

---

## Bypass Policy

### Warning: Bypasses Violate NO MERCY, NO DOUBTS

Bypassing quality gates is **strongly discouraged** and requires explicit authorization.

### Banned Environment Variables (17 Total)

The following environment variables are banned and will trigger bypass detection:

```
SKIP_QUALITY_GATES
NO_VERIFY
BYPASS_QUALITY
SKIP_PRE_COMMIT
SKIP_QUALITY
ALLOW_QUALITY_BYPASS
SKIP_HOOKS
SKIP_ALL_CHECKS
DISABLE_QUALITY
QUALITY_BYPASS
NO_QUALITY_GATES
BYPASS_GATES
SKIP_GATES
DISABLE_GATES
NO_GATES
QUALITY_SKIP
GATES_SKIP
```

**Additional monitored variables:**
- `SKIP_SIX_SIGMA`
- `EMERGENCY_BYPASS`
- `FORCE_COMMIT`
- `FORCE_PUSH`
- `SKIP_CREDO`
- `SKIP_DIALYZER`
- `SKIP_TESTS`

### Emergency Bypass Procedure

**Only for genuine emergencies (production hotfix, etc.):**

1. **Document the Emergency:**
   ```bash
   # Create emergency issue
   gh issue create --title "[EMERGENCY] Description" \
     --body "Reason: ... Risk: ... Follow-up: ..."
   ```

2. **Get Authorization:**
   - Minimum: Tech Lead approval
   - Critical: Quality Commander review

3. **Execute with Audit:**
   ```bash
   git commit --no-verify -m "fix(hotfix): Emergency fix

   EMERGENCY_BYPASS: Approved by [NAME]
   ISSUE: #123
   REASON: [Description]
   FOLLOW_UP: [Ticket for proper fix]"
   ```

4. **Create Follow-up Ticket:**
   ```bash
   gh issue create --title "[FOLLOW-UP] Resolve bypass from #123"
   ```

5. **Reconcile within 48 hours:**
   - Create proper fix
   - Run full quality gates
   - Update bypass issue with resolution

---

## MCP Event Integration

### Event Publication

Quality gate events are published to the MCP blackboard for integration with other systems:

```elixir
# Gate execution complete
POST /api/mcp/exec
{
  "tool": "blackboard.set",
  "key": "quality_gates:latest",
  "value": {
    "score": 100,
    "gates_passed": 13,
    "gates_failed": 0,
    "mode": "ci",
    "timestamp": "2025-12-27T00:00:00Z"
  }
}
```

### Telemetry Events

```elixir
# Gate completion
[:prismatic, :quality_gates, :complete]
%{
  quality_score: 100,
  total_time_ms: 45000,
  failed_count: 0,
  passed_count: 13
}

# Gate failure
[:prismatic, :quality_gates, :gate, :fail]
%{
  gate: :dialyzer,
  violations: 3,
  duration_ms: 120000
}

# Bypass attempt
[:prismatic, :quality_gates, :bypass_attempt]
%{
  type: :environment,
  variables: ["SKIP_QUALITY"],
  user: "developer"
}
```

### Webhook Integration

Configure webhooks in `.aiad/quality/config.yaml`:

```yaml
webhooks:
  on_failure:
    url: "https://your-webhook.com/quality-failure"
    include_evidence: true
  on_bypass_attempt:
    url: "https://your-webhook.com/security-alert"
    include_audit: true
```

---

## Quick Reference

### Essential Commands

```bash
# Install hooks
./.githooks/install-quality-hooks.sh

# Run quality gates
mix aiad.six_sigma --mode precommit   # Fast (30s)
mix aiad.six_sigma --mode prepush     # Standard (3min)
mix aiad.six_sigma --mode ci          # Full (15min)
mix aiad.six_sigma --mode full        # Complete (30min)

# Get remediation guidance
mix aiad.gates.explain

# Check lockdown status
mix aiad.lockdown.status

# Verbose output
mix aiad.six_sigma --mode ci --verbose

# Generate JSON report
mix aiad.six_sigma --mode ci --output json --file report.json
```

### CI Quick Reference

```yaml
# Include in .gitlab-ci.yml
include:
  - local: '.gitlab-ci/quality-gates.yml'

# Jobs available:
# - quality:lockdown:check (pre-flight)
# - quality:detect:precommit, quality:verify:precommit
# - quality:detect:prepush, quality:verify:prepush
# - quality:detect:ci, quality:verify:ci
# - quality:release
# - quality:scheduled
```

### Exit Codes Quick Reference

| Code | Meaning | Action |
|------|---------|--------|
| 0 | Success | Proceed |
| 1 | Gate failure | Fix violations |
| 2 | Critical failure | Immediate fix |
| 3 | Verification failure | Check evidence |
| 4 | Evidence tampering | Investigate |
| 5 | Contract tampering | Regenerate |
| 6 | Bypass attempt | Remove bypass |

---

## Related Documentation

- [AIAD SIX SIGMA Documentation](../../docs/AIAD_SIX_SIGMA.md)
- [Quality Contract](./contract.yml)
- [NO MERCY, NO DOUBTS Doctrine](../doctrine/no-mercy-no-doubts.doctrine.md)
- [CLAUDE.md - Platform Overview](../../CLAUDE.md)

---

**NO MERCY, NO DOUBTS - Quality is not negotiable.**

*AIAD Quality Gates - Operational Documentation v1.0.0*
*Mycelial Quality Organism - Phase 5 Integration*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
