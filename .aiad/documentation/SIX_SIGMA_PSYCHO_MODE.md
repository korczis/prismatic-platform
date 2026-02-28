# AIAD SIX SIGMA PSYCHO MODE

**Authority**: ARCHER SUPREME ABSOLUTE - PSYCHO MODE ENFORCEMENT
**Doctrine**: NO MERCY, NO DOUBTS
**Classification**: TAMPER_PROOF_COMPLIANCE
**Version**: 2.0.0-psycho
**Date**: 2025-12-27

---

## 🎯 MISSION STATEMENT

The AIAD Six Sigma PSYCHO MODE system implements tamper-proof quality enforcement with zero bypass tolerance. It makes it **practically impossible** to:

- ❌ Bypass quality gates without leaving evidence
- ❌ Alter evidence after the fact
- ❌ Merge/deploy when compliance is not satisfied
- ❌ Quietly regress quality metrics

## 🏗️ ARCHITECTURE

### 3NL PSYCHO MODE Framework

| Layer | Name | Implementation | Enforcement |
|-------|------|----------------|-------------|
| **L1** | **FORMAL CONTRACTS (TRUTH)** | Canonical contract (.aiad/six_sigma.yml) + immutable digest (.aiad/contract.sha256) | Contract tamper detection |
| **L2** | **UBIQUITOUS ENFORCEMENT (FORCE)** | Two-phase compliance (DETECT → VERIFY) at every choke point | Zero bypass tolerance |
| **L3** | **IMMUTABLE EVIDENCE (AUDIT)** | Cryptographic hash chain with SHA-256 digests | Tamper-proof evidence |

### System Components

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          AIAD SIX SIGMA PSYCHO MODE                         │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  📋 CANONICAL CONTRACT           🔍 TWO-PHASE COMPLIANCE                    │
│  ├── .aiad/six_sigma.yml         ├── Phase 1: DETECT                       │
│  ├── .aiad/contract.sha256       │   └── Quality gates + evidence emit     │
│  └── Tamper detection            └── Phase 2: VERIFY                       │
│                                     └── Evidence chain verification       │
│                                                                             │
│  🚨 INCIDENT TRACKING           🔒 RED BUILD LOCKDOWN                      │
│  ├── .aiad/incidents/            ├── Main branch protection                │
│  ├── Automatic creation          ├── Pipeline blocking                     │
│  └── Trend analysis              └── Emergency procedures                  │
│                                                                             │
│  🏢 ENVIRONMENT ATTESTATION      ✅ COMPLIANCE STAMPS                      │
│  ├── CI-only verification        ├── Main branch only                      │
│  ├── Git tree validation         ├── 24-hour expiration                    │
│  └── Lockfile integrity          └── Cryptographic signing                 │
│                                                                             │
│  📊 BASELINE COMPARISON          🛡️ TAMPER GUARDS                         │
│  ├── Regression detection        ├── CODEOWNERS protection                 │
│  ├── KPI tracking                ├── Hook integrity                        │
│  └── Tolerance thresholds        └── Self-protection                       │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 📜 CANONICAL CONTRACT

**File**: `.aiad/six_sigma.yml`
**Digest**: `.aiad/contract.sha256`

### Key Sections

#### Gates Configuration
```yaml
gates:
  compilation:
    command: \"mix compile --warnings-as-errors --force\"
    timeout: 120
    critical: true
    mode_overrides:
      precommit: { timeout: 30, enabled: true }
      prepush: { timeout: 60, enabled: true }
      ci: { timeout: 120, enabled: true }
      release: { timeout: 180, enabled: true }
```

#### Evidence Configuration
```yaml
evidence:
  enabled: true
  artifacts:
    - \"report.json\"
    - \"report.md\"
    - \"env.json\"
    - \"filelist.json\"
    - \"digest.sha256\"
    - \"chain.json\"
  hash_algorithm: \"sha256\"
  chain_verification: mandatory
```

#### Incident Management
```yaml
incidents:
  auto_create: true
  types:
    - \"contract_mismatch\"
    - \"evidence_tamper\"
    - \"bypass_attempt\"
    - \"regression\"
    - \"gate_failure\"
  retention_days: 90
```

---

## 🔄 TWO-PHASE COMPLIANCE

### Phase 1: DETECT
**Purpose**: Execute quality gates and emit tamper-proof evidence

**Process**:
1. **Environment Attestation** - Capture CI environment, git state, lockfiles
2. **Baseline Comparison** - Check for regressions against known good baseline
3. **Quality Gate Execution** - Run all configured gates for the mode
4. **Evidence Emission** - Generate SHA-256 digests and hash chain links
5. **Lockdown Check** - Verify main branch is not in red build lockdown

**Command**: `mix aiad.six_sigma --mode [MODE] --phase detect --emit-evidence`

**Artifacts Created**:
- `.aiad/evidence/six_sigma_evidence.json` - Gate results with metadata
- `.aiad/evidence/six_sigma_contract.json` - Contract snapshot
- `.aiad/evidence/env.json` - Environment attestation
- `.aiad/evidence/filelist.json` - Changed files list
- `.aiad/evidence/digest.sha256` - Content digest
- `.aiad/evidence/chain.json` - Hash chain link

### Phase 2: VERIFY
**Purpose**: Validate evidence chain integrity and generate compliance stamps

**Process**:
1. **Evidence Chain Verification** - Recompute digests and validate chain
2. **Contract Integrity Check** - Verify contract hasn't been tampered with
3. **Environment Consistency** - Validate environment matches baseline
4. **Tampering Detection** - Check for evidence modifications
5. **Compliance Stamp** - Generate CI-only, main-branch-only stamp

**Command**: `mix aiad.six_sigma --mode [MODE] --phase verify --verify-chain`

**Validation Points**:
- ✅ Evidence digest matches recomputed value
- ✅ Contract SHA-256 matches stored digest
- ✅ Git tree is clean (for CI/release modes)
- ✅ Lockfile unchanged since DETECT phase
- ✅ No bypass environment variables present

---

## 🚨 INCIDENT TRACKING SYSTEM

### Automatic Incident Creation

**Triggers**:
- Contract digest mismatch
- Evidence tampering detected
- Quality gate failures
- Bypass attempts
- Baseline regressions

**Incident Types**:
```elixir
@incident_types [
  \"contract_mismatch\",     # Contract file modified without updating digest
  \"evidence_tamper\",       # Evidence files modified after emission
  \"bypass_attempt\",        # Environment variables or flags attempting bypass
  \"regression\",            # Quality metrics regressed beyond tolerance
  \"gate_failure\",          # Quality gate failed
  \"lockdown_triggered\"     # Red build lockdown activated
]
```

**Severity Levels**:
- **CRITICAL** - System integrity compromised (lockdown trigger)
- **HIGH** - Quality gate failure or bypass attempt
- **MEDIUM** - Regression within tolerance but concerning
- **LOW** - Minor warnings or informational

### Incident Management Commands

```bash
# Create incident
mix aiad.incidents.create --type gate_failure --severity high --description \"Tests failed\"

# List incidents
mix aiad.incidents.list --severity high --last-24h

# Get incident summary
mix aiad.incidents.summary --pipeline $CI_PIPELINE_ID

# Trend analysis
mix aiad.incidents.trends --output markdown --file incident-trends.md
```

---

## 🔒 RED BUILD LOCKDOWN

### Activation Conditions

**Automatic Triggers**:
- Critical incident created (severity: critical)
- Multiple high-severity incidents in 24h (≥5)
- Contract tamper detected
- Evidence chain broken
- Main pipeline failure rate >20% (last 10 runs)

**Manual Triggers**:
```bash
# Emergency lockdown
mix aiad.lockdown.activate --reason \"Security incident\" --severity critical

# Emergency lockdown via CI
EMERGENCY_LOCKDOWN=true # GitLab CI variable
```

### Lockdown Effects

**Blocked Operations**:
- ❌ All merges to main branch
- ❌ All deployments to production
- ❌ All releases (tagged commits)
- ❌ Pipeline execution on main branch

**Allowed Operations**:
- ✅ Feature branch development
- ✅ Draft merge requests
- ✅ Local development

### Lockdown Release

**Authority**: Only ARCHER SUPREME can release lockdown

**Process**:
1. Investigate root cause
2. Fix underlying issues
3. Verify system integrity
4. Manual lockdown release

```bash
# Check lockdown status
mix aiad.lockdown.status --verbose

# Release lockdown (requires authority)
mix aiad.lockdown.release --reason \"Issues resolved\" --authority \"ARCHER_SUPREME\"
```

---

## 🏢 ENVIRONMENT ATTESTATION

### Captured Information

**Basic Environment**:
```json
{
  \"elixir_version\": \"1.19.0\",
  \"otp_version\": \"27\",
  \"mix_env\": \"test\",
  \"os_type\": \"unix\",
  \"architecture\": \"x86_64\"
}
```

**Git Information**:
```json
{
  \"sha\": \"abc123...\",
  \"branch\": \"main\",
  \"is_clean\": true,
  \"uncommitted_files\": []
}
```

**CI Details**:
```json
{
  \"provider\": \"gitlab\",
  \"pipeline_id\": \"12345\",
  \"job_id\": \"67890\",
  \"merge_request_id\": null
}
```

**Lockfile Integrity**:
```json
{
  \"mix_lock_digest\": \"def456...\",
  \"package_count\": 127,
  \"modified\": false
}
```

### Validation Modes

| Mode | Git Tree | CI Required | Lockfile Check |
|------|----------|-------------|----------------|
| precommit | Allow dirty | No | Optional |
| prepush | Allow dirty | No | Required |
| ci | **Require clean** | **Yes** | **Required** |
| release | **Require clean** | **Yes** | **Required** |

---

## ✅ COMPLIANCE STAMPS

### Generation Requirements

**Restrictive Conditions**:
- ✅ **CI environment only** (GITLAB_CI, GITHUB_ACTIONS, etc.)
- ✅ **Main/master/production branch only**
- ✅ **All quality gates passed**
- ✅ **Evidence chain intact**
- ✅ **No bypass attempts detected**

**Command**: `mix aiad.compliance.stamp --expiration-hours 24`

### Stamp Structure

```json
{
  \"version\": \"2.0.0\",
  \"timestamp\": \"2025-12-27T10:30:00Z\",
  \"git_sha\": \"abc123...\",
  \"git_branch\": \"main\",
  \"evidence_digest\": \"def456...\",
  \"contract_digest\": \"ghi789...\",
  \"pipeline_id\": \"12345\",
  \"job_id\": \"67890\",
  \"ci_environment\": {...},
  \"kpi_summary\": {
    \"total_gates\": 8,
    \"passed_gates\": 8,
    \"failed_gates\": 0,
    \"line_coverage\": 95.2,
    \"security_issues\": {
      \"high\": 0,
      \"medium\": 0
    }
  },
  \"expires_at\": \"2025-12-28T10:30:00Z\",
  \"stamp_digest\": \"jkl012...\",
  \"authority\": \"AIAD_SIX_SIGMA_PSYCHO_MODE\"
}
```

### Stamp Verification

```bash
# Verify stamp integrity
mix aiad.compliance.verify --stamp .aiad/compliance_stamp.json --git-sha $CI_COMMIT_SHA

# Check merge requirements (pre-merge hook)
mix aiad.compliance.check-merge-requirements
```

---

## 🛡️ TAMPER GUARDS

### CODEOWNERS Protection

**File**: `.github/CODEOWNERS` or `.gitlab/CODEOWNERS`

```
# PSYCHO MODE PROTECTION - ARCHER SUPREME AUTHORITY REQUIRED
.aiad/six_sigma.yml                   @archer-supreme
.aiad/contract.sha256                @archer-supreme
.gitlab-ci/six-sigma.yml             @archer-supreme
.githooks/pre-commit-six-sigma       @archer-supreme
.githooks/pre-push-six-sigma         @archer-supreme
lib/mix/tasks/aiad/six_sigma.ex      @archer-supreme

# Quality enforcement modules
apps/prismatic/lib/prismatic/aiad/   @quality-team @archer-supreme
```

### Self-Protection Mechanisms

**Hook Integrity Verification**:
```bash
# Verify git hooks haven't been modified
mix aiad.tamper_guard.verify-hooks

# Check for suspicious changes
mix aiad.tamper_guard.scan --level paranoid
```

**Protected Paths**:
- `.aiad/six_sigma.yml` - Canonical contract
- `.aiad/contract.sha256` - Contract digest
- `.gitlab-ci/six-sigma.yml` - CI configuration
- All git hooks in `.githooks/`
- AIAD quality modules in `apps/prismatic/lib/prismatic/aiad/`

### Tamper Detection

**File Monitoring**:
```bash
# Check for unauthorized modifications
mix aiad.tamper_guard.check-files

# Monitor file system events (development)
mix aiad.tamper_guard.monitor --realtime
```

**Bypass Detection**:
```bash
# Environment variables checked:
SKIP_SIX_SIGMA=*        # Any value triggers violation
NO_VERIFY=*             # Any value triggers violation
FORCE_BYPASS=*          # Any value triggers violation
```

---

## 📊 BASELINE COMPARISON

### Tracked KPIs

**Quality Metrics**:
```yaml
kpis:
  warnings_count:
    baseline: 0
    tolerance: 0
    direction: \"lower_is_better\"

  credo_issues:
    baseline: 0
    tolerance: 0
    direction: \"lower_is_better\"

  line_coverage:
    baseline: 95.0
    tolerance: 2.0
    direction: \"higher_is_better\"

  security_high:
    baseline: 0
    tolerance: 0
    direction: \"lower_is_better\"

  security_medium:
    baseline: 0
    tolerance: 0
    direction: \"lower_is_better\"
```

### Regression Detection

**Tolerance Levels**:
- **STRICT** (CI/Release) - 0% tolerance for critical metrics
- **NORMAL** (Prepush) - 5% tolerance for non-critical metrics
- **RELAXED** (Precommit) - 10% tolerance for development metrics

**Actions on Regression**:
1. **Create incident** with severity based on magnitude
2. **Log detailed comparison** in audit trail
3. **Block pipeline** if regression exceeds tolerance
4. **Trigger lockdown** if critical baseline compromised

### Baseline Management

```bash
# Bootstrap initial baseline
mix aiad.baseline.bootstrap --approval-token ARCHER_SUPREME_TOKEN

# Update baseline (requires approval)
mix aiad.baseline.update --from-run $RUN_ID --approver ARCHER_SUPREME

# Compare current state
mix aiad.baseline.compare --mode ci --tolerance strict --output detailed
```

---

## 🔄 GITLAB CI/CD INTEGRATION

### Pipeline Stages

**Lockdown Check** (`.pre` stage):
```yaml
lockdown_check:
  stage: .pre
  script:
    - mix aiad.lockdown.status --check-only
  allow_failure: false
```

**DETECT Phase** (`quality` stage):
```yaml
six_sigma:detect:ci:
  stage: quality
  script:
    - mix aiad.environment.attest --mode ci
    - mix aiad.baseline.compare --mode ci --tolerance strict
    - mix aiad.six_sigma --mode ci --phase detect --emit-evidence
    - test -f .aiad/evidence/six_sigma_evidence.json
```

**VERIFY Phase** (`quality` stage):
```yaml
six_sigma:verify:ci:
  stage: quality
  needs: [\"six_sigma:detect:ci\"]
  script:
    - mix aiad.six_sigma --mode ci --phase verify --verify-chain
    - mix aiad.compliance.stamp --expiration-hours 24
```

### Bypass Prevention

**Environment Variables Blocked**:
```yaml
variables:
  SKIP_SIX_SIGMA: \"\"      # Explicitly set to empty to block override
  NO_VERIFY: \"\"           # Explicitly set to empty to block override
  CI_SIX_SIGMA_MODE: \"true\" # Force PSYCHO MODE in CI
```

**Before Script Validation**:
```bash
# Check for bypass attempts
if [ -n \"$SKIP_SIX_SIGMA\" ] || [ -n \"$NO_VERIFY\" ]; then
  echo \"🚨 BYPASS ATTEMPT DETECTED\"
  exit 6
fi
```

### Emergency Procedures

**Emergency Lockdown**:
```yaml
emergency_lockdown:
  stage: .post
  script:
    - mix aiad.lockdown.activate --reason \"CI Emergency\" --severity critical
  rules:
    - if: $EMERGENCY_LOCKDOWN == \"true\"
  when: manual
```

**Emergency Rollback**:
```yaml
emergency_rollback:
  stage: .post
  script:
    - mix aiad.baseline.restore --confirm
  rules:
    - if: $EMERGENCY_ROLLBACK == \"true\"
  when: manual
```

---

## 🧪 DEMONSTRATION SCENARIOS

### 1. Contract Tamper Detection

**Scenario**: Modify canonical contract without updating digest

```bash
# Step 1: Backup original contract
cp .aiad/six_sigma.yml .aiad/six_sigma.yml.backup

# Step 2: Tamper with contract
echo \"# TAMPER TEST\" >> .aiad/six_sigma.yml

# Step 3: Attempt verification (should fail)
sha256sum -c .aiad/contract.sha256
# Expected: FAIL with \"sha256sum: .aiad/six_sigma.yml: FAILED\"

# Step 4: PSYCHO MODE detection
mix aiad.six_sigma --mode precommit
# Expected: EXIT 5 - CONTRACT TAMPER DETECTED

# Step 5: Restore contract
mv .aiad/six_sigma.yml.backup .aiad/six_sigma.yml
```

### 2. Evidence Tampering Detection

**Scenario**: Modify evidence after emission

```bash
# Step 1: Generate legitimate evidence
mix aiad.six_sigma --mode precommit --phase detect --emit-evidence

# Step 2: Tamper with evidence
echo '{\"tampered\": true}' > .aiad/evidence/six_sigma_evidence.json

# Step 3: Attempt verification (should fail)
mix aiad.six_sigma --mode precommit --phase verify --verify-chain
# Expected: EXIT 4 - EVIDENCE MISMATCH

# Step 4: Check incident creation
ls -la .aiad/incidents/
# Expected: New incident file created
```

### 3. Bypass Attempt Detection

**Scenario**: Attempt to bypass quality gates

```bash
# Step 1: Set bypass environment variable
export SKIP_SIX_SIGMA=true

# Step 2: Attempt execution (should fail)
mix aiad.six_sigma --mode precommit
# Expected: EXIT 6 - BYPASS ATTEMPT DETECTED

# Step 3: Check audit trail
grep \"BYPASS_ATTEMPT\" .aiad/incidents/*.json
# Expected: Incident logged with bypass details

# Step 4: Cleanup
unset SKIP_SIX_SIGMA
```

### 4. Regression Detection

**Scenario**: Introduce quality regression

```bash
# Step 1: Establish baseline
mix aiad.baseline.bootstrap --approval-token TEST_TOKEN

# Step 2: Introduce regression (e.g., remove test)
# [Manual: Delete a test file or add compilation warning]

# Step 3: Attempt quality check (should detect regression)
mix aiad.baseline.compare --mode ci --tolerance strict
# Expected: Regression detected, incident created

# Step 4: Check incident details
mix aiad.incidents.list --type regression --last-1h
# Expected: Regression incident with KPI details
```

### 5. Red Build Lockdown

**Scenario**: Trigger and test lockdown mechanism

```bash
# Step 1: Create critical incident (simulation)
mix aiad.incidents.create --type \"contract_mismatch\" --severity critical

# Step 2: Verify lockdown activation
mix aiad.lockdown.status
# Expected: EXIT 1 - RED BUILD LOCKDOWN ACTIVE

# Step 3: Attempt pipeline (should be blocked)
mix aiad.six_sigma --mode ci
# Expected: EXIT 6 - LOCKDOWN TRIGGERED

# Step 4: Release lockdown (requires authority)
mix aiad.lockdown.release --authority ARCHER_SUPREME --reason \"Demo complete\"
```

---

## 🔧 COMMANDS REFERENCE

### Core Commands

| Command | Purpose | Example |
|---------|---------|---------|
| `mix aiad.six_sigma` | Execute quality gates | `mix aiad.six_sigma --mode ci --phase detect` |
| `mix aiad.lockdown.status` | Check lockdown status | `mix aiad.lockdown.status --check-only` |
| `mix aiad.compliance.stamp` | Generate compliance stamp | `mix aiad.compliance.stamp --expiration-hours 24` |
| `mix aiad.baseline.compare` | Compare against baseline | `mix aiad.baseline.compare --mode ci --tolerance strict` |
| `mix aiad.environment.attest` | Create environment attestation | `mix aiad.environment.attest --mode ci` |

### Incident Management

| Command | Purpose | Example |
|---------|---------|---------|
| `mix aiad.incidents.create` | Create incident | `mix aiad.incidents.create --type gate_failure --severity high` |
| `mix aiad.incidents.list` | List incidents | `mix aiad.incidents.list --severity high --last-24h` |
| `mix aiad.incidents.summary` | Generate summary | `mix aiad.incidents.summary --pipeline $CI_PIPELINE_ID` |
| `mix aiad.incidents.trends` | Trend analysis | `mix aiad.incidents.trends --output markdown` |

### Evidence Management

| Command | Purpose | Example |
|---------|---------|---------|
| `mix aiad.evidence.emit` | Emit evidence | `mix aiad.evidence.emit --mode ci --chain` |
| `mix aiad.evidence.verify` | Verify evidence | `mix aiad.evidence.verify --chain .aiad/evidence/chain.json` |
| `mix aiad.evidence.list` | List evidence runs | `mix aiad.evidence.list --limit 10` |

### Tamper Guards

| Command | Purpose | Example |
|---------|---------|---------|
| `mix aiad.tamper_guard.check` | Check for tampering | `mix aiad.tamper_guard.check --level paranoid` |
| `mix aiad.tamper_guard.verify-hooks` | Verify git hooks | `mix aiad.tamper_guard.verify-hooks` |
| `mix aiad.tamper_guard.monitor` | Real-time monitoring | `mix aiad.tamper_guard.monitor --realtime` |

---

## 🚨 EXIT CODES

| Code | Meaning | Action Required |
|------|---------|-----------------|
| **0** | All gates passed - PERFECT | ✅ Proceed with confidence |
| **1** | Non-critical gate failures | ⚠️ Review warnings, fix if possible |
| **2** | Critical gate failures | 🚫 **BLOCK** - Fix immediately |
| **3** | Security gate failures | 🚨 **CRITICAL** - Security review |
| **4** | Evidence mismatch/tampering | 🕵️ **INVESTIGATE** - Potential compromise |
| **5** | Contract tamper detected | 🚨 **CRITICAL** - Contact ARCHER SUPREME |
| **6** | Lockdown triggered/bypass attempt | 🔒 **BLOCKED** - Escalate immediately |

---

## 🎯 ENFORCEMENT PRINCIPLES

### NO MERCY
- **Zero Tolerance**: No incomplete implementations, no quality violations
- **Complete Execution**: Finish completely or deliver nothing
- **Quality First**: All quality gates must pass before any merge
- **No Excuses**: Fix immediately, never defer to \"later\"

### NO DOUBTS
- **Full Investigation**: Understand completely before acting
- **Decisive Action**: Once decided, execute with full commitment
- **Evidence-Based**: Every claim backed by tests and verification
- **Verified Results**: No unvalidated claims, no unchecked outputs

### PSYCHO MODE
- **Absolute Enforcement**: No bypass flags, no exceptions
- **Tamper Proof**: All evidence cryptographically signed
- **Chain Verification**: Unbroken chain of evidence required
- **Incident Tracking**: All violations create permanent audit trail

---

## 📞 SUPPORT & ESCALATION

### Authority Levels

| Level | Authority | Scope | Contact |
|-------|-----------|-------|---------|
| **L1** | Quality Team | Standard violations, warnings | @quality-team |
| **L2** | ARCHER SUPREME | Critical violations, lockdown | @archer-supreme |
| **L3** | SYSTEM ADMIN | Infrastructure, emergency | @system-admin |
| **L4** | SECURITY TEAM | Security incidents, breaches | @security-team |

### Emergency Contacts

**Red Build Lockdown**: Immediately contact @archer-supreme
**Security Incident**: Immediately contact @security-team
**System Compromise**: Immediately contact @system-admin
**Contract Tampering**: Immediately escalate to L2+

### Incident Response

1. **Assess severity** using incident classification
2. **Document thoroughly** in incident tracking system
3. **Escalate appropriately** based on authority levels
4. **Coordinate response** with stakeholders
5. **Verify resolution** before clearing incident

---

**CLASSIFIED**: TAMPER_PROOF_COMPLIANCE
**AUTHORITY**: ARCHER SUPREME ABSOLUTE - PSYCHO MODE
**DOCTRINE**: NO MERCY, NO DOUBTS
**VERSION**: 2.0.0-psycho
**DATE**: 2025-12-27

*\"Quality is not negotiable. Evidence is immutable. Bypass is impossible.\"*

---

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
