# HARD ENFORCEMENT PROTOCOL v8.0

**Classification**: MANDATORY COMPLIANCE
**Effective Date**: 2025-12-07
**Authority**: Platform Quality Enforcement Division

---

## EXECUTIVE SUMMARY

**Current State**: EXTREME CRISIS
- 9,984 Elixir files
- 555 TODOs = 1,110 QDP
- 6,255 Credo violations = ~12,255 QDP
- **TOTAL: ~13,365 QDP**

**Required Response**: DAILY MANDATORY ELIMINATION
- Daily quota: **50 QDP** (CRISIS level)
- Estimated time to zero: **267 days** at minimum quota
- Accelerated path: **134 days** at 100 QDP/day

---

## 1. ENFORCEMENT MECHANISMS

### 1.1 Pre-Commit Hook (BLOCKING - NO BYPASS)

**Location**: `.git/hooks/pre-commit`
**Install**: `./scripts/enforcement/HARD_ENFORCEMENT_v8.sh install-hooks`

**Gates**:
1. **Syntax Validation** - BLOCKING
2. **Compilation Check** - BLOCKING
3. **TODO Compliance** - BLOCKING (no new TODOs without tickets)
4. **Debug Statement Check** - BLOCKING
5. **Security Scan** - BLOCKING
6. **Penalty Status** - BLOCKING if Level 3
7. **Net QDP Reduction** - BLOCKING for protected branches

**Bypass**: NONE. There is no `--no-verify` escape.

### 1.2 Pre-Push Hook (FULL QUALITY GATE)

**Location**: `.git/hooks/pre-push`

**Gates**:
1. **Zero-Warning Compilation** - BLOCKING
2. **Full Test Suite** - BLOCKING
3. **Credo Strict Mode** - BLOCKING (critical violations)
4. **Quality Gates** - BLOCKING
5. **Format Check** - BLOCKING

**Bypass**: NONE.

### 1.3 CI/CD Blocking (MR Gates)

**Location**: `.enforcement/gitlab-ci-quality.yml`

**Jobs**:
- `quality:compilation` - Zero warnings, all environments
- `quality:tests` - Full test suite with coverage
- `quality:credo` - Strict mode, critical = block
- `quality:gates` - Platform quality gates
- `quality:format` - Code formatting
- `quality:qdp-check` - QDP threshold enforcement
- `quality:mr-gate` - Net TODO increase blocked

**Merge Blockers**:
- Any quality job failure
- Net TODO increase
- Critical Credo violations
- Compilation warnings

---

## 2. DAILY QUOTA SYSTEM

### 2.1 Quota Levels

| Total QDP | Level | Daily Quota | Time to Zero |
|-----------|-------|-------------|--------------|
| >10,000 | EXTREME_CRISIS | 50 QDP | 200+ days |
| 5,000-10,000 | EMERGENCY | 30 QDP | 167-333 days |
| 2,500-5,000 | AGGRESSIVE | 20 QDP | 125-250 days |
| <2,500 | STANDARD | 10 QDP | <250 days |

### 2.2 Daily Ritual Requirements

**Every developer, every day**:

```bash
# Morning (before any work)
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh daily

# This displays:
# 1. Current QDP count
# 2. Yesterday's performance
# 3. Today's quota
# 4. Easiest elimination targets
# 5. Required actions
```

### 2.3 Quota Verification

```bash
# Before any commit
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota

# Output:
# - Yesterday QDP: X
# - Today QDP: Y
# - Eliminated: X-Y
# - Required: 50
# - Status: PASS/FAIL
```

---

## 3. PENALTY SYSTEM

### 3.1 Penalty Levels

| Missed Days | Level | Consequence |
|-------------|-------|-------------|
| 3 | Level 1 | WARNING - Notification |
| 5 | Level 2 | RESTRICTION - Commit message proof required |
| 7 | Level 3 | LOCK - All commits blocked until quota met |

### 3.2 Level 3 Recovery

When Level 3 is active:
1. No commits allowed to any branch
2. Must eliminate 50+ QDP before unlock
3. Run `./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota` to verify
4. Penalty clears when daily quota is met

### 3.3 Streak Tracking

**Positive reinforcement**:
- Consecutive days meeting quota = streak
- Streak visible in dashboard
- Streak of 30+ days = recognition

**Streak breaks**:
- Missing daily quota = streak reset to 0
- Must rebuild from scratch

---

## 4. APP-LEVEL QUALITY RADAR

### 4.1 Generation

```bash
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh radar
```

### 4.2 Status Levels

| QDP | Status | Action |
|-----|--------|--------|
| 0 | PERFECT | Maintain |
| <50 | GOOD | Routine cleanup |
| 50-199 | ATTENTION | Scheduled elimination |
| 200-499 | WARNING | Priority focus |
| 500+ | CRITICAL | Immediate intervention |

### 4.3 Focus Areas

Apps in CRITICAL or WARNING status:
- Must be addressed before new feature work
- Assigned elimination owner
- Weekly progress review

---

## 5. E2E ROUTE PROTECTION

### 5.1 Critical Routes

The following routes MUST have E2E tests:
- Authentication flows
- Core API endpoints
- Dashboard views
- Admin functions
- Quality gate displays
- Workflow operations

### 5.2 Coverage Requirements

- Minimum: 80% critical route coverage
- Target: 100% critical route coverage
- Pre-push verification enabled

### 5.3 Enforcement

```elixir
# In test helper
PrismaticPlatform.E2EEnforcement.enforce!()
```

Fails push if coverage below threshold.

---

## 6. MEASUREMENT DASHBOARD

### 6.1 Access

```bash
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh dashboard
```

**Output**: `.enforcement/dashboard.md`

### 6.2 Tracked Metrics

- Total QDP (daily)
- QDP by category
- Elimination rate
- Streak days
- App-level breakdown
- Trend analysis

### 6.3 Reporting Cadence

- Daily: Quota check
- Weekly: App radar review
- Monthly: Trend analysis
- Quarterly: Strategy adjustment

---

## 7. IMPLEMENTATION CHECKLIST

### Day 1: Setup

```bash
# 1. Run full setup
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh full-setup

# 2. Verify hooks installed
ls -la .git/hooks/pre-commit .git/hooks/pre-push

# 3. Calculate baseline
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh calculate

# 4. Add CI/CD config to .gitlab-ci.yml
echo "include: ['.enforcement/gitlab-ci-quality.yml']" >> .gitlab-ci.yml
```

### Day 2+: Daily Operation

```bash
# Morning ritual (MANDATORY)
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh daily

# During work: Fix TODOs and Credo violations
# Each TODO fix = 2 QDP
# Each Credo fix = 1-3 QDP

# Before commits: Verify quota
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota

# End of day: Generate dashboard
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh dashboard
```

### Weekly: Review

```bash
# Generate radar
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh radar

# Review CRITICAL apps
# Assign elimination owners
# Update strategy if needed
```

---

## 8. EXCEPTION HANDLING

### 8.1 No Exceptions

There are no exceptions to:
- Pre-commit gates
- Pre-push quality gates
- Daily quota requirements

### 8.2 Emergency Bypass (EXTREMELY RARE)

In case of production emergency requiring immediate hotfix:
1. Document the emergency
2. Use a dedicated hotfix branch
3. Create immediate TODO with ticket
4. Backfill elimination within 24 hours
5. Report bypass to quality team

**THIS IS NOT A NORMAL WORKFLOW. ABUSE WILL BE DETECTED.**

---

## 9. CONSEQUENCES OF NON-COMPLIANCE

### Individual Level

1. Commit blocking (immediate)
2. Push blocking (immediate)
3. MR blocking (immediate)
4. Penalty escalation (3-5-7 days)
5. Branch lock (Level 3)

### Team Level

1. Weekly quality review
2. Sprint velocity impact
3. Technical debt tracking
4. Quality gate failures visible

### Platform Level

1. Production deployment gates
2. Release blocking
3. Quality score trending
4. Executive visibility

---

## 10. SUCCESS CRITERIA

### Phase 1: Stabilization (90 days)
- QDP < 10,000 (from 13,365)
- All developers meeting quota
- Zero Level 3 penalties active

### Phase 2: Reduction (180 days)
- QDP < 5,000
- 50% of apps at GOOD or better
- E2E coverage > 80%

### Phase 3: Excellence (365 days)
- QDP < 1,000
- 90% of apps at GOOD or better
- Zero CRITICAL apps
- E2E coverage > 95%

### Phase 4: Perfection
- QDP = 0
- All apps PERFECT
- Zero technical debt
- 100% E2E coverage

---

## COMMAND REFERENCE

```bash
# Full setup (run once)
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh full-setup

# Daily operations
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh daily        # Morning ritual
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh calculate    # Current QDP
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota  # Quota status

# Management
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh radar        # App quality
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh dashboard    # Metrics
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh install-hooks # Reinstall hooks

# Configuration
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh cicd         # CI/CD config
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh e2e          # E2E protection
```

---

**NO EXCUSES. NO EXCEPTIONS. NO MERCY.**

*This protocol is non-negotiable. Quality is not optional.*

---

*Document Version: 8.0*
*Last Updated: 2025-12-07*
*Authority: ARCHER SUPREME Quality Enforcement Division*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
