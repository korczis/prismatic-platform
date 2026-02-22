# Emergency Procedures - Crisis Response Guide

**Authority**: Rollback Librarian
**Last Updated**: 2025-10-19
**Version**: 1.0
**Classification**: CRITICAL - Keep Updated

## Overview

This document provides emergency response procedures for crisis scenarios involving the Prismatic Platform hygiene infrastructure. Designed for rapid execution under extreme time pressure by any team member.

---

## Emergency Contact Tree

### Immediate Response (0-5 minutes)

**On-Call Rotation**: PagerDuty auto-escalation
- Primary: On-Call Engineer
- Secondary: Platform Lead (auto-escalate after 5 min)
- Tertiary: Architecture Lead (auto-escalate after 10 min)

### Communication Channels

**Critical Incidents**:
- Slack: `#incident-response` (auto-created by PagerDuty)
- Phone: Conference bridge auto-dialed
- Status Page: Auto-updated by incident bot

**Coordination**:
- Incident Commander: First responder
- Technical Lead: Platform/Architecture Lead
- Communications Lead: Engineering Manager

---

## Crisis Severity Levels

### Level 1: CRITICAL (Production Down)

**Symptoms**:
- Complete production outage
- Data loss or corruption
- Security breach active
- VM crashes from hygiene violations

**Response Time**: Immediate (< 2 minutes)
**Authority**: Full emergency powers
**Action**: Execute immediate rollback, no approval needed

### Level 2: SEVERE (Major Degradation)

**Symptoms**:
- Quality gates blocking ALL commits
- CI/CD pipeline completely stuck
- Critical hotfix cannot be deployed
- Performance degraded > 50%

**Response Time**: < 5 minutes
**Authority**: Skip approval for infrastructure changes
**Action**: Disable quality gates, deploy fix, restore gates later

### Level 3: HIGH (Significant Impact)

**Symptoms**:
- Quality gates causing > 2 hour delays
- Multiple PRs blocked by false positives
- Team productivity significantly impacted
- Non-critical features broken

**Response Time**: < 15 minutes
**Authority**: Standard approval process expedited
**Action**: Evaluate rollback vs. fix forward

### Level 4: MEDIUM (Operational Issues)

**Symptoms**:
- Individual PR blocked by gates
- CI taking longer than usual
- Minor false positives
- Documentation gaps

**Response Time**: Normal process
**Authority**: Standard approval
**Action**: Fix issues through normal process

---

## Emergency Procedure Matrix

| Crisis Type | Severity | Procedure | Page |
|-------------|----------|-----------|------|
| Production Outage | L1 | EP-1: Emergency Production Rollback | [Jump](#ep-1-emergency-production-rollback) |
| VM Crash (Atom Exhaustion) | L1 | EP-2: Atom Table Crisis Response | [Jump](#ep-2-atom-table-crisis-response) |
| Quality Gates Lockout | L2 | EP-3: Quality Gate Emergency Disable | [Jump](#ep-3-quality-gate-emergency-disable) |
| Hotfix Blocked | L2 | EP-4: Emergency Hotfix Bypass | [Jump](#ep-4-emergency-hotfix-bypass) |
| CI/CD Pipeline Down | L2 | EP-5: Pipeline Recovery | [Jump](#ep-5-pipeline-recovery) |
| False Positive Storm | L3 | EP-6: Static Analysis Emergency Whitelist | [Jump](#ep-6-static-analysis-emergency-whitelist) |

---

## EP-1: Emergency Production Rollback

**Severity**: Level 1 (CRITICAL)
**Time Budget**: < 5 minutes
**Authority**: No approval required

### When to Use

- Production application won't start
- Deployment caused immediate outage
- Data corruption detected
- Security incident related to recent deployment

### Execution Steps

#### Step 1: Immediate Rollback Trigger (30 seconds)

```bash
# On your workstation (any team member can execute)
cd /path/to/prismatic-platform

# Trigger emergency rollback
./scripts/emergency-rollback.sh

# This script automatically:
# 1. Reverts to last known good deployment
# 2. Updates status page
# 3. Notifies team via PagerDuty/Slack
```

**Manual Execution** (if script unavailable):

```bash
# Production rollback via Fly.io
fly releases --app prismatic-production
# Note the last stable release number (e.g., v47)

# Rollback to stable release
fly releases rollback v47 --app prismatic-production --yes

# Verify rollback
fly status --app prismatic-production
```

#### Step 2: Verify System Recovery (1 minute)

```bash
# Health check
curl https://app.prismatic.io/api/health

# Expected response:
# {"status": "healthy", "version": "vX.Y.Z"}

# Check error rate (if monitoring available)
curl https://metrics.prismatic.io/api/errors/rate/5m
```

#### Step 3: Notify Stakeholders (1 minute)

```bash
# Automatic notification (if script used)
# Or manual:
./scripts/notify-emergency.sh "PRODUCTION ROLLBACK COMPLETE. System restored to vX.Y.Z. Investigating issue."

# Slack: #incident-response
# Status Page: Auto-updated by script
```

#### Step 4: Incident Documentation (2 minutes)

```bash
# Create incident report
cat > docs/incidents/INCIDENT-$(date +%Y%m%d-%H%M%S)-production-rollback.md <<EOF
# Production Emergency Rollback

**Timestamp**: $(date)
**Severity**: CRITICAL
**Rolled Back From**: vX.Y.Z
**Rolled Back To**: vX.Y.Z-1
**Duration**: [Minutes system was down]

## Symptoms
[What happened]

## Actions Taken
- Emergency rollback executed at [time]
- System verified healthy at [time]
- Stakeholders notified at [time]

## Current Status
[System state after rollback]

## Next Steps
- [ ] Root cause analysis
- [ ] Create fix
- [ ] Plan re-deployment

**Incident Commander**: [Name]
EOF
```

### Verification Checklist

- [ ] Production application responding
- [ ] Health endpoint returns 200 OK
- [ ] Error rate returned to baseline
- [ ] User authentication working
- [ ] Critical functionality verified
- [ ] Team notified
- [ ] Incident report created

### Escalation

If rollback does NOT resolve issue:
- **Escalate to**: Architecture Lead + CTO
- **Action**: Investigate deeper infrastructure issues
- **Communication**: Update status page with ETA

---

## EP-2: Atom Table Crisis Response

**Severity**: Level 1 (CRITICAL)
**Time Budget**: < 10 minutes
**Authority**: No approval required

### When to Use

VM crashes with error:
```
no more index entries in atom_tab (max=1048576)
Crash dump was written to: erl_crash.dump
```

This indicates **active attack** or **critical bug** creating unbounded atoms.

### Execution Steps

#### Step 1: Immediate System Isolation (1 minute)

```bash
# If still accessible, scale down to minimal capacity
fly scale count 1 --app prismatic-production

# If completely down, prepare for cold restart
fly restart --app prismatic-production
```

#### Step 2: Emergency Atom Safety Deployment (3 minutes)

```bash
# On workstation
cd /path/to/prismatic-platform

# Deploy emergency atom safety patch
git checkout main
git pull origin main

# Create emergency branch
git checkout -b emergency/atom-safety-$(date +%Y%m%d-%H%M)

# Apply emergency whitelist enforcement
cp scripts/emergency-patches/atom-safety-strict.ex lib/emergency_patch.ex

# Force whitelist validation on ALL inputs
# (This patch is pre-written for this emergency)

# Deploy immediately (bypass all gates)
git add .
git commit -m "EMERGENCY: Atom table exhaustion fix" --no-verify
git push origin emergency/atom-safety-$(date +%Y%m%d-%H%M) --no-verify

# Deploy to production
fly deploy --app prismatic-production --strategy immediate
```

#### Step 3: Identify Attack Source (3 minutes)

```bash
# SSH to production instance (if accessible)
fly ssh console --app prismatic-production

# Check recent atom creation patterns
# (Requires Erlang observer or custom telemetry)
erl -name debug@127.0.0.1 -setcookie $(fly secrets list | grep ERLANG_COOKIE)

# In Erlang shell:
length(erlang:registered()).
# If close to 1048576, atom table is nearly full

# Check logs for suspicious patterns
fly logs --app prismatic-production | grep -i "atom\|String.to_atom" | tail -100

# Look for:
# - Repeated requests with random parameter names
# - Unusual API endpoints being hit
# - Specific IP addresses or user agents
```

#### Step 4: Block Attack Vector (2 minutes)

```bash
# If attack source identified:

# Option A: Block at firewall (if IP-based attack)
fly ips allocate-v4 --app prismatic-production
# Then configure firewall rules to block attacker IPs

# Option B: Disable vulnerable endpoint (if endpoint-based)
# Edit config to disable specific routes
fly config set DISABLE_ENDPOINT_X=true --app prismatic-production
fly restart --app prismatic-production

# Option C: Rate limiting (if distributed attack)
fly config set RATE_LIMIT_GLOBAL=100 --app prismatic-production
fly restart --app prismatic-production
```

#### Step 5: System Recovery Verification (1 minute)

```bash
# Verify system stable
fly status --app prismatic-production

# Check atom table usage
fly ssh console --app prismatic-production -C "erl -eval 'io:format(\"~p~n\",[length(erlang:registered())]),halt().'"

# Should be < 500,000 (safe zone)
```

### Post-Crisis Actions

Within 1 hour:
- [ ] Full audit of String.to_atom usage
- [ ] Review all API endpoints for atom creation
- [ ] Implement stricter input validation
- [ ] Deploy enhanced monitoring for atom table growth

Within 24 hours:
- [ ] Forensic analysis of attack
- [ ] Security review of all input boundaries
- [ ] Update Support.AtomValidator with findings
- [ ] Create prevention mechanisms

---

## EP-3: Quality Gate Emergency Disable

**Severity**: Level 2 (SEVERE)
**Time Budget**: < 3 minutes
**Authority**: On-call engineer authorization

### When to Use

- All team members blocked from committing
- CI/CD pipeline stuck on false positives
- Critical hotfix must be deployed immediately
- Quality gates causing cascading failures

### Execution Steps

#### Step 1: Disable Pre-Commit Hooks (30 seconds)

```bash
# Execute on your workstation
cd /path/to/prismatic-platform

# Disable immediately
./scripts/disable-quality-gates.sh

# Or manually:
mv .githooks/pre-commit .githooks/pre-commit.DISABLED
```

#### Step 2: Disable CI Quality Gates (1 minute)

```bash
# Disable CI workflow
git checkout main
git pull origin main

git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.DISABLED

# Commit and push
git add .
git commit -m "EMERGENCY: Disable quality gates [INCIDENT-$(date +%s)]" --no-verify
git push origin main --no-verify
```

#### Step 3: Broadcast to Team (30 seconds)

```bash
# Notify all developers
./scripts/broadcast-team.sh "EMERGENCY: Quality gates temporarily disabled. Proceed with commits. Exercise extreme caution with String.to_atom and Process.sleep."

# Or manual Slack post to #engineering:
# @channel EMERGENCY: Quality gates disabled temporarily due to [reason].
# - You can now commit and push
# - Manual code review REQUIRED for all PRs
# - Avoid String.to_atom and Process.sleep
# - Gates will be re-enabled after [incident resolution]
```

#### Step 4: Document Emergency Disable (1 minute)

```bash
cat > QUALITY_GATES_DISABLED_$(date +%Y%m%d-%H%M%S).md <<EOF
# Emergency Quality Gates Disable

**Timestamp**: $(date)
**Reason**: [Brief description of emergency]
**Disabled By**: [Your name]
**Expected Duration**: [Estimate]

## Re-Enable Plan
1. Fix underlying issue
2. Verify fix in staging
3. Gradually re-enable gates
4. Monitor for 24 hours

**Incident Ticket**: INCIDENT-[number]
EOF

git add QUALITY_GATES_DISABLED_*.md
git commit -m "Document quality gates emergency disable" --no-verify
git push origin main --no-verify
```

### Re-Enable Procedure

Once emergency resolved:

```bash
# Step 1: Fix root cause
# [Execute necessary fixes]

# Step 2: Test fixes in staging
git checkout develop
# Deploy to staging and verify

# Step 3: Re-enable pre-commit hooks
mv .githooks/pre-commit.DISABLED .githooks/pre-commit

# Step 4: Re-enable CI quality gates
git mv .github/workflows/quality-gates.yml.DISABLED .github/workflows/quality-gates.yml

# Step 5: Commit and push
git add .
git commit -m "Re-enable quality gates after emergency resolution" --no-verify
git push origin main --no-verify

# Step 6: Notify team
./scripts/broadcast-team.sh "Quality gates re-enabled. All checks now active. Thank you for your patience."
```

---

## EP-4: Emergency Hotfix Bypass

**Severity**: Level 2 (SEVERE)
**Time Budget**: < 10 minutes
**Authority**: Requires architect approval (exception: production down)

### When to Use

- Critical security vulnerability must be patched immediately
- Production outage requires urgent code fix
- Data corruption fix cannot wait for quality gates
- Compliance violation must be addressed immediately

### Execution Steps

#### Step 1: Create Hotfix Branch (1 minute)

```bash
cd /path/to/prismatic-platform

# Create hotfix branch from main
git checkout main
git pull origin main
git checkout -b hotfix/EMERGENCY-$(date +%Y%m%d-%H%M%S)
```

#### Step 2: Apply Minimal Fix (5 minutes)

```bash
# Make ONLY the changes necessary to fix the critical issue
# Keep changes as small as possible
vim [affected files]

# Verify fix locally
mix test [relevant test]
mix compile
```

#### Step 3: Deploy with Gate Bypass (2 minutes)

```bash
# Commit with --no-verify to bypass pre-commit hook
git add [changed files]
git commit -m "HOTFIX: [Brief description] [INCIDENT-XXX]

Critical fix for production issue.
Quality gates bypassed under emergency procedures.
Post-hotfix cleanup required.
" --no-verify

# Push with --no-verify
git push origin hotfix/EMERGENCY-$(date +%Y%m%d-%H%M%S) --no-verify

# Deploy immediately to production
fly deploy --app prismatic-production --strategy immediate
```

#### Step 4: Verify Hotfix (1 minute)

```bash
# Check production health
curl https://app.prismatic.io/api/health

# Verify fix resolves issue
# [Issue-specific verification]

# Monitor for 5 minutes
watch -n 10 'curl -s https://app.prismatic.io/api/health'
```

#### Step 5: Create Cleanup Ticket (1 minute)

```bash
# Document post-hotfix cleanup required
cat > HOTFIX_CLEANUP_$(date +%Y%m%d-%H%M%S).md <<EOF
# Hotfix Cleanup Required

**Hotfix Branch**: hotfix/EMERGENCY-$(date +%Y%m%d-%H%M%S)
**Deploy Time**: $(date)
**Issue Fixed**: [Description]

## Cleanup Tasks
- [ ] Run quality gates on hotfix changes
- [ ] Fix any hygiene violations introduced
- [ ] Add tests for regression prevention
- [ ] Merge cleanup to main
- [ ] Document incident

**Deadline**: 24 hours from hotfix deployment
**Assigned To**: [Hotfix author]
EOF
```

### Post-Hotfix Mandatory Cleanup (Within 24 Hours)

```bash
# Create cleanup branch
git checkout -b hotfix-cleanup/EMERGENCY-$(date +%Y%m%d-%H%M%S)

# Address any hygiene violations
mix compile --warnings-as-errors --force
mix credo --strict

# Add tests
# [Write regression tests]

# Commit with quality gates ENABLED
git add .
git commit -m "Cleanup hotfix: Address hygiene violations and add tests"
git push origin hotfix-cleanup/EMERGENCY-$(date +%Y%m%d-%H%M%S)

# Create PR with normal review process
gh pr create --title "Hotfix cleanup: [description]" --body "Addresses hygiene violations from emergency hotfix."
```

---

## EP-5: Pipeline Recovery

**Severity**: Level 2 (SEVERE)
**Time Budget**: < 15 minutes
**Authority**: Platform lead approval

### When to Use

- CI/CD pipeline completely stuck
- All builds failing due to infrastructure
- Quality gates timing out
- GitHub Actions outage

### Execution Steps

#### Step 1: Assess Pipeline State (2 minutes)

```bash
# Check GitHub Actions status
curl https://www.githubstatus.com/api/v2/status.json

# Check recent workflow runs
gh run list --limit 10

# Check for stuck jobs
gh run list --status in_progress
```

#### Step 2: Cancel Stuck Workflows (1 minute)

```bash
# Cancel all running workflows
gh run list --status in_progress --json databaseId -q '.[].databaseId' | xargs -I {} gh run cancel {}

# Verify cancellation
gh run list --status in_progress
# Should show no results
```

#### Step 3: Bypass Pipeline Temporarily (2 minutes)

```bash
# If GitHub Actions unavailable, deploy directly
cd /path/to/prismatic-platform

# Ensure code is ready
mix compile --warnings-as-errors --force
mix test

# Direct deploy (bypassing CI)
fly deploy --app prismatic-production --strategy rolling --yes

# Document bypass
echo "$(date): Direct deploy bypassing CI due to pipeline outage" >> deployment.log
```

#### Step 4: Alternative CI Path (5 minutes)

```bash
# If primary CI unavailable, use alternative

# Option A: GitLab CI (if configured)
git remote add gitlab gitlab@gitlab.com:org/prismatic-platform.git
git push gitlab main
# Monitor GitLab CI pipeline

# Option B: Local CI simulation
./scripts/run-ci-locally.sh
# Runs same checks as CI, locally

# Option C: Manual verification
mix compile --warnings-as-errors --force
mix credo --strict
mix test
# If all pass, proceed with deployment
```

#### Step 5: Re-Enable Pipeline (5 minutes)

```bash
# Once infrastructure recovered

# Verify GitHub Actions available
curl https://www.githubstatus.com/api/v2/status.json | jq '.status.description'

# Trigger test workflow
git commit --allow-empty -m "Test workflow after recovery"
git push origin main

# Monitor workflow
gh run watch
```

---

## EP-6: Static Analysis Emergency Whitelist

**Severity**: Level 3 (HIGH)
**Time Budget**: < 30 minutes
**Authority**: Requires architect review

### When to Use

- Legitimate code flagged as violations
- New library causes false positives
- Static analysis rules too strict
- Team velocity severely impacted

### Execution Steps

#### Step 1: Document False Positives (10 minutes)

```bash
# Collect all false positive examples
mkdir -p docs/static-analysis/false-positives-$(date +%Y%m%d)

# For each false positive, create evidence file
cat > docs/static-analysis/false-positives-$(date +%Y%m%d)/example-1.md <<EOF
# False Positive: [Description]

**Location**: [File:Line]
**Violation Type**: [String.to_atom / Process.sleep / etc.]
**Why False Positive**: [Explanation]

## Code Sample
\`\`\`elixir
[Paste code]
\`\`\`

## Justification
[Why this is safe and should be whitelisted]
EOF
```

#### Step 2: Update Whitelist Configuration (5 minutes)

```bash
# Edit whitelist config
vim config/quality_gates_whitelist.exs

# Add specific exemptions
config :quality_gates, :static_analysis,
  atom_whitelist: [
    "config/**/*.exs",
    "test/support/**/*.ex",
    "priv/repo/migrations/**/*.exs",
    # NEW EXEMPTIONS (with justification comments)
    "lib/special_module.ex"  # Safe: atoms from compile-time config
  ]
```

#### Step 3: Test Whitelist (5 minutes)

```bash
# Run static analysis with new whitelist
mix compile --warnings-as-errors --force

# Verify violations resolved
grep -rn "String\.to_atom(" lib/ apps/*/lib/ | grep -v "$(cat config/quality_gates_whitelist.exs | grep -v '#')"

# Should show no results for whitelisted locations
```

#### Step 4: Deploy Whitelist Update (5 minutes)

```bash
# Commit whitelist changes
git add config/quality_gates_whitelist.exs
git add docs/static-analysis/false-positives-*/

git commit -m "Update static analysis whitelist: [Brief reason]

Added exemptions for:
- [Location 1]: [Justification]
- [Location 2]: [Justification]

See docs/static-analysis/false-positives-$(date +%Y%m%d)/ for details.
"

# Push update
git push origin main

# Notify team
./scripts/broadcast-team.sh "Static analysis whitelist updated. Re-run pre-commit hooks to pick up changes: git pull && cp .githooks/pre-commit .git/hooks/"
```

#### Step 5: Schedule Whitelist Review (5 minutes)

```bash
# Create calendar reminder for quarterly whitelist review
cat > docs/static-analysis/WHITELIST_REVIEW_SCHEDULE.md <<EOF
# Whitelist Review Schedule

## Next Review: $(date -d '+3 months' +%Y-%m-%d)

## Review Checklist
- [ ] Review all whitelist entries
- [ ] Remove obsolete exemptions
- [ ] Verify justifications still valid
- [ ] Update documentation

## Current Exemptions
$(grep -v '^#' config/quality_gates_whitelist.exs | grep -v '^config' | grep -v '^$')
EOF
```

---

## Communication Templates

### Template: Emergency Rollback Announcement

```
@channel EMERGENCY ROLLBACK COMPLETED

**Severity**: CRITICAL
**Action Taken**: Production rolled back to v[X.Y.Z]
**Reason**: [Brief description of issue]
**Current Status**: System stable and operational
**Impact**: [Downtime duration], [Affected users]

**Next Steps**:
1. Root cause analysis in progress
2. Fix development started
3. Estimated resolution: [Timeframe]

**Incident Commander**: @[Name]
**Status Updates**: This channel every 15 minutes
**Questions**: DM incident commander
```

### Template: Quality Gates Disabled

```
@channel QUALITY GATES TEMPORARILY DISABLED

**Reason**: [Emergency situation description]
**Duration**: Estimated [timeframe]
**Impact**: Pre-commit hooks and CI quality checks bypassed

**IMPORTANT**:
- Manual code review REQUIRED for ALL PRs
- Avoid String.to_atom with untrusted input
- Avoid Process.sleep in lib/ directories
- Avoid Decimal.* in guard clauses
- Extra vigilance needed

**Re-Enable Plan**: [Brief outline]
**Questions**: @[Platform Lead]
```

### Template: Hotfix Deployed

```
HOTFIX DEPLOYED: v[X.Y.Z]

**Issue Fixed**: [Brief description]
**Deployed At**: $(date)
**Verification**: System operational, issue resolved
**Quality Gates**: Bypassed (emergency procedures)

**Post-Hotfix Actions**:
- [ ] Cleanup PR: [Link when created]
- [ ] Hygiene validation: Due within 24 hours
- [ ] Incident report: [Link when created]

**Deployed By**: @[Name]
```

---

## Post-Crisis Procedures

### Mandatory Post-Crisis Actions (Within 24 Hours)

1. **Incident Report**:
   - Document timeline
   - Identify root cause
   - List actions taken
   - Calculate impact (downtime, users affected, revenue lost)

2. **Hygiene Restoration**:
   - Fix any violations introduced during emergency
   - Re-enable all quality gates
   - Verify gates functioning correctly
   - Update monitoring for similar issues

3. **Team Debrief**:
   - Conduct incident retrospective
   - Identify improvements to emergency procedures
   - Update documentation
   - Share learnings

4. **Stakeholder Communication**:
   - Notify customers (if externally impacting)
   - Update status page with post-mortem
   - Inform leadership of incident resolution

### Continuous Improvement

After each emergency:

- Update emergency procedures based on learnings
- Add new crisis scenarios if encountered
- Improve monitoring and alerting
- Conduct emergency procedure drills

---

## Emergency Procedure Drills

### Quarterly Drill Schedule

Test these procedures in staging environment:

- **Q1**: EP-1 (Production Rollback)
- **Q2**: EP-3 (Quality Gates Disable)
- **Q3**: EP-4 (Emergency Hotfix)
- **Q4**: EP-5 (Pipeline Recovery)

### Drill Execution

1. Schedule drill time (announce to team)
2. Execute procedure in staging
3. Time execution (target vs. actual)
4. Document issues encountered
5. Update procedures based on findings
6. Re-test after updates

---

## Document Maintenance

**Review Schedule**: Monthly
**Update Trigger**: After any emergency use
**Owner**: Rollback Librarian + Platform Lead

**Version History**:
- 2025-10-19: v1.0 - Initial version
- [Next update after first emergency use]

---

**CRITICAL**: Keep this document accessible offline. Print and post in team area. Ensure all team members know where to find it.

**For Questions**: Contact On-Call Engineer or Platform Lead via PagerDuty

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
