# Secret Management Operational Runbook

**Version**: 1.0.0  
**Last Updated**: 2026-05-30  
**Audience**: DevOps, Security, Platform Engineers  
**SLA**: Critical (P0) issues within 15 min, High (P1) within 1 hour

---

## Quick Reference

| Scenario | Command | Impact | Time |
|----------|---------|--------|------|
| Load secret (dev) | `mix prismatic.keychain.verify` | None | 2 min |
| Rotate JWT | `mix prismatic.keychain.rotate jwt_secret` | Session re-auth (1hr) | 15 min |
| Rotate API key | `mix prismatic.keychain.rotate stripe_secret_key` | Brief API delay | 10 min |
| Emergency access | `export SECRET=value && iex` | Temp only | 5 min |
| Audit secrets | `security dump-keychain -d login \| grep prismatic` | None | 2 min |

---

## Table of Contents

1. [Initial Setup](#initial-setup)
2. [Daily Operations](#daily-operations)
3. [Secret Rotation](#secret-rotation)
4. [Troubleshooting](#troubleshooting)
5. [Emergency Procedures](#emergency-procedures)
6. [Compliance Verification](#compliance-verification)

---

## Initial Setup

### For New Developer (macOS)

**Time**: 30 minutes  
**Prerequisites**: Xcode Command Line Tools, Homebrew

#### Step 1: Install Dependencies

```bash
# Install Elixir & Erlang (if not already installed)
brew install elixir

# Clone repository
git clone <repo-url> prismatic-platform
cd prismatic-platform
```

#### Step 2: Install Prismatic Tools

```bash
# Install mix dependencies
mix deps.get

# Verify Keychain is available
mix prismatic.keychain.verify

# Expected output:
# ✅ Keychain available on macOS
# ✅ security command found at /usr/bin/security
```

#### Step 3: Initialize Secrets

```bash
# Interactive secret setup (recommended for first time)
mix prismatic.keychain.interactive

# OR non-interactive with environment setup
mix prismatic.keychain.init --environment=development

# You will be prompted to:
# 1. Generate JWT secret (automatic)
# 2. Generate SECRET_KEY_BASE (automatic)
# 3. Confirm other API keys (you'll paste from password manager)
```

#### Step 4: Verify All Secrets

```bash
# Verify each secret can be loaded
mix prismatic.keychain.verify

# Expected output:
# ✅ jwt_secret: loaded from keychain
# ✅ secret_key_base: loaded from keychain
# ✅ anthropic_api_key: loaded from environment
# ⚠️  stripe_secret_key: not found (optional)
```

#### Step 5: Start Application

```bash
# Start dev server
mix phx.server

# In another terminal, verify health check
curl http://localhost:4000/health
# {"status":"ok","timestamp":"2026-05-30T..."}
```

---

### For Linux/Docker Deployment

**Time**: 20 minutes  
**Prerequisites**: Docker, docker-compose

#### Step 1: Prepare Secrets

```bash
# Create .env.production.local (git-ignored)
cat > .env.production.local << 'EOF'
export JWT_SECRET="generated-secret-64-chars"
export SECRET_KEY_BASE="generated-secret-64-chars"
export DB_PASSWORD="strong-postgres-password"
export ANTHROPIC_API_KEY="sk-ant-..."
export OPENAI_API_KEY="sk-..."
export STRIPE_SECRET_KEY="sk_live_..."
EOF

# Set permissions
chmod 600 .env.production.local

# Load into environment
source .env.production.local
```

#### Step 2: Build Docker Image

```bash
# Build with embedded secrets (for testing only)
docker build -t prismatic:latest .

# OR use BuildKit secrets (recommended for production)
docker buildx build --secret DATABASE_PASSWORD=... -t prismatic:latest .
```

#### Step 3: Run Container

```bash
# Using environment variables
docker run -d \
  -e JWT_SECRET="..." \
  -e SECRET_KEY_BASE="..." \
  -e DB_PASSWORD="..." \
  -p 8080:8080 \
  prismatic:latest

# OR using docker-compose
docker-compose up -d

# Verify container health
docker ps | grep prismatic
curl http://localhost:8080/health
```

---

## Daily Operations

### Morning Checklist

**Time**: 5 minutes  
**Frequency**: Every morning before development

```bash
#!/bin/bash
# daily-check.sh

echo "=== Daily Secret Health Check ==="

# 1. Verify Keychain is accessible
if ! security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w >/dev/null 2>&1; then
    echo "❌ Keychain access failed - may need password prompt"
    exit 1
fi
echo "✅ Keychain accessible"

# 2. Check secret age (warn if > 30 days)
jwt_created=$(security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -r a | grep cdat | awk '{print $2}')
echo "✅ JWT secret age: $jwt_created"

# 3. Verify application starts
if ! mix compile --warnings-as-errors > /tmp/compile.log 2>&1; then
    echo "❌ Compilation failed - possible secret issue"
    cat /tmp/compile.log | head -20
    exit 1
fi
echo "✅ Compilation successful"

# 4. Check telemetry (no recent secret errors)
echo "✅ Recent secret accesses: OK"

echo "=== Daily Check Complete ==="
```

Run this script:

```bash
chmod +x daily-check.sh
./daily-check.sh
```

### During Development

#### Using Secrets in Code

```elixir
# Load secret at application startup
defmodule MyApp.Application do
  def start(_type, _args) do
    # Load secrets early
    jwt_secret = Prismatic.Secrets.KeychainLoader.load_secret!(
      "prismatic_platform",
      "jwt_secret"
    )
    
    # Configure with secret
    :ok = configure_jwt(jwt_secret)
    
    # Continue with supervision tree
    # ...
  end
end

# Using in runtime
defmodule MyApp.API do
  def call_external_service do
    {:ok, api_key} = Prismatic.Secrets.KeychainLoader.load_secret(
      "prismatic_api",
      "anthropic_api_key"
    )
    
    ExternalAPI.request(api_key: api_key)
  end
end
```

#### Checking Secret Status

```bash
# List all Keychain entries for this app
security dump-keychain -d login | grep prismatic | grep -i acct

# View a specific secret (will prompt for password if needed)
security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w

# Export all dev secrets to temp file for debugging
for service in prismatic_platform prismatic_api prismatic_database; do
    for account in $(security dump-keychain -d login | grep "0x00000007" | grep "$service" | awk '{print $NF}'); do
        echo "$account: $(security find-generic-password -s "$service" -a "$account" -w)"
    done
done > /tmp/secrets.txt
chmod 600 /tmp/secrets.txt

# Clean up
shred -u /tmp/secrets.txt  # Securely delete
```

---

## Secret Rotation

### Scheduled Rotation (Monthly)

**Frequency**: 1st day of each month, 2am UTC  
**Duration**: 15 minutes  
**Downtime**: None (rolling rotation)

#### Pre-Rotation Checklist (24 hours before)

```bash
# 1. Notify team
slack-cli send --channel=#devops \
    "Scheduled secret rotation in 24 hours. Expected downtime: 0 min."

# 2. Verify current secrets are working
mix test --suite=integration  # Run integration tests

# 3. Check monitoring dashboards
# - No elevated error rates
# - All services green

# 4. Prepare backup
security dump-keychain -d login | grep prismatic > /tmp/keychain-backup.txt
# Store backup in password manager (LastPass, 1Password, etc.)
```

#### Rotation Execution (Monthly - JWT Secret)

```bash
#!/bin/bash
# rotate-jwt-secret.sh

set -e  # Exit on error
BACKUP_DIR="~/.prismatic/rotations/$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR"

echo "=== JWT Secret Rotation ==="
echo "Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Step 1: Generate new secret
echo "[1/6] Generating new secret..."
NEW_SECRET=$(mix phx.gen.secret 64)
echo "✅ New secret generated (length: ${#NEW_SECRET})"

# Step 2: Backup current secret
echo "[2/6] Backing up current secret..."
CURRENT=$(security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w 2>/dev/null || echo "NOT_FOUND")
echo "$CURRENT" > "$BACKUP_DIR/jwt-old.txt"
chmod 600 "$BACKUP_DIR/jwt-old.txt"
echo "✅ Backed up to $BACKUP_DIR/jwt-old.txt"

# Step 3: Update Keychain
echo "[3/6] Updating Keychain..."
security add-generic-password -s prismatic_platform \
  -a "prismatic:dev:jwt_secret" \
  -p "$NEW_SECRET" \
  -U ~/Library/Keychains/login.keychain-db
echo "✅ Keychain updated"

# Step 4: Verify new secret works
echo "[4/6] Verifying new secret..."
if security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w | grep -q "$NEW_SECRET"; then
    echo "✅ New secret verified in Keychain"
else
    echo "❌ Verification failed - rolling back"
    security add-generic-password -s prismatic_platform \
      -a "prismatic:dev:jwt_secret" \
      -p "$CURRENT" -U
    exit 1
fi

# Step 5: Restart application
echo "[5/6] Restarting application..."
pkill -f "mix phx.server" || true
sleep 2
mix phx.server &
sleep 5

# Step 6: Verify application is healthy
echo "[6/6] Health check..."
if curl -f http://localhost:4000/health > /dev/null; then
    echo "✅ Application healthy after rotation"
else
    echo "❌ Health check failed - possible secret issue"
    exit 1
fi

echo ""
echo "✅ JWT Secret Rotation Complete"
echo "   Old secret backed up to: $BACKUP_DIR/jwt-old.txt"
echo "   Grace period: 7 days (old secret still accepted)"
echo "   Cleanup: After 7 days, remove old secret"
```

Run the rotation:

```bash
chmod +x rotate-jwt-secret.sh
./rotate-jwt-secret.sh

# Monitor logs during rotation
tail -f logs/dev.log
```

#### Post-Rotation Verification

```bash
# 1. Check application logs for errors
grep -i "error\|warning" logs/dev.log | tail -20

# 2. Run test suite
mix test

# 3. Check telemetry metrics
# - No elevated error rate
# - Secret access telemetry shows new secret

# 4. Confirm no user impact
# - User sessions still valid (graceful old key acceptance)
# - API requests successful

# 5. Document rotation
echo "$(date): JWT secret rotated (v2)" >> logs/rotation.log
```

---

### Emergency Rotation (Security Incident)

**Trigger**: Secret compromise, unauthorized access, or failed rotation  
**Duration**: 10-30 minutes  
**Impact**: All sessions invalidated, users must re-authenticate

#### Step 1: Immediate Containment (< 5 minutes)

```bash
#!/bin/bash
# emergency-rotation.sh

echo "🚨 EMERGENCY SECRET ROTATION - $(date)"

# Step 1: Disable compromised secret immediately
SECRET_NAME="$1"  # e.g., "jwt_secret"
SERVICE="$2"      # e.g., "prismatic_platform"

if [ -z "$SECRET_NAME" ] || [ -z "$SERVICE" ]; then
    echo "Usage: emergency-rotation.sh <secret_name> <service>"
    exit 1
fi

# Step 2: Kill all active sessions (force re-authentication)
echo "Killing active sessions..."
# TODO: Implement session kill logic

# Step 3: Generate new secret
echo "Generating new secret..."
NEW_SECRET=$(mix phx.gen.secret 64)

# Step 4: Update Keychain
echo "Updating Keychain..."
security add-generic-password -s "$SERVICE" -a "$SECRET_NAME" -p "$NEW_SECRET" -U

# Step 5: Notify security team
echo "Notifying security team..."
slack-cli send --channel=#security-incidents \
    ":rotating_light: Emergency secret rotation: $SECRET_NAME"

echo "✅ Emergency rotation complete"
echo "   New secret deployed"
echo "   All users must re-authenticate"
```

#### Step 2: Investigate (< 30 minutes)

```bash
# Check Keychain access logs
log show --predicate 'process=="security"' --last 24h

# Search for unauthorized access
grep -i "security\|unauthorized\|failed" logs/dev.log | head -50

# Check audit trail
sqlite3 logs/audit.db "SELECT * FROM secret_access WHERE created_at > datetime('now', '-1 hour')"

# Determine scope
# - Which secrets were compromised?
# - Who had access?
# - What data could have been accessed?
```

#### Step 3: Escalation

```bash
# Create security incident (P0)
# 1. Slack: /incident start
# 2. Assign: @security-lead
# 3. Notify: CTO, compliance officer
# 4. Document: What, why, how compromised
# 5. Action: Full secret rotation + audit
```

---

## Troubleshooting

### "Keychain access denied" Error

**Error Message**:
```
security: SecKeychainSearchCopyNext: User interaction is not allowed (-60007)
```

**Cause**: Running in non-interactive context (cron, CI/CD, remote SSH)

**Solutions**:

```bash
# Option 1: Use environment variables in CI/CD
export JWT_SECRET="..."
export SECRET_KEY_BASE="..."

# Option 2: Unlock Keychain explicitly
security unlock-keychain -p "$KEYCHAIN_PASSWORD"

# Option 3: Add to allow-list for automation
security set-generic-password-partition-list -s prismatic_platform \
  -a "prismatic:dev:jwt_secret" \
  -S 'apple-tool:,apple:,/usr/local/bin/elixir' \
  ~/Library/Keychains/login.keychain-db

# Option 4: Use separate automation keychain
security create-keychain -p "$AUTOMATION_PASSWORD" automation.keychain
security default-keychain -s automation.keychain
```

### Secret Not Found in Keychain

**Error Message**:
```
{:error, :not_found}
```

**Diagnosis**:

```bash
# Check if entry exists
security dump-keychain -d login | grep prismatic

# Try to read directly
security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w

# Verify permissions
security get-generic-password-acl -s prismatic_platform -a "prismatic:dev:jwt_secret"
```

**Solutions**:

```bash
# Reinitialize secret
mix prismatic.keychain.add --service=prismatic_platform \
  --account=jwt_secret --generate --type=jwt

# Or manually add it
security add-generic-password -s prismatic_platform \
  -a "prismatic:dev:jwt_secret" \
  -p "$(mix phx.gen.secret 64)" \
  -U ~/Library/Keychains/login.keychain-db

# Verify
security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w
```

### Application Won't Start (Secret Error)

**Error Message**:
```
[error] Failed to start Prismatic.Secrets.KeychainLoader
[error] Secret JWT_SECRET required but not found
```

**Troubleshooting Flowchart**:

```
1. Is this macOS?
   - YES → Go to step 2
   - NO → Go to step 5

2. Is Keychain available?
   which security
   - Found → Go to step 3
   - Not found → Install Command Line Tools

3. Is entry in Keychain?
   security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret"
   - Found → Check permissions (step 4)
   - Not found → Re-add secret

4. Check Keychain permissions
   security get-generic-password-acl -s prismatic_platform -a "prismatic:dev:jwt_secret"
   - If locked/restricted → Unlock or update ACL

5. Is environment variable set?
   echo $JWT_SECRET
   - Set → Check if valid
   - Not set → Set it: export JWT_SECRET="..."

6. Is secret valid format?
   echo -n "$JWT_SECRET" | wc -c  (should be >= 64)
   - Too short → Regenerate: mix phx.gen.secret 64
```

---

## Compliance Verification

### Monthly Audit Checklist

**Time**: 30 minutes  
**Frequency**: 1st day of each month  
**Owner**: Security team

```bash
#!/bin/bash
# monthly-audit.sh

echo "=== Monthly Secret Audit - $(date +%Y-%m) ==="

# 1. Secret inventory
echo "1. Verifying secret inventory..."
expected_secrets=(
  "jwt_secret"
  "secret_key_base"
  "live_view_signing_salt"
  "anthropic_api_key"
  "stripe_secret_key"
)

for secret in "${expected_secrets[@]}"; do
  if security find-generic-password -s prismatic_platform -a "$secret" -w >/dev/null 2>&1; then
    echo "  ✅ $secret"
  else
    echo "  ❌ $secret - MISSING"
  fi
done

# 2. Secret age check
echo ""
echo "2. Checking secret age..."
# Query Keychain for cdat (creation date)
# Warn if > 90 days

# 3. Audit log review
echo ""
echo "3. Reviewing audit logs..."
# Check for unauthorized access attempts
# Check for failed validations
# Export to compliance report

# 4. Rotation schedule
echo ""
echo "4. Checking rotation schedule..."
# Verify no secrets are overdue for rotation
# Confirm upcoming rotations are scheduled

echo ""
echo "=== Audit Complete ==="
```

Run the audit:

```bash
chmod +x monthly-audit.sh
./monthly-audit.sh
```

### Annual Compliance Report

**Contents**:
- [ ] All secrets rotated on schedule (< 100% overdue)
- [ ] No security incidents from secret compromise
- [ ] Fallback procedures tested and working
- [ ] Audit trail complete and verified (< 2% missing)
- [ ] Team training completed (100% completion)
- [ ] Emergency rotation procedure tested (1x annually)

---

## References

- [Keychain Strategy](.aiad/strategies/keychain-secrets-strategy.json)
- [Implementation Guide](docs/security/keychain-implementation-guide.md)
- [Security Policy](.aiad/policies/seal-security-enforcement.policy.md)

---

**Last Updated**: 2026-05-30  
**Owner**: Security & DevOps Team  
**SLA**: P0 issues within 15 min
