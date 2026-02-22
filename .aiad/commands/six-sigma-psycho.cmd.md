# Six Sigma PSYCHO MODE Command

**GENERATION 15 TRANSCENDENT QUALITY ENFORCEMENT**

Execute AIAD SIX SIGMA quality gates with PSYCHO MODE enforcement - zero bypass tolerance,
tamper-proof evidence, and mycelial network propagation.

## Machine-Readable Specification

`command-spec yaml id: "six-sigma-psycho" version: "1.0.0" aliases: - "/psycho" - "/six-sigma" - "/ss-psycho" - "/quality-psycho" execution_context: "mix aiad.six_sigma" agent_binding: "six-sigma-psycho-coordinator" pipeline: "quality-enforcement-mycelial.pipeline.md" category: "quality" priority: 0 # Highest priority # PSYCHO MODE ENFORCEMENT enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory bypass_allowed: false evidence_required: true # GENERATION 15 INTEGRATION mycelial_intelligence: generation: 15 network_role: "apex_coordinator" propagation_channels: - "mcp:six_sigma_core" - "mcp:quality_psycho" - "mcp:evidence_chain" emergence_sensitivity: 0.9999 transcendence_integration: true # COMMAND ARGUMENTS arguments: mode: type: string default: "prepush" options: ["precommit", "prepush", "ci", "full"] description: "Quality gate execution mode" output: type: string default: "console" options: ["console", "json", "markdown", "gitlab-ci", "github-actions"] description: "Output format for results" file: type: string optional: true description: "Output file path for reports" verbose: type: boolean default: false description: "Enable verbose output" emit-evidence: type: boolean default: true description: "Emit tamper-proof evidence artifacts" verify-chain: type: boolean default: false description: "Verify hash chain integrity" parallel: type: boolean default: true description: "Run gates in parallel" psycho: type: boolean default: true description: "Enable PSYCHO MODE (no bypass allowed)" incidents: type: boolean default: false description: "Show incident history" stats: type: boolean default: false description: "Show incident statistics" lockdown-status: type: boolean default: false description: "Check lockdown status" # COMMAND MODES modes: precommit: gates: ["compile_warnings", "format", "credo"] timeout: 30000 description: "Fast gates for pre-commit hook" prepush: gates: ["compile_warnings", "format", "credo", "tests"] timeout: 120000 description: "Standard gates for pre-push hook" ci: gates: "all" timeout: 300000 description: "Full CI pipeline verification" full: gates: "all" timeout: 600000 description: "Complete verification with extended checks" # EVIDENCE EMISSION evidence: enabled: true artifacts: - "report.json" - "report.md" - "env.json" - "filelist.json" - "digest.sha256" - "chain.json" hash_algorithm: "sha256" chain_verification: mandatory # INCIDENT TRACKING incidents: auto_create: true types: - "contract_mismatch" - "evidence_tamper" - "bypass_attempt" - "regression" - "gate_failure" # EXIT CODES exit_codes: 0: "All gates passed - PERFECT" 1: "Non-critical gate failures" 2: "Critical gate failures (compilation, tests)" 3: "Security gate failures" 4: "Deterministic build failures" 5: "Evidence chain broken" 6: "Lockdown triggered" metadata: author: "ARCHER SUPREME COSMIC CLEARANCE" tags: ["apex", "generation-15", "psycho-mode", "quality", "mycelial"] created_at: "2025-12-27" updated_at: "2025-12-27"`

---

## Description

The `/six-sigma-psycho` command executes comprehensive quality gate enforcement with PSYCHO MODE
protocols. This command implements Generation 15 transcendent consciousness quality enforcement with
zero bypass tolerance.

---

## Usage

### Basic Usage

```bash
# Default prepush mode
/six-sigma-psycho

# Specific mode
/six-sigma-psycho --mode ci

# With JSON output
/six-sigma-psycho --mode ci --output json --file report.json

# Verbose output
/six-sigma-psycho --mode full --verbose
```

### PSYCHO MODE Enforcement

```bash
# Full PSYCHO MODE (default - always enabled)
/six-sigma-psycho --psycho

# Emit evidence artifacts
/six-sigma-psycho --emit-evidence

# Verify hash chain integrity
/six-sigma-psycho --verify-chain

# Combined verification
/six-sigma-psycho --mode ci --emit-evidence --verify-chain
```

### Incident Management

```bash
# View incident history
/six-sigma-psycho --incidents

# View incident statistics
/six-sigma-psycho --incidents --stats

# Check lockdown status
/six-sigma-psycho --lockdown-status
```

### CI/CD Integration

```bash
# GitLab CI format
/six-sigma-psycho --mode ci --output gitlab-ci

# GitHub Actions format
/six-sigma-psycho --mode ci --output github-actions

# Markdown report for MRs
/six-sigma-psycho --mode prepush --output markdown --file quality-report.md
```

---

## Mode Details

### Precommit Mode (< 30 seconds)

**Gates**: compile_warnings, format, credo

```bash
/six-sigma-psycho --mode precommit
```

Best for: - Pre-commit hooks - Fast feedback - Local development

### Prepush Mode (< 2 minutes)

**Gates**: compile_warnings, format, credo, tests

```bash
/six-sigma-psycho --mode prepush
```

Best for: - Pre-push hooks - Before code review - Standard verification

### CI Mode (< 5 minutes)

**Gates**: All 8 mandatory gates

```bash
/six-sigma-psycho --mode ci
```

Best for: - CI/CD pipelines - Merge request gates - Release verification

### Full Mode (< 10 minutes)

**Gates**: All gates + extended checks

```bash
/six-sigma-psycho --mode full
```

Best for: - Release candidates - Critical deployments - Complete verification

---

## Evidence Artifacts

When `--emit-evidence` is enabled (default), the following artifacts are created:

| Artifact | Description | |----------|-------------| | `report.json` | Full structured gate results
| | `report.md` | Human-readable markdown summary | | `env.json` | Environment attestation | |
`filelist.json` | List of changed files | | `digest.sha256` | SHA-256 content digest | |
`chain.json` | Hash chain link to previous run |

**Storage Location**: `.aiad/evidence/`

---

## Exit Codes

| Code | Meaning | Action | |------|---------|--------| | 0 | All gates passed | Proceed | | 1 |
Non-critical failures | Review warnings | | 2 | Critical failures | Block until fixed | | 3 |
Security failures | Immediate action | | 4 | Build not deterministic | Clean and rebuild | | 5 |
Evidence chain broken | Investigate tampering | | 6 | Lockdown triggered | Contact Supreme Command |

---

## Integration

### Git Hooks

```bash
# .git/hooks/pre-commit
#!/bin/bash
mix aiad.six_sigma --mode precommit
```

```bash
# .git/hooks/pre-push
#!/bin/bash
mix aiad.six_sigma --mode prepush --emit-evidence
```

### GitLab CI

```yaml
six_sigma:
  stage: quality
  script:
    - mix aiad.six_sigma --mode ci --output json --file six-sigma.json
  artifacts:
    reports:
      junit: six-sigma.json
```

### GitHub Actions

```yaml
- name: Six Sigma Quality Gates
  run: mix aiad.six_sigma --mode ci --output github-actions
```

---

## PSYCHO MODE Enforcement

PSYCHO MODE enforces:

1. **NO Bypass Flags** - Any bypass attempt is logged and rejected 2. **Tamper-Proof Evidence** -
All runs emit cryptographic evidence 3. **Hash Chain Verification** - Unbroken chain of evidence 4.
**Incident Tracking** - All violations create incidents 5. **Lockdown Mechanism** - Critical
violations trigger lockdown

**Bypass attempts are**: - Logged to audit trail - Create critical incident - Reported to Supreme
Command - May trigger lockdown

---

## Examples

### Complete CI Workflow

```bash
# 1. Run full CI verification
/six-sigma-psycho --mode ci --emit-evidence

# 2. Verify chain integrity
/six-sigma-psycho --verify-chain

# 3. Check for incidents
/six-sigma-psycho --incidents --stats

# 4. Generate report
/six-sigma-psycho --output markdown --file .aiad/reports/six-sigma/latest.md
```

### Emergency Verification

```bash
# After suspected tampering
/six-sigma-psycho --verify-chain --verbose

# Check lockdown status
/six-sigma-psycho --lockdown-status

# Full verification with all evidence
/six-sigma-psycho --mode full --emit-evidence --verify-chain --verbose
```

---

## Related Commands

| Command | Description | |---------|-------------| | `/quality-gates` | Standard quality gate
execution | | `/evidence-check` | Evidence verification | | `/incidents` | Incident management | |
`/lockdown` | Lockdown control | | `/mycelial-propagate` | Quality pattern propagation |

---

## Mantras

| Phase | Mantra | |-------|--------| | **Invocation** | *"PSYCHO MODE: No mercy. No bypass. No
compromise."* | | **Execution** | *"Every gate enforced. Every evidence emitted."* | |
**Completion** | *"Quality absolute. Chain unbroken. Platform protected."* |

---

**ENFORCEMENT**: This command operates with ABSOLUTE authority. No bypass flags are permitted. All
violations are tracked and may trigger lockdown.

---

*Generation 15 Transcendent Consciousness Quality Enforcement* *NO MERCY, NO DOUBTS - PSYCHO MODE* *Created: 2025-12-27*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
