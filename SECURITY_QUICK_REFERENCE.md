# Prismatic Platform — Security Quick Reference (1-page)

**Vytištěno**: 2026-05-30  
**Pro**: DevOps, SRE, Release Engineers  

---

## 🔐 Security Posture Summary

| Vrstva | Implementace | Status | Risk |
|--------|-----------|--------|------|
| **Binary** | ASLR, canaries, fortified sources | ✓ READY | Low |
| **Container** | Minimal image, non-root user, health checks | ✓ READY | Low |
| **Runtime** | Systemd hardening, AppArmor, seccomp | ⚠ PARTIAL | Medium |
| **Secrets** | Env vars, no hardcoded secrets, audit logging | ✓ READY | Low |
| **Supply Chain** | Code signing, SBOM, artifact verification | ⚠ PLANNED | Medium |
| **Compliance** | CIS benchmarks, SEAL enforcement, audit trail | ✓ READY | Low |

---

## 🚀 Quick Commands

### Build & Scan
```bash
# Build hardened image
docker build -f Dockerfile -t prismatic:$(date +%Y%m%d) .

# Full security scan
./scripts/security-scanning-suite.sh prismatic:latest full

# Dependency audit
mix deps.audit --format json | jq '.vulnerabilities'

# SEAL compliance check
mix check.doctrines --pillar seal
```

### Deploy & Verify
```bash
# Deploy to staging (blue-green)
./scripts/deploy-hardened-release.sh

# Verify security post-deploy
sudo systemctl status prismatic.service
cat /proc/$(pidof prismatic)/status | grep Cap

# Health check
curl -sf http://localhost:4000/health | jq .version
```

### Monitor
```bash
# View systemd logs
journalctl -u prismatic -f --since "30 minutes ago"

# Check audit logs
sudo ausearch -k prismatic_config | tail -20

# Process info
ps aux | grep prismatic | grep -v grep

# Network connections
ss -tlnp | grep prismatic
```

### Incident Response
```bash
# Rollback to previous version
./scripts/rollback-release.sh v1.4.0

# Emergency hardening check
./scripts/final-security-audit.sh

# Collect logs for investigation
journalctl -u prismatic > incident-$(date +%Y%m%d-%H%M%S).log
```

---

## 📋 Pre-Release Checklist (Must Pass All)

```
BINARY HARDENING
  ☐ ASLR/PIE: checksec --file=/app/bin/prismatic | grep PIE
  ☐ Stack canary: nm /app/bin/prismatic | grep __stack_chk_fail
  ☐ RELRO: readelf -l /app/bin/prismatic | grep GNU_RELRO
  ☐ Stripped: strings /app/bin/prismatic | wc -l < 1000 symbols

CONTAINER SECURITY
  ☐ Non-root: docker inspect image | jq '.Config.User' != "root"
  ☐ Scan clean: trivy image --exit-code 1 image:tag (no CRITICAL)
  ☐ Health check: curl http://container:8080/health
  ☐ No secrets: strings image:tag | grep -i "password\|secret\|key" (empty)

SCANNING CLEAN
  ☐ Trivy: No CRITICAL vulnerabilities
  ☐ Grype: No HIGH vulnerabilities
  ☐ SBOM: Generated (sbom-spdx.json)
  ☐ Deps audit: mix deps.audit (pass)
  ☐ SEAL: mix check.doctrines --pillar seal (pass)
  ☐ Gitleaks: No secrets detected

SYSTEMD HARDENING
  ☐ User: User=prismatic
  ☐ Protect: ProtectSystem=strict ProtectHome=yes
  ☐ Capabilities: RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6
  ☐ Memory: MemoryLimit=2G
  ☐ Restart: Restart=on-failure RestartSec=5s

SIGNING
  ☐ Binary: cosign sign --key cosign.key /app/bin/prismatic
  ☐ Image: cosign sign --key cosign.key image:tag
  ☐ SBOM: cosign attach sbom sbom-spdx.json image:tag
  ☐ Verify: cosign verify image:tag (pass)
```

---

## 🚨 Critical Security Patterns

### ❌ NEVER
```elixir
# DO NOT: SQL injection risk
Repo.query("SELECT * FROM users WHERE id = #{id}")

# DO NOT: Hardcoded secrets
secret = "***REMOVED***"

# DO NOT: Unsafe deserialization
:erlang.binary_to_term(user_input)

# DO NOT: Unvalidated redirects
redirect(conn, to: conn.params["url"])

# DO NOT: System commands with user input
System.cmd("ls #{user_provided_dir}")
```

### ✅ ALWAYS
```elixir
# DO: Parameterized queries
Repo.query("SELECT * FROM users WHERE id = $1", [id])
fragment("id = ?", ^id)

# DO: Secrets from environment
System.get_env("SECRET_KEY") || raise "SECRET_KEY not set"
Application.fetch_env!(:my_app, :secret_key)

# DO: Safe deserialization
:erlang.binary_to_term(input, [:safe])

# DO: Validate redirects
safe_redirect(conn, allowed_paths)

# DO: Explicit arguments
System.cmd("ls", ["-la", validated_dir])
```

---

## 🔑 Secrets Management (MUST READ)

**No secrets in code, Docker image, or environment files:**

```bash
# ❌ WRONG
export DATABASE_URL="postgres://user:pass@host/db"
ENV DATABASE_PASSWORD="secret123"

# ✓ RIGHT
# Load from /etc/prismatic/prismatic.env (chmod 600)
# Or use HashiCorp Vault / AWS Secrets Manager
```

**Secret Rotation Schedule:**
- API Keys: Every 90 days
- Database passwords: Every 90 days
- SECRET_KEY_BASE: Every 6 months or on incident
- RELEASE_COOKIE: When node is decommissioned

---

## 📊 Monitoring & Alerting

**Critical Metrics (Monitor Continuously)**:

```
Memory Usage: < 2GB (alert at 1.8GB)
CPU Usage: < 200% (alert at 180%)
Response Time (p99): < 250ms (alert at 200ms)
Error Rate: < 0.1% (alert at 0.05%)
Connection Pool: < 90% (alert at 85%)
Disk I/O: < 80% (alert at 70%)
```

**Security Events (Alert Immediately)**:
```
✓ AppArmor/SELinux denials
✓ Capability violations
✓ Process privilege escalation attempts
✓ File permission changes in /app
✓ Network binding to unexpected ports
✓ Secrets detected in logs (gitleaks)
✓ Authentication failures (>5 in 1 min)
```

---

## 🔗 Key Files

| File | Purpose |
|------|---------|
| `SECURITY_HARDENING_STRATEGY.md` | Comprehensive 50+ page guide |
| `SECURITY_IMPLEMENTATION_ROADMAP.md` | Phase-by-phase implementation plan |
| `scripts/security-scanning-suite.sh` | Unified scanning interface |
| `.gitlab-ci-security.yml` | CI/CD security pipeline |
| `rel/systemd/prismatic.service` | Hardened systemd unit |
| `rel/systemd/SECURITY_HARDENING.md` | Systemd hardening guide |
| `.aiad/policies/seal-security-enforcement.policy.md` | SEAL security policy |

---

## ☎️ Escalation Contacts

| Scenario | Contact | Urgency |
|----------|---------|---------|
| Security vulnerability found | korczis@gmail.com | P0 (1 hour) |
| Compliance audit | security-team@prismatic.io | P1 (4 hours) |
| Performance degradation | sre@prismatic.io | P2 (8 hours) |
| Non-critical issue | github.com/korczis/prismatic-platform | P3 (next week) |

---

## 📚 References

- **Systemd Security**: https://www.freedesktop.org/software/systemd/man/systemd.exec.html
- **OWASP Top 10**: https://owasp.org/www-project-top-ten/
- **CIS Benchmarks**: https://www.cisecurity.org/
- **Sigstore/Cosign**: https://docs.sigstore.dev/
- **SLSA Framework**: https://slsa.dev/

---

**Last Updated**: 2026-05-30  
**Valid Until**: 2026-08-30 (quarterly review required)  
**Printed by**: Security Engineering
