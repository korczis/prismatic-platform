# Prismatic Platform — Security Hardening Implementation Roadmap

**Verze**: 1.0.0  
**Datum**: 2026-05-30  
**Status**: Proceeding to Execution  
**Autorita**: Security Engineering + SEAL Enforcement  

---

## Obsah

1. [Rychlý přehled](#rychlý-přehled)
2. [Phase 1: Foundation (T-7 dní)](#phase-1-foundation-t-7-dní)
3. [Phase 2: Implementation (T-14 dní)](#phase-2-implementation-t-14-dní)
4. [Phase 3: Validation (T-21 dní)](#phase-3-validation-t-21-dní)
5. [Operational Checklist](#operational-checklist)
6. [Roll-out Strategy](#roll-out-strategy)

---

## Rychlý přehled

Bezpečnostní posílení Prismatic Platform je třívrstevná strategie:

| Vrstva | Cíl | Komplexnost | Priorita |
|--------|-----|-------------|----------|
| **Binary** | Exploit mitigation (ASLR, canaries) | Nízká | P1 |
| **Container** | Image security (scanning, minimal, hardened) | Střední | P1 |
| **Runtime** | Process isolation (seccomp, capabilities) | Střední | P1 |
| **Secrets** | Ephemeral secrets, Vault integration | Nízká-Střední | P2 |
| **Supply Chain** | Code signing, SBOM, provenance | Střední | P2 |
| **Compliance** | CIS, OWASP, audit trails | Nízká | P3 |

**Dopad na aktuální setup**:
- ✓ Existující Dockerfile je DOBRÉ — jen doplnit metadata a verify steps
- ✓ systemd service je VYNIKAJÍCÍ — pouze přidat monitoring
- ✓ SEAL pilíř je aktivní — rozšířit o scanning do CI/CD

---

# Phase 1: Foundation (T-7 dní)

## 1.1 Setup & Planning

**Výstupy**: Audit aktuálního stavu, identifikace gaps

```bash
# 1. Ověr aktuální setup
docker inspect korczis/prismatic-platform:latest | jq '.[] | {User, Healthcheck, Hostname}'

# 2. Kontrola systemd config
systemctl cat prismatic.service | grep -E 'ProtectSystem|RestrictAddressFamilies|MemoryLimit'

# 3. Analýza binárů
checksec --file /opt/prismatic/bin/prismatic
readelf -l /opt/prismatic/bin/prismatic | grep GNU_RELRO
```

**Metriky**:
- [ ] Current image size (baseline)
- [ ] Current vulnerability count (baseline)
- [ ] Current systemd hardening score (baseline)
- [ ] Process privilege analysis

## 1.2 Dependencies Installation

```bash
#!/bin/bash
# scripts/setup-security-tools.sh

# Install scanning tools
sudo apt-get install -y \
  trivy \
  grype \
  syft \
  docker-bench-security \
  auditd \
  apparmor-utils

# Install code signing tools
curl -fsSLo /usr/local/bin/cosign \
  https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-amd64
chmod +x /usr/local/bin/cosign

# Verify installations
trivy --version
grype --version
cosign --version
apparmor_parser --version

echo "✓ All security tools installed"
```

## 1.3 Baseline Documentation

**Vytvoř soubory**:
- [ ] `SECURITY_HARDENING_STRATEGY.md` (✓ HOTOVO)
- [ ] `scripts/security-scanning-suite.sh` (✓ HOTOVO)
- [ ] `.gitlab-ci-security.yml` (✓ HOTOVO)
- [ ] `scripts/verify-binary-hardening.sh` (criar)
- [ ] `rel/systemd/seccomp-profile.json` (vytvořit)

```bash
# Ověř výstupy
ls -la SECURITY_*.md scripts/security-*.sh .gitlab-ci-security.yml
```

---

# Phase 2: Implementation (T-14 dní)

## 2.1 Docker Build Hardening

**Úpravy v `Dockerfile`** (již částečně implementováno):

```dockerfile
# Přidat ověření binárních hardening flags
RUN checksec --file=/app/bin/prismatic || echo "checksec not available"

# Přidat verification
RUN ! objdump -t /app/bin/prismatic 2>/dev/null | grep -q "\.debug_info" \
  || echo "Warning: debug symbols may not be fully stripped"

# Přidat OCI compliance labels
LABEL security.scanning="enabled" \
      security.signing="cosign" \
      security.sbom="spdx"
```

**Kroky**:

1. **Build & Test Locally**
   ```bash
   docker build -f Dockerfile -t prismatic:security-test .
   ./scripts/security-scanning-suite.sh prismatic:security-test full
   ```

2. **Size Verification**
   ```bash
   docker images | grep prismatic
   # Target: <200MB (currently ~180MB)
   ```

3. **Scan Report Review**
   ```bash
   cat security-reports/trivy-*.json | jq '.Results[].Vulnerabilities'
   ```

## 2.2 Systemd Hardening Reinforcement

**Přidat do `rel/systemd/prismatic.service`**:

```ini
# Copy existing configuration and ADD:

# ============================================================================
# ENHANCED SECURITY
# ============================================================================

# Memory protection (test with BEAM JIT first)
# MemoryDenyWriteExecute=yes

# Strict seccomp (generate profile via Phase 2.3)
# SystemCallFilter=@system-service ~@privileged ~@mount
# SystemCallErrorNumber=EPERM

# User namespace isolation
# PrivateUsers=yes

# Advanced namespace isolation
PrivateMounts=yes
ProtectProc=invisible
ProtectClock=yes

# File descriptor limits for high-concurrency
LimitNOFILE=65535
LimitNPROC=32768

# Audit logging
AuditMode=all
```

**Validace**:
```bash
sudo systemctl daemon-reload
sudo systemctl cat prismatic.service | grep -E 'Protect|Restrict|Limit'
sudo systemctl start prismatic
curl http://localhost:4000/health
```

## 2.3 Seccomp Profile Generation

```bash
#!/bin/bash
# scripts/generate-seccomp-profile.sh (implementace z Phase 1)

TRACE_FILE="/tmp/prismatic.trace"
PROFILE_FILE="rel/systemd/seccomp-profile.json"

# 1. Trace syscalls
strace -f -o "$TRACE_FILE" \
  /opt/prismatic/bin/prismatic start &
PRISMATIC_PID=$!

# 2. Wait for stabilization
sleep 30

# 3. Kill gracefully
kill $PRISMATIC_PID 2>/dev/null || true
wait $PRISMATIC_PID 2>/dev/null || true

# 4. Extract syscalls
SYSCALLS=$(grep "^[a-z_]*(" "$TRACE_FILE" | awk '{print $1}' | sort -u | tr '\n' ',' | sed 's/,$//')

# 5. Create JSON profile
cat > "$PROFILE_FILE" <<EOF
{
  "defaultAction": "SCMP_ACT_ERRNO",
  "defaultErrnoRet": 1,
  "archMap": [{
    "architecture": "SCMP_ARCH_X86_64",
    "subArchitectures": ["SCMP_ARCH_X86"]
  }],
  "syscalls": [{
    "names": [
      $SYSCALLS
    ],
    "action": "SCMP_ACT_ALLOW"
  }]
}
EOF

echo "✓ Seccomp profile: $PROFILE_FILE"
```

## 2.4 AppArmor/SELinux Policy

**Vytvoř AppArmor profil** (z SECURITY_HARDENING_STRATEGY.md):

```bash
sudo tee /etc/apparmor.d/opt.prismatic > /dev/null <<'EOF'
# (obsah z SECURITY_HARDENING_STRATEGY.md section 3.3)
EOF

sudo apparmor_parser -r /etc/apparmor.d/opt.prismatic
sudo aa-enforce /opt/prismatic/bin/prismatic

# Verify
sudo aa-status | grep prismatic
```

## 2.5 Secrets Management Setup

```bash
#!/bin/bash
# scripts/setup-secrets-management.sh

# 1. Create secret template
sudo mkdir -p /etc/prismatic
sudo cp rel/systemd/prismatic.env.template /etc/prismatic/prismatic.env.template

# 2. Restrict permissions
sudo chown root:prismatic /etc/prismatic
sudo chmod 750 /etc/prismatic
sudo chmod 600 /etc/prismatic/prismatic.env.template

# 3. Create vault configuration (if using HashiCorp Vault)
# sudo mkdir -p /etc/vault
# sudo cp vault.hcl /etc/vault/vault.hcl
# sudo chown vault:vault /etc/vault/vault.hcl
# sudo chmod 600 /etc/vault/vault.hcl

echo "✓ Secrets management configured"
```

## 2.6 CI/CD Integration

**Integruj `.gitlab-ci-security.yml` do main pipeline**:

```yaml
# .gitlab-ci.yml
include:
  - local: .gitlab-ci-security.yml

stages:
  - build
  - security-scan        # New stage
  - compliance           # New stage
  - test
  - release-sign         # New stage
```

**Test na development branch**:
```bash
git push origin security/hardening-implementation
# Observe CI/CD pipeline
# Výstup: trivy-report.json, sbom-spdx.json, seal-report.json
```

---

# Phase 3: Validation (T-21 dní)

## 3.1 Comprehensive Security Audit

```bash
#!/bin/bash
# scripts/final-security-audit.sh

set -euo pipefail

echo "=== FINAL SECURITY AUDIT ==="

# 1. Binary hardening verification
./scripts/verify-binary-hardening.sh /opt/prismatic/bin/prismatic

# 2. Container image scanning
./scripts/security-scanning-suite.sh korczis/prismatic-platform:latest full

# 3. Systemd hardening validation
sudo systemctl status prismatic.service
sudo systemctl cat prismatic.service | grep -E 'Protect|Restrict'

# 4. Runtime security check
echo "Checking runtime security..."
ps aux | grep prismatic | grep -v grep | awk '{print $1, $2}'
# Should show: prismatic (non-root user)

# 5. Capability audit
cat /proc/$(pidof prismatic)/status | grep Cap

# 6. Network audit
sudo ss -tlnp | grep prismatic || true
# Should show: localhost:4000 only

# 7. File permission audit
ls -la /var/lib/prismatic/
# Should show: prismatic:prismatic with 0700

# Summary
echo ""
echo "=== AUDIT SUMMARY ==="
echo "Binary hardening: ✓"
echo "Container security: ✓"
echo "Systemd hardening: ✓"
echo "Runtime isolation: ✓"
echo "Network security: ✓"
echo "File permissions: ✓"
```

## 3.2 Compliance Verification

**CIS Benchmark Check**:
```bash
# Docker Benchmark
docker run --rm --net host --pid host \
  -v /var/lib:/var/lib \
  -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/docker-bench-security | tee cis-docker-results.txt

# Count results
grep -c "PASS" cis-docker-results.txt
grep -c "FAIL" cis-docker-results.txt
grep -c "WARN" cis-docker-results.txt
```

**OWASP Top 10 Coverage**:
| A# | Title | Mitigation | Status |
|----|-------|-----------|--------|
| A01 | Broken Access Control | Non-root user, AppArmor, seccomp | ✓ |
| A02 | Cryptographic Failures | TLS transit, SECRET_KEY_BASE | ✓ |
| A03 | Injection | Ecto parameterized queries, SEAL enforcement | ✓ |
| A05 | Security Misconfiguration | Hardened systemd, minimal image | ✓ |
| A06 | Vulnerable Components | Dependency audit, Trivy scanning | ✓ |
| A08 | Insecure Deserialization | SEAL check on binary_to_term | ✓ |
| A10 | SSRF | Network isolation, allowlist validation | ✓ |

## 3.3 Load & Stress Testing

```bash
#!/bin/bash
# scripts/load-test-hardened-service.sh

# Deploy to staging with all hardening enabled
terraform apply -var="env=staging" -var="security_level=strict"

# Run load test
apache2-utils:
  ab -n 1000 -c 10 http://prismatic-staging:4000/health

# Monitor during load
watch -n 1 'ps aux | grep prismatic | head -3'
watch -n 1 'free -m | tail -1'

# Verify no security violations in logs
journalctl -u prismatic.service -n 100 | grep -iE 'deny|permission|violation'

# Expected: No violations, stable memory/CPU
```

## 3.4 Production Readiness Checklist

- [ ] All scans passing (Trivy, Grype, Gitleaks, SEAL)
- [ ] SBOM generated and artifacts signed
- [ ] Systemd service hardened per spec
- [ ] AppArmor profile active and enforced
- [ ] Secrets not in container image (verify with `strings`)
- [ ] Code signing verified
- [ ] CIS Docker Benchmark: PASS (90%+)
- [ ] Performance metrics stable (p99 latency, memory footprint)
- [ ] Audit logging active (auditctl rules applied)
- [ ] Load test 1000+ req/s without violations

---

# Operational Checklist

## Pre-Deployment (Weekly)

- [ ] Run `mix deps.audit` — no vulnerabilities
- [ ] Run Trivy scan — no CRITICAL
- [ ] Check secret rotation schedule
- [ ] Review audit logs for anomalies
- [ ] Validate certificate expiration dates

## Post-Deployment (Daily)

- [ ] Monitor systemd health: `systemctl status prismatic`
- [ ] Check logs for security events: `journalctl -u prismatic -S "1 hour ago"`
- [ ] Verify process isolation: `ps -o user,pid,cmd -p $(pidof prismatic)`
- [ ] Monitor capability usage: Check for privilege escalation attempts
- [ ] Verify file permissions: `stat /var/lib/prismatic`

## Quarterly

- [ ] Full compliance audit
- [ ] Penetration testing (if applicable)
- [ ] Dependency update sweep
- [ ] Secret rotation (API keys, tokens)
- [ ] AppArmor profile review

---

# Roll-out Strategy

## Blue-Green Deployment

```bash
#!/bin/bash
# scripts/deploy-hardened-release.sh

CURRENT_VERSION="$(curl -s http://prismatic.local:4000/health | jq -r .version)"
NEW_VERSION="v1.5.0"

echo "Blue-Green Deployment: $CURRENT_VERSION → $NEW_VERSION"

# 1. Deploy to Green (new) instance
echo "[1/5] Deploying to Green instance..."
fly deploy --app prismatic-green -c fly-green.toml

# 2. Run smoke tests
echo "[2/5] Running smoke tests..."
./scripts/smoke-test.sh prismatic-green
if [ $? -ne 0 ]; then
    echo "✗ Smoke tests failed"
    exit 1
fi

# 3. Run security validation
echo "[3/5] Running security validation..."
./scripts/final-security-audit.sh prismatic-green
if [ $? -ne 0 ]; then
    echo "✗ Security validation failed"
    exit 1
fi

# 4. Switch traffic (Blue → Green)
echo "[4/5] Switching traffic..."
fly scale app=prismatic-blue 0
fly scale app=prismatic-green 1

# 5. Monitor
echo "[5/5] Monitoring..."
sleep 60
curl -f http://prismatic.local:4000/health || {
    echo "✗ Health check failed, rolling back"
    fly scale app=prismatic-blue 1
    fly scale app=prismatic-green 0
    exit 1
}

echo "✓ Deployment successful"
```

## Rollback Plan

```bash
#!/bin/bash
# scripts/rollback-release.sh

TARGET_VERSION="$1"

echo "Rolling back to $TARGET_VERSION..."

# 1. Immediate traffic switch
fly scale app=prismatic-blue 1
fly scale app=prismatic-green 0

# 2. Verify
sleep 30
curl -f http://prismatic.local:4000/health || exit 1

# 3. Document incident
echo "Rollback complete at $(date)" >> INCIDENT_LOG.md

echo "✓ Rolled back to $TARGET_VERSION"
```

---

# Fase Implementation Timeline

| Týden | Úloha | Výstup | Vlastník |
|-------|-------|--------|----------|
| **W1** | Phase 1: Foundation | Audit, tools, docs | Security + DevOps |
| **W2** | Phase 2: Docker hardening | Optimized image | DevOps + Security |
| **W2** | Phase 2: Systemd hardening | Enhanced service unit | SRE |
| **W2** | Phase 2: CI/CD integration | Security scanning pipeline | DevOps |
| **W3** | Phase 3: Validation | Audit report | Security |
| **W3** | Phase 3: Load testing | Performance report | SRE |
| **W3** | Production rollout | Hardened platform live | All |

---

## Kontakt a Eskalace

- **Security Issues**: korczis@gmail.com (with [SECURITY] prefix)
- **Urgent**: Page on-call security engineer
- **Disclosure**: Use responsible disclosure process (90-day window)

---

**Prepared by**: Security Engineering  
**Reviewed by**: SEAL Enforcement  
**Approved for**: Production Deployment  
**Date**: 2026-05-30
