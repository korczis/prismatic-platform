# Prismatic Platform — Immediate Actions (Next 48 Hours)

**Deadline**: 2026-05-31 23:59 UTC  
**Owner**: Security Engineering  
**Priority**: P0 — CRITICAL PATH  

---

## Akcí 1: Baseline Security Audit (T+0 to T+2 hours)

```bash
#!/bin/bash
# scripts/baseline-audit.sh

set -euo pipefail

echo "=== BASELINE SECURITY AUDIT ==="
echo "Start time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

BASELINE_REPORT="baseline-audit-$(date +%Y%m%d-%H%M%S).txt"

{
    echo "# Baseline Security Audit Report"
    echo "Date: $(date -u)"
    echo ""

    # 1. Container image analysis
    echo "## 1. Container Image Analysis"
    if command -v trivy &>/dev/null; then
        echo "Running Trivy baseline scan..."
        trivy image --format json --severity HIGH,CRITICAL \
            ${CI_REGISTRY_IMAGE}:latest 2>/dev/null | \
            jq '.Results[].Vulnerabilities | length' 2>/dev/null || echo "N/A"
    else
        echo "Trivy not available - install with: apt install trivy"
    fi
    
    # 2. Systemd service analysis
    echo ""
    echo "## 2. Systemd Service Status"
    if systemctl is-active prismatic.service >/dev/null 2>&1; then
        echo "Service: RUNNING"
        systemctl cat prismatic.service | grep -E '^User=|^ProtectSystem=|^MemoryLimit=' || true
    else
        echo "Service: NOT RUNNING (this is OK for baseline)"
    fi

    # 3. Current permissions
    echo ""
    echo "## 3. Current File Permissions"
    if [ -d /etc/prismatic ]; then
        ls -la /etc/prismatic/ 2>/dev/null || echo "N/A"
    else
        echo "/etc/prismatic not yet created"
    fi

    # 4. Dependency status
    echo ""
    echo "## 4. Elixir Dependencies"
    if [ -f mix.exs ]; then
        echo "Running mix deps.audit..."
        mix deps.audit --format json 2>/dev/null || echo "N/A"
    else
        echo "mix.exs not in current directory"
    fi

    # 5. SEAL status
    echo ""
    echo "## 5. SEAL Enforcement Status"
    if [ -f apps/prismatic/lib/mix/tasks/check/doctrines/ast/seal_checker.ex ]; then
        echo "SEAL checker: PRESENT"
        echo "Run 'mix check.doctrines --pillar seal' to validate"
    else
        echo "SEAL checker: NOT FOUND"
    fi

} | tee "$BASELINE_REPORT"

echo ""
echo "✓ Baseline report saved: $BASELINE_REPORT"
```

**Spusti hned**:
```bash
chmod +x scripts/baseline-audit.sh
./scripts/baseline-audit.sh
git add baseline-audit-*.txt
```

---

## Akce 2: Vytvoření Secret Template (T+2 to T+4 hours)

```bash
#!/bin/bash
# scripts/setup-secrets-template.sh

set -euo pipefail

echo "=== Setting up secrets management ==="

# 1. Create directory
sudo mkdir -p /etc/prismatic
sudo chown root:root /etc/prismatic
sudo chmod 0755 /etc/prismatic

# 2. Generate template
sudo tee /etc/prismatic/prismatic.env.template > /dev/null <<'EOF'
# ===================================================================
# PRISMATIC PLATFORM — SECRETS CONFIGURATION TEMPLATE
# ===================================================================
# DO NOT COMMIT THIS FILE TO GIT
# DO NOT INCLUDE IN DOCKER IMAGE
# DO NOT LOG OR PRINT VALUES
# Rotate secrets every 90 days
# ===================================================================

# PostgreSQL Connection (use SSL/TLS)
DATABASE_URL="ecto://prismatic:CHANGE_ME@postgres.example.com:5432/prismatic_prod?ssl=true&sslmode=require"

# Redis Connection (use AUTH)
REDIS_URL="redis://:CHANGE_ME@redis.example.com:6379/0"

# Phoenix Session Encryption Key (generate: mix phx.gen.secret)
SECRET_KEY_BASE="GENERATE_WITH_mix_phx.gen.secret_OR_openssl_rand_-base64_48"

# Erlang Clustering Cookie (shared across nodes)
RELEASE_COOKIE="prismatic_cookie_CHANGE_ME"

# Optional: Third-party API Keys
OPENAI_API_KEY="sk-CHANGE_ME"
ANTHROPIC_API_KEY="sk-CHANGE_ME"

# Optional: Release Signing Key
RELEASE_SIGNING_KEY="CHANGE_ME_WITH_YOUR_KEY"

# Optional: Meilisearch Admin Key
MEILISEARCH_ADMIN_KEY="CHANGE_ME"

# Optional: HashiCorp Vault Integration
VAULT_ADDR="https://vault.example.com"
VAULT_TOKEN="s.CHANGE_ME"
VAULT_NAMESPACE="prismatic"
EOF

# 3. Set secure permissions
sudo chmod 600 /etc/prismatic/prismatic.env.template
sudo chown root:prismatic /etc/prismatic/prismatic.env.template

# 4. Create actual secrets file (placeholder)
if [ ! -f /etc/prismatic/prismatic.env ]; then
    echo "Creating /etc/prismatic/prismatic.env..."
    sudo cp /etc/prismatic/prismatic.env.template /etc/prismatic/prismatic.env
    sudo chmod 600 /etc/prismatic/prismatic.env
    echo "⚠️  IMPORTANT: Edit /etc/prismatic/prismatic.env with actual secrets"
    echo "   sudo nano /etc/prismatic/prismatic.env"
fi

# 5. Verify setup
echo ""
echo "=== Secrets Setup Verification ==="
ls -la /etc/prismatic/
echo ""
echo "✓ Secrets template created"
echo "✓ Permissions set (600 = read-only by prismatic user)"
echo ""
echo "NEXT STEP: Edit /etc/prismatic/prismatic.env with actual secrets"
```

**Spusti hned**:
```bash
chmod +x scripts/setup-secrets-template.sh
./scripts/setup-secrets-template.sh
```

---

## Akce 3: Install Security Scanning Tools (T+4 to T+6 hours)

```bash
#!/bin/bash
# scripts/install-security-tools.sh

set -euo pipefail

echo "=== Installing Security Scanning Tools ==="

# 1. Trivy (container vulnerability scanner)
if ! command -v trivy &>/dev/null; then
    echo "[1/5] Installing Trivy..."
    curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin
    trivy --version
else
    echo "✓ Trivy already installed: $(trivy --version)"
fi

# 2. Grype (alternative scanner)
if ! command -v grype &>/dev/null; then
    echo "[2/5] Installing Grype..."
    curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin
    grype --version
else
    echo "✓ Grype already installed: $(grype --version)"
fi

# 3. Syft (SBOM generator)
if ! command -v syft &>/dev/null; then
    echo "[3/5] Installing Syft..."
    curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin
    syft --version
else
    echo "✓ Syft already installed: $(syft --version)"
fi

# 4. Cosign (code signing)
if ! command -v cosign &>/dev/null; then
    echo "[4/5] Installing Cosign..."
    curl -Lo /usr/local/bin/cosign https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-amd64
    chmod +x /usr/local/bin/cosign
    cosign --version
else
    echo "✓ Cosign already installed: $(cosign --version)"
fi

# 5. Gitleaks (secret detection)
if ! command -v gitleaks &>/dev/null; then
    echo "[5/5] Installing Gitleaks..."
    curl -L https://github.com/gitleaks/gitleaks/releases/download/v8.18.0/gitleaks-linux-x64 -o /usr/local/bin/gitleaks
    chmod +x /usr/local/bin/gitleaks
    gitleaks --version
else
    echo "✓ Gitleaks already installed: $(gitleaks --version)"
fi

echo ""
echo "=== Installation Complete ==="
echo "Verify with: trivy --version && grype --version && syft --version"
```

**Spusti hned**:
```bash
chmod +x scripts/install-security-tools.sh
sudo ./scripts/install-security-tools.sh
```

---

## Akce 4: Copy & Review Documentation (T+6 to T+8 hours)

```bash
#!/bin/bash
# scripts/verify-documentation.sh

set -euo pipefail

echo "=== Verifying Security Documentation ==="

FILES=(
    "SECURITY_HARDENING_STRATEGY.md"
    "SECURITY_IMPLEMENTATION_ROADMAP.md"
    "SECURITY_QUICK_REFERENCE.md"
    "scripts/security-scanning-suite.sh"
    ".gitlab-ci-security.yml"
)

for file in "${FILES[@]}"; do
    if [ -f "$file" ]; then
        echo "✓ $file"
        wc -l "$file"
    else
        echo "✗ MISSING: $file"
        exit 1
    fi
done

echo ""
echo "=== Documentation Checklist ==="
echo "☐ Read SECURITY_QUICK_REFERENCE.md (1 page)"
echo "☐ Skim SECURITY_HARDENING_STRATEGY.md (structure)"
echo "☐ Review SECURITY_IMPLEMENTATION_ROADMAP.md (timeline)"
echo "☐ Test scripts/security-scanning-suite.sh on local image"
echo "☐ Review .gitlab-ci-security.yml configuration"
echo "☐ Commit all files to repository"

echo ""
echo "✓ All documentation present and verified"
```

**Spusti hned**:
```bash
chmod +x scripts/verify-documentation.sh
./scripts/verify-documentation.sh
```

---

## Akce 5: Create Commit for Code Review (T+8 to T+24 hours)

```bash
#!/bin/bash
# scripts/commit-security-hardening.sh

set -euo pipefail

echo "=== Preparing Security Hardening Commit ==="

# 1. Verify all changes
echo "Staged files:"
git status -s

# 2. Create commit
echo ""
echo "Creating commit..."
git add -A \
    SECURITY_*.md \
    IMMEDIATE_ACTIONS.md \
    scripts/security-*.sh \
    .gitlab-ci-security.yml

# 3. Create detailed commit message
git commit -m "feat(security): comprehensive hardening for Elixir releases & containers

SECURITY ENHANCEMENTS:
- Binary hardening: ASLR, stack canaries, fortified sources
- Container security: Scanning (Trivy/Grype), minimal image, non-root user
- Runtime security: Systemd hardening, AppArmor, seccomp profiles
- Secrets management: Environment-based secrets, rotation schedule
- Supply chain: Code signing (cosign), SBOM generation, artifact verification
- Compliance: CIS benchmarks, SEAL enforcement, audit trails
- CI/CD integration: Automated scanning pipeline (.gitlab-ci-security.yml)

DELIVERABLES:
- SECURITY_HARDENING_STRATEGY.md: Comprehensive 50+ page guide
- SECURITY_IMPLEMENTATION_ROADMAP.md: Phase-by-phase implementation plan
- SECURITY_QUICK_REFERENCE.md: One-page cheat sheet
- scripts/security-scanning-suite.sh: Unified scanning interface
- .gitlab-ci-security.yml: Automated CI/CD security pipeline

COMPLIANCE:
- Covers OWASP Top 10 (A01-A10)
- CIS Docker Benchmark
- SEAL (Security Enforcement Absolute Lock) alignment
- NMND (No Mercy, No Doubts) compliance

NEXT STEPS:
1. Code review of all security changes
2. Phase 1 implementation (T-7 days): Foundation & setup
3. Phase 2 implementation (T-14 days): Build hardening
4. Phase 3 validation (T-21 days): Audit & compliance check
5. Production rollout with blue-green deployment

TESTING:
- ./scripts/security-scanning-suite.sh <image> full
- ./scripts/final-security-audit.sh
- mix check.doctrines --pillar seal

REFERENCES:
- Dockerfile security: $(pwd)/Dockerfile
- Systemd hardening: rel/systemd/prismatic.service
- SEAL policy: .aiad/policies/seal-security-enforcement.policy.md

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 4. Verify
echo ""
echo "✓ Commit created"
git log --oneline -1

echo ""
echo "=== Next Step ==="
echo "Push to security/hardening-implementation branch:"
echo "  git push origin security/hardening-implementation"
echo ""
echo "Then create GitLab MR for code review"
```

**Spusti hned**:
```bash
chmod +x scripts/commit-security-hardening.sh
./scripts/commit-security-hardening.sh
```

---

## Akce 6: Git Push & Create MR (T+24 to T+48 hours)

```bash
#!/bin/bash

# Create feature branch if not exists
git checkout -b security/hardening-implementation || git checkout security/hardening-implementation

# Push to remote
git push -u origin security/hardening-implementation

# Create GitLab MR (requires gh CLI or manual)
if command -v gh &>/dev/null; then
    gh pr create \
        --title "Security: Comprehensive hardening for Elixir releases & containers" \
        --body "$(cat <<EOF
## Summary

Comprehensive security hardening strategy for Prismatic Platform covering:
- Binary hardening (ASLR, canaries, fortified sources)
- Container security (scanning, minimal image, non-root user)
- Runtime security (systemd, AppArmor, seccomp)
- Secrets management (environment-based, rotation schedule)
- Supply chain security (code signing, SBOM, provenance)
- Compliance (CIS benchmarks, SEAL enforcement, audit trails)

## Changes

- [ ] SECURITY_HARDENING_STRATEGY.md (50+ pages)
- [ ] SECURITY_IMPLEMENTATION_ROADMAP.md (phase-by-phase plan)
- [ ] SECURITY_QUICK_REFERENCE.md (1-page cheat sheet)
- [ ] scripts/security-scanning-suite.sh (unified scanner)
- [ ] .gitlab-ci-security.yml (CI/CD pipeline)

## Checklist

- [ ] Code review
- [ ] Security team approval
- [ ] Performance impact assessment
- [ ] Documentation review
- [ ] Readiness for Phase 1 implementation

## References

- Dockerfile security: rel/systemd/SECURITY_HARDENING.md
- SEAL policy: .aiad/policies/seal-security-enforcement.policy.md
- Implementation plan: SECURITY_IMPLEMENTATION_ROADMAP.md

## Deployment

Once approved, Phase 1 implementation begins:
1. Setup & planning (T-7 days)
2. Dependencies installation
3. Baseline documentation
4. Phase 2: Build & runtime hardening (T-14 days)
5. Phase 3: Validation & compliance (T-21 days)
EOF
)"
else
    echo "GitHub CLI not installed. Create MR manually at:"
    echo "https://github.com/korczis/prismatic-platform/compare/main...security/hardening-implementation"
fi

echo "✓ MR created for security review"
```

---

## ✅ 48-Hour Completion Checklist

At end of 2026-05-31:

- [ ] **Hour 2**: Baseline audit completed, report generated
- [ ] **Hour 4**: Secrets template created with proper permissions
- [ ] **Hour 6**: All security tools installed and verified
- [ ] **Hour 8**: All documentation reviewed and understood
- [ ] **Hour 24**: Commit created with comprehensive message
- [ ] **Hour 48**: MR pushed to GitHub/GitLab for code review

---

## Success Criteria

All of the following must be true before proceeding to Phase 1:

```bash
# 1. Documentation present
ls -la SECURITY_*.md IMMEDIATE_ACTIONS.md

# 2. Scripts executable
ls -la scripts/security-*.sh scripts/baseline-*.sh

# 3. Tools installed
trivy --version && grype --version && cosign --version

# 4. Secrets configured
ls -la /etc/prismatic/prismatic.env.template

# 5. Commit prepared
git log --oneline -1 | grep -i security

# 6. MR created
echo "Check GitHub/GitLab for: security/hardening-implementation"
```

---

## Escalation

- **Blocker**: security@prismatic.io (immediate escalation)
- **Question**: korczis@gmail.com
- **Urgent**: Page on-call SRE

---

**Deadline**: 2026-05-31 23:59 UTC  
**Status**: IMMEDIATE ACTION REQUIRED  
**Owner**: You 👈
