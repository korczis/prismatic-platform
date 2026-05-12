# GitLab Server-Side Pre-Receive Hook Installation

**Purpose**: Enforce AIAD Gate marker presence on the server, preventing commits that bypassed local enforcement from reaching the repository.

**Authority**: ENFORCEMENT_CONTRACT.md §6.1 (defense-in-depth, Layer 5)

**Status**: Hook script created; installation deferred pending GitLab admin access.

## Hook Location

- **Local repository copy**: `.aiad/hooks/pre-receive-aiad-gate-enforcement`
- **GitLab server location**: `/opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement`

## Installation Steps

### Prerequisites

1. SSH access to GitLab server (admin-level)
2. `git` and `bash` available on server
3. Hook script has execute permissions

### Installation Process

```bash
# 1. SSH to GitLab server
ssh your-gitlab-server

# 2. Navigate to hook directory
cd /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d

# 3. Copy the hook script
sudo cp /path/to/prismatic-platform/.aiad/hooks/pre-receive-aiad-gate-enforcement ./aiad-gate-enforcement

# 4. Set proper permissions
sudo chmod 755 aiad-gate-enforcement
sudo chown git:git aiad-gate-enforcement

# 5. Verify installation
sudo -u git bash -x ./aiad-gate-enforcement < /dev/null
# Should output: "[aiad-gate-enforcement] All pushed commits have valid AIAD gate markers ✅"
```

### Deployment via GitLab Configuration

If your GitLab instance uses automated configuration (e.g., Helm, Docker, IaC):

```yaml
# In gitlab.rb or equivalent configuration
gitlab_rails['pre_receive_hook_directory'] = '/opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d'
```

Then add the script:

```bash
cat > /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement << 'EOF'
[contents of .aiad/hooks/pre-receive-aiad-gate-enforcement]
EOF

chmod 755 /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement
chown git:git /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement
```

## How It Works

### Enforcement Logic

The hook checks every commit being pushed for:

1. **AIAD-Gate trailer**: Presence of `AIAD-Gate:` in commit message
   - Indicates commit passed local pre-commit gate
   - OR commit was created before gate was deployed (bootstrap exception)

2. **AIAD-Override trailers**: Multi-factor approval
   - Requires ALL of:
     - `AIAD-Override:`
     - `AIAD-Override-Reason:` (≥12 chars)
     - `AIAD-Override-Approver:`
     - `AIAD-Override-Scope:`

### Exit Codes

- **0**: Accept push (all commits have required markers)
- **1**: Reject push (missing marker or incomplete override)

### Output

On success (all commits have markers):
```
[aiad-gate-enforcement] ✅ abc1234 (feat: ...) has AIAD-Gate trailer
[aiad-gate-enforcement] All pushed commits have valid AIAD gate markers ✅
```

On failure (missing marker):
```
[aiad-gate-enforcement] ❌ def5678 (fix: ...) lacks required AIAD gate marker
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
PUSH REJECTED: AIAD Gate Enforcement (Server-Side)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
...
```

## Interaction with Local Enforcement

### Enforcement Layers (Complete Stack)

| Layer | Location | Phase | When | Action |
|-------|----------|-------|------|--------|
| 1 | `.githooks/pre-commit.d/03-ai-review-gate` | Pre-commit | Before commit created | Block if gate fails |
| 2 | `.githooks/pre-push` (sentinel) | Pre-push | Before push sent | Block if marker missing |
| 3 | `.githooks/pre-push-ai-review` | Pre-push | Before push sent | Re-run AI review |
| 4 | **GitLab Server** (this hook) | Pre-receive | At server | Reject if marker absent |

### Expected Behavior

**Normal flow** (successful commit):
```
1. User stages files
2. Pre-commit gate runs → PASS
3. Commit created with AIAD-Gate trailer
4. User pushes
5. Pre-push sentinel checks marker → OK
6. Pre-push AI review runs (cached) → PASS
7. Server pre-receive checks marker → ACCEPT
8. Push succeeds
```

**Override flow** (approved bypass):
```
1. User stages files
2. Pre-commit gate runs → FAIL (but override approved)
3. Commit created with AIAD-Override trailers (4 required)
4. User pushes
5. Pre-push sentinel checks override trailers → OK
6. Server pre-receive checks override trailers → ACCEPT
7. Push succeeds (with audit trail in .aiad/audit/overrides.jsonl)
```

**Blocked flow** (attempted bypass):
```
1. User bypasses pre-commit with --no-verify (legacy)
2. Commit created WITHOUT markers
3. User pushes
4. Pre-push sentinel detects missing marker → BLOCK
5. (If somehow bypassed locally) Server pre-receive detects missing marker → REJECT
6. Push fails
```

## Testing the Hook

### Manual Test

```bash
# Test with a commit that has AIAD-Gate trailer
git log -1 --format="%B" | grep AIAD-Gate

# If present, hook accepts it
# If absent, hook rejects it

# Can test locally by running hook script with stdin:
bash .aiad/hooks/pre-receive-aiad-gate-enforcement << EOF
refs/heads/main abc1234 refs/heads/main def5678
EOF
```

### GitLab CI Test

Add to `.gitlab-ci.yml`:

```yaml
test:pre-receive-hook:
  stage: test
  script:
    - bash .aiad/hooks/pre-receive-aiad-gate-enforcement < /dev/null
  only:
    - merge_requests
  allow_failure: false
```

## Troubleshooting

### Hook Not Running

**Symptom**: Commits without markers still reach the server

**Causes**:
1. Hook script not in correct directory
2. Not executable (`chmod 755` missing)
3. Wrong ownership (not `git:git`)
4. GitLab configuration doesn't enable pre-receive hooks

**Solution**:
```bash
# Verify hook exists and is executable
ls -l /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement

# Should show: -rwxr-xr-x 1 git git ...

# Verify hook runs (test with empty input)
sudo -u git bash /opt/gitlab/embedded/service/gitlab-shell/hooks/pre-receive.d/aiad-gate-enforcement < /dev/null
```

### False Positives (Rejecting Valid Commits)

**Symptom**: Commits with AIAD-Gate trailer are still rejected

**Causes**:
1. Trailer format incorrect (missing colon, whitespace)
2. Hook bug in marker detection

**Solution**:
1. Verify trailer format:
   ```bash
   git log -1 --format="%B" | grep "^AIAD-Gate:"
   ```
2. Check hook logs on server
3. Report issue with exact commit SHA

### Audit Trail Issues

**Symptom**: Override commits accepted but not logged

**Cause**: .aiad/audit directory not writable by `git` user

**Solution**:
```bash
# Ensure audit directory exists and is writable
sudo mkdir -p /opt/gitlab/repositories/your-repo.git/.aiad/audit
sudo chown -R git:git /opt/gitlab/repositories/your-repo.git/.aiad
sudo chmod 750 /opt/gitlab/repositories/your-repo.git/.aiad
```

## Monitoring & Auditing

### View Rejection Log

Most GitLab setups log hook output to:
```bash
tail -f /var/log/gitlab/gitlab-shell/gitlab-shell.log | grep aiad-gate-enforcement
```

### View Override Audit Trail

On the server, check the repository's audit ledger:
```bash
cat /opt/gitlab/repositories/your-repo.git/.aiad/audit/overrides.jsonl | jq .
```

## References

- **Contract Authority**: `docs/ai-review/ENFORCEMENT_CONTRACT.md` §6.1
- **Local Hook**: `.githooks/pre-push-aiad-gate-marker`
- **Local Gate**: `.githooks/pre-commit.d/03-ai-review-gate`
- **Issue**: #1707
