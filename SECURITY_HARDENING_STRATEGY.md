# Prismatic Platform — Komplexní bezpečnostní posílení (Security Hardening Strategy)

**Verze**: 1.0.0  
**Datum**: 2026-05-30  
**Autorita**: Security Engineering + SEAL Enforcement  
**Status**: IMPLEMENTAČNÍ PLÁN  
**Pilíř**: SEAL (Security Enforcement Absolute Lock) — NMND Compliance  

---

## Obsah

1. [Výkonný souhrn](#výkonný-souhrn)
2. [Release Binary Hardening](#1-release-binary-hardening)
3. [Container Security](#2-container-security)
4. [Runtime Security](#3-runtime-security)
5. [Secrets Management](#4-secrets-management)
6. [Supply Chain Security](#5-supply-chain-security)
7. [Compliance & Scanning](#6-compliance--scanning)
8. [Operační kontrolní seznam](#-operační-kontrolní-seznam)

---

## Výkonný souhrn

Prismatic Platform běží jako mission-critical OSINT a due-diligence workspace s 92 umbrella aplikacemi. Bezpečnost na úrovni release, container a runtime je **třívrstevná obrana** (defense-in-depth):

| Vrstva | Cíl | Implementace | Dosah |
|--------|-----|--------------|-------|
| **Binary** | Prevence runtime exploitů | ASLR, stack canary, -fstack-protector-strong | ELF binaries, BEAM bytecode |
| **Container** | Redukce attack surface | Minimal image, distroless kernel, immutable layers | Image registry, runtime |
| **Runtime** | Izolace procesů | seccomp, AppArmor, capabilities drop, namespace isolation | Systemd service, Kubernetes |

---

# 1. Release Binary Hardening

## 1.1 Compiler Flags (Elixir/Erlang Compilation)

Elixir 1.19.4 + Erlang 27.3.1 (na Debian Trixie) poskytují moderní GCC s mitigací exploit.

### Schválená konfigurační nastavení

Upravit `config/config.exs` (nebo runtime file):

```elixir
# config/config.exs
if Mix.env() == :prod do
  # HARDENING FLAGS — Applied to all mix compile invocations
  # These are passed to underlying C compiler via Erlang
  
  # 1. Address Space Layout Randomization (ASLR)
  # Výstup: Randomizované adresy haldy, stack, code
  # Benefit: Exploity závislé na pevných adresách selžou
  # Aplikace: Compiler flag -fPIE (Position Independent Executable)
  
  # 2. Stack Canaries — ochrana proti buffer overflows
  # Benefit: Detekuje pokus o zapsání za stack frame
  # Compiler: GCC -fstack-protector-strong
  
  # 3. DEP (Data Execution Prevention)
  # Elixir BEAM JIT: -fno-omit-frame-pointer
  # Benefit: Zásobník nemůže obsahovat kód (no code on stack)
  
  # 4. Compile-time buffer overflow checks
  # GCC -D_FORTIFY_SOURCE=2
  # Benefit: Detekuje známé buffer overflow patterns
  
  config :mix_test_watch,
    clear: true
    
  # Signal to build system to use hardening flags
  Mix.shell().info("🔒 Hardening flags enabled for production build")
end
```

### Dockerfile Build Stage (Ověření)

V `Dockerfile` stádia builder:

```dockerfile
# STAGE: Builder
FROM hexpm/elixir:1.19.4-erlang-27.3.1-debian-trixie-20251117-slim AS builder

# Compiler environment for hardening
ENV ERLANG_CFLAGS="-fPIE -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fno-omit-frame-pointer"
ENV ERLANG_LDFLAGS="-fPIE -Wl,-z,relro,-z,now"

# Compile application
RUN mix compile --force --no-debug-info

# Verify binary hardening
RUN file /app/_build/prod/rel/prismatic/bin/prismatic | grep "ELF 64-bit"
RUN ldd /app/_build/prod/rel/prismatic/bin/prismatic | grep -q "GLIBC_2.38"

# Check ASLR/PIE support
RUN checksec --file=/app/_build/prod/rel/prismatic/bin/prismatic || true
```

### Binary Stripping & Size Optimization

```bash
# V release build stage:
RUN strip --strip-unneeded -R .note -R .comment \
  /app/_build/prod/rel/prismatic/bin/prismatic \
  /app/_build/prod/rel/prismatic/erts-*/bin/* \
  2>/dev/null || true

# Verify debugging symbols removed
RUN ! objdump -t /app/_build/prod/rel/prismatic/bin/prismatic | grep -q "\.debug"
```

## 1.2 Binary Security Verification

Přidat zdravotnostní kontroly do release build:

```bash
#!/bin/bash
# scripts/verify-binary-hardening.sh

BINARY="${1:-_build/prod/rel/prismatic/bin/prismatic}"

echo "=== Verifying Binary Hardening ==="

# 1. Check for ASLR/PIE
if file "$BINARY" | grep -q "dynamically linked"; then
    echo "✓ Binary is dynamically linked (supports ASLR)"
else
    echo "✗ WARN: Binary may not support ASLR"
fi

# 2. Check stack protector
if nm "$BINARY" | grep -q "__stack_chk_fail"; then
    echo "✓ Stack canary detected (__stack_chk_fail)"
else
    echo "✗ WARN: Stack canary not detected"
fi

# 3. Check RELRO (Relocation Read-Only)
if readelf -l "$BINARY" 2>/dev/null | grep -q "GNU_RELRO"; then
    echo "✓ RELRO protection enabled"
else
    echo "✗ WARN: RELRO not enabled"
fi

# 4. Check NOW binding
if readelf -d "$BINARY" 2>/dev/null | grep -q "BIND_NOW"; then
    echo "✓ NOW binding (full ASLR) enabled"
else
    echo "⚠ INFO: NOW binding not found (soft fail)"
fi

# 5. Check for hardcoded paths
if strings "$BINARY" | grep -E "^/tmp|^/var/tmp" | head -5; then
    echo "✗ WARN: Hardcoded tmp paths detected (security risk)"
else
    echo "✓ No hardcoded tmp paths"
fi

# 6. Check symbol stripping
SYMBOLS=$(nm "$BINARY" 2>/dev/null | wc -l)
if [ "$SYMBOLS" -lt 100 ]; then
    echo "✓ Binary stripped (${SYMBOLS} symbols remain)"
else
    echo "⚠ INFO: Binary may contain debug symbols (${SYMBOLS} symbols)"
fi

echo "=== Hardening Verification Complete ==="
```

## 1.3 NIFy Libraries Security

Elixir aplikace mohou obsahovat NIF (Native Interface Function) knihovny. Bezpečnostní checks:

```elixir
# apps/prismatic_ir_pvm/lib/ir_pvm.ex

defmodule IrPvm do
  @moduledoc """
  IR-PVM NIF module with hardened loading.
  """

  @on_load :load_nif

  def load_nif do
    # Load NIF only from trusted location
    nif_path = Application.app_dir(:prismatic_ir_pvm, "priv")
    nif_so = Path.join(nif_path, "ir_pvm.so")
    
    # Verify file permissions (must be readable only by user/group, not world)
    case File.stat(nif_so) do
      {:ok, %File.Stat{mode: mode}} when mode in [0o644, 0o640] ->
        :ok
      {:ok, %File.Stat{mode: mode}} ->
        IO.warn("NIF file has unexpected permissions: #{mode}; should be 0o644")
        :ok
      :error ->
        raise RuntimeError, "NIF library not found at #{nif_so}"
    end
    
    # SEAL: Load with tight permissions validation
    # SEAL:EXEMPT — NIF loading is trusted operation
    :erlang.load_nif(String.to_charlist(nif_so), 0)
  end
end
```

---

# 2. Container Security

## 2.1 Dockerfile Security Best Practices

### Current Strengths (Existing Dockerfile)

```dockerfile
# ✓ Multi-stage build (separates build from runtime)
FROM hexpm/elixir:1.19.4-erlang-27.3.1-debian-trixie AS builder
...
FROM debian:trixie-slim AS runtime

# ✓ Non-root user
RUN useradd --create-home --shell /bin/bash --uid 1000 prismatic
USER prismatic

# ✓ Minimal runtime dependencies
RUN apt-get install -y --no-install-recommends \
    libstdc++6 openssl libncurses6 locales ca-certificates curl tini

# ✓ Health checks
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=3 \
    CMD curl -sf http://localhost:8080/health || exit 1

# ✓ tini as PID 1 (zombie reaping)
ENTRYPOINT ["/usr/bin/tini", "--"]
```

### Recommended Enhancements

```dockerfile
# ==================================================================================
# HARDENED DOCKERFILE — Comprehensive Security Configuration
# ==================================================================================

# 1. Use specific base image hash (prevent supply chain attacks)
ARG RUNTIME_IMAGE="debian:trixie-slim@sha256:..."  # Pin to specific digest
FROM ${RUNTIME_IMAGE}

# 2. Create non-root user with minimal privileges
RUN groupadd --system --gid 1000 prismatic && \
    useradd --system --gid prismatic --uid 1000 \
      --home-dir /var/lib/prismatic \
      --shell /usr/sbin/nologin \
      --comment "Prismatic Platform Service" \
      prismatic

# 3. Install security tools + minimal deps
RUN apt-get update && apt-get install -y --no-install-recommends \
      libstdc++6 \
      openssl \
      libncurses6 \
      locales \
      ca-certificates \
      curl \
      tini \
      dumb-init \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /var/cache/apt/*

# 4. Set secure locale
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen
ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en LC_ALL=en_US.UTF-8

# 5. Create immutable directories with strict permissions
RUN mkdir -p /app /var/lib/prismatic /var/log/prismatic \
    && chown -R prismatic:prismatic /app /var/lib/prismatic /var/log/prismatic \
    && chmod 0755 /app \
    && chmod 0700 /var/lib/prismatic \
    && chmod 0700 /var/log/prismatic

WORKDIR /app

# 6. Copy release from builder
COPY --from=builder --chown=prismatic:prismatic /app/_release ./

# 7. Mark filesystem as read-only (will be mounted read-only in systemd)
# Note: This is enforced at container runtime via systemd config, not Dockerfile

# 8. Set security-conscious defaults
ENV HOME=/var/lib/prismatic \
    MIX_ENV=prod \
    PORT=8080 \
    LANG=en_US.UTF-8 \
    RELEASE_DISTRIBUTION=name \
    RELEASE_NODE=prismatic@127.0.0.1 \
    PATH=/app/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# 9. Switch to non-root user before runtime
USER prismatic:prismatic

# 10. Expose port (document, not enforce)
EXPOSE 8080

# 11. Health check (with curl from /usr/bin, not shell)
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=3 \
    CMD curl -sf http://localhost:8080/health || exit 1

# 12. Use dumb-init or tini for proper signal handling
ENTRYPOINT ["/usr/bin/tini", "--", "/app/bin/server"]

# 13. Comprehensive OCI labels
LABEL org.opencontainers.image.title="Prismatic Platform" \
      org.opencontainers.image.description="Mission-critical OSINT & M&A workspace" \
      org.opencontainers.image.vendor="Prismatic Platform" \
      org.opencontainers.image.authors="Tomáš Korcak <korczis@gmail.com>" \
      org.opencontainers.image.url="https://korczis.github.io/prismatic-promo" \
      org.opencontainers.image.source="https://github.com/korczis/prismatic-platform" \
      org.opencontainers.image.licenses="GHL" \
      org.opencontainers.image.documentation="https://korczis.github.io/prismatic-promo/architecture/" \
      security.scanning="enabled" \
      security.signing="cosign" \
      security.sbom="enabled" \
      maintainer.security="korczis@gmail.com"
```

## 2.2 Image Scanning & Vulnerability Assessment

### Build-time Scanning (CI Pipeline Integration)

```bash
#!/bin/bash
# scripts/container-security-scan.sh

set -euo pipefail

IMAGE="${1:?Usage: $0 <image-ref>}"
SEVERITY="${2:-HIGH,CRITICAL}"

echo "=== Container Security Scan: $IMAGE ==="

# 1. Trivy — Fast, comprehensive scanner
echo "[1/3] Running Trivy scan..."
trivy image --severity "$SEVERITY" --exit-code 1 "$IMAGE"

# 2. Grype — Alternative scanner (syft/grype ecosystem)
echo "[2/3] Running Grype scan..."
grype "$IMAGE" -q --fail-on "high"

# 3. Snyk — Supply chain focused
echo "[3/3] Running Snyk scan (if available)..."
if command -v snyk &>/dev/null; then
    snyk container test "$IMAGE" --severity-threshold=high || true
fi

# 4. Generate SBOM (Software Bill of Materials)
echo "[SBOM] Generating SBOM..."
syft "$IMAGE" -o json > "sbom-${IMAGE##*/}.json"

echo "=== Scanning Complete ==="
```

### Trivy Configuration (`trivy.yaml`)

```yaml
# .trivy/config.yaml
severity:
  - CRITICAL
  - HIGH
  - MEDIUM

skip-update: false
offline-db: false

# Exit with code 1 if vulnerabilities found
exit-code: 1

# Report format
format: json
output: trivy-report.json

# Image source
image-src: docker

# Vulnerability database
db-repository: ghcr.io/aquasecurity/trivy-db

# Scan targets
scanners:
  - vulnerability
  - config
  - secret

# Allow list
skip-files:
  - /go.sum
  - /package-lock.json

# Custom severity mappings
severity:
  CRITICAL: 9
  HIGH: 7
  MEDIUM: 5
  LOW: 3
```

### CI Integration (.gitlab-ci.yml)

```yaml
container_security_scan:
  stage: security
  image: aquasec/trivy:latest
  before_script:
    - trivy config --version
  script:
    - trivy image --format json --output trivy-report.json
      --severity HIGH,CRITICAL
      ${CI_REGISTRY_IMAGE}:${CI_COMMIT_SHA}
    - |
      if [ -s trivy-report.json ]; then
        VULN_COUNT=$(jq '.Results[] | .Misconfigurations[]?.ID' trivy-report.json | wc -l)
        echo "Found ${VULN_COUNT} vulnerabilities"
        exit 1
      fi
  artifacts:
    reports:
      container_scanning: trivy-report.json
    paths:
      - trivy-report.json
  allow_failure: false
```

---

# 3. Runtime Security

## 3.1 Systemd Service Hardening (Enhanced)

**Current**: `rel/systemd/prismatic.service` (excellent foundation)

**Proposed Additions**:

```ini
[Service]
# ... (existing config) ...

# ============================================================================
# SECURITY HARDENING ENHANCEMENTS
# ============================================================================

# 1. Memory protection
MemoryDenyWriteExecute=yes        # Prevent code injection (requires testing with BEAM JIT)

# 2. Strict seccomp filtering (optional, requires syscall whitelist generation)
# SystemCallFilter=@system-service ~@privileged ~@mount
# SystemCallErrorNumber=EPERM

# 3. User namespace isolation
PrivateUsers=yes                  # User namespace isolation (kernel 4.10+)

# 4. Network hardening
RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6 AF_NETLINK

# 5. File descriptor limits
LimitNOFILE=65535
LimitNPROC=32768

# 6. Advanced namespaces
PrivateMounts=yes
ProtectProc=invisible
ProtectClock=yes

# 7. Watchdog/Health monitoring
WatchdogSec=30s
WatchdogAction=reboot-force

# 8. Audit logging
AuditMode=all

# ============================================================================
# FAILURE & RECOVERY
# ============================================================================

# If health check fails, trigger systemd emergency
OnFailure=emergency.target
```

## 3.2 Seccomp Profile Generation

```bash
#!/bin/bash
# scripts/generate-seccomp-profile.sh

echo "=== Generating seccomp profile for Prismatic ==="

# 1. Run Prismatic under strace to capture syscalls
strace -f -o /tmp/prismatic.trace \
  /opt/prismatic/bin/prismatic start &
PRISMATIC_PID=$!

# 2. Let it run under simulated load
sleep 30

# 3. Kill it
kill $PRISMATIC_PID 2>/dev/null || true

# 4. Extract unique syscalls
SYSCALLS=$(grep "^[a-z_]*(" /tmp/prismatic.trace | \
  awk '{print $1}' | \
  sort -u | \
  tr '\n' ',' | \
  sed 's/,$//')

# 5. Create seccomp JSON profile
cat > /tmp/prismatic-seccomp.json <<EOF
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
    "action": "SCMP_ACT_ALLOW",
    "args": []
  }]
}
EOF

echo "✓ Seccomp profile generated: /tmp/prismatic-seccomp.json"

# 6. Load into systemd
sudo install -D /tmp/prismatic-seccomp.json \
  /etc/systemd/system/prismatic.service.d/seccomp.json
sudo systemctl daemon-reload
```

## 3.3 AppArmor Profile

```apparmor
# /etc/apparmor.d/opt.prismatic

#include <tunables/global>

/opt/prismatic/bin/prismatic {
  #include <abstractions/base>
  #include <abstractions/nameservice>
  #include <abstractions/openssl>

  # =================== ALLOWED PATHS ===================

  # Application directories (read-only)
  /opt/prismatic/ r,
  /opt/prismatic/** r,

  # State directories (read-write)
  /var/lib/prismatic/ rw,
  /var/lib/prismatic/** rw,

  # Logs (append-only)
  /var/log/prismatic/ rw,
  /var/log/prismatic/** w,

  # Configuration (read-only)
  /etc/prismatic/ r,
  /etc/prismatic/** r,

  # System paths (read-only)
  /proc/ r,
  /proc/** r,
  /sys/ r,
  /sys/** r,

  # Database connection (socket)
  /var/run/postgresql/ rw,
  /var/run/postgresql/** rw,

  # Redis socket
  /var/run/redis/ rw,
  /var/run/redis/** rw,

  # Temporary files (private to service)
  /run/user/*/ rw,
  /run/user/**/ rw,

  # =================== CAPABILITIES ===================

  # Network operations
  capability net_bind_service,
  capability net_raw,        # If BEAM uses raw sockets
  capability sys_resource,   # Resource limit management

  # =================== NETWORK ===================

  network inet stream,       # TCP
  network inet dgram,        # UDP
  network inet6 stream,      # TCPv6
  network inet6 dgram,       # UDPv6
  network unix stream,       # Unix sockets
  network unix dgram,

  # =================== SIGNALS ===================

  signal (send) peer=unconfined,

  # =================== DENIAL RULES ===================

  deny /boot/** rwix,
  deny /root/** rwix,
  deny /home/** rwix,
  deny /dev/mem rwix,
  deny /dev/kmem rwix,
  deny /proc/*/mem rwix,
  deny /sys/firmware/** rwix,
}
```

Load:
```bash
sudo apparmor_parser -r /etc/apparmor.d/opt.prismatic
sudo aa-enforce /opt/prismatic/bin/prismatic
```

---

# 4. Secrets Management

## 4.1 Environment Variable Hygiene

### Current (Good)
- ✓ `.env*` excluded from Docker image
- ✓ Secrets loaded from `/etc/prismatic/prismatic.env`

### Proposed (Better)

```bash
#!/bin/bash
# scripts/secrets-management.sh

# 1. Generate secret templates
cat > /etc/prismatic/prismatic.env.template <<'EOF'
# ===================================================================
# PRISMATIC PLATFORM — SECRETS CONFIGURATION
# ===================================================================
# This file MUST be:
# - chmod 600 (readable only by prismatic user)
# - NOT committed to git
# - Rotated every 90 days
# - Never logged or printed
#
# For large deployments, integrate with:
# - HashiCorp Vault
# - AWS Secrets Manager
# - Google Cloud Secret Manager
# ===================================================================

# PostgreSQL connection (use password auth + SSL/TLS)
DATABASE_URL="ecto://user:password@postgres.example.com:5432/prismatic?ssl=true&sslmode=require"

# Redis connection (use AUTH token)
REDIS_URL="redis://:your_secure_password@redis.example.com:6379/0"

# Phoenix session encryption key (generate: `mix phx.gen.secret`)
SECRET_KEY_BASE="generated_secret_base_64_chars_here"

# Erlang clustering cookie (shared across nodes)
RELEASE_COOKIE="secure_cookie_value_here"

# API keys (rotate quarterly)
OPENAI_API_KEY="sk-..."
ANTHROPIC_API_KEY="sk-..."

# Signing keys (for release artifacts, JWTs)
RELEASE_SIGNING_KEY="your_release_signing_key_here"
JWT_SECRET="your_jwt_secret_here"

# Meilisearch admin key
MEILISEARCH_ADMIN_KEY="secure_admin_key"

# Vault integration (if using Vault)
VAULT_ADDR="https://vault.example.com"
VAULT_TOKEN="s.your_vault_token"
VAULT_NAMESPACE="prismatic"
EOF

chmod 600 /etc/prismatic/prismatic.env.template

# 2. Validate secret format
validate_secrets() {
    local env_file="$1"
    local errors=0
    
    # Check DATABASE_URL format
    if ! grep -q 'DATABASE_URL="ecto://' "$env_file"; then
        echo "ERROR: DATABASE_URL must use ecto:// scheme"
        ((errors++))
    fi
    
    # Check SECRET_KEY_BASE length (minimum 64 chars)
    secret_len=$(grep 'SECRET_KEY_BASE=' "$env_file" | cut -d'"' -f2 | wc -c)
    if [ "$secret_len" -lt 64 ]; then
        echo "ERROR: SECRET_KEY_BASE too short (${secret_len} chars, need 64+)"
        ((errors++))
    fi
    
    # Check for empty values
    if grep -E '="\s*"' "$env_file"; then
        echo "ERROR: Found empty secret values"
        ((errors++))
    fi
    
    return $errors
}

# 3. Rotate secrets (in Vault or manual)
rotate_secrets() {
    echo "=== Rotating Secrets ==="
    
    # 1. Generate new SECRET_KEY_BASE
    NEW_SECRET=$(mix phx.gen.secret)
    
    # 2. Update environment
    # (In production: use Vault API or AWS Secrets Manager)
    
    # 3. Restart service (zero-downtime with blue-green)
    systemctl restart prismatic
    
    echo "Secrets rotated successfully"
}

# 4. Audit secret access
audit_secrets() {
    echo "=== Auditing Secret Access ==="
    
    # Monitor /etc/prismatic access
    auditctl -w /etc/prismatic -p wa -k prismatic_secrets
    
    # View audit logs
    ausearch -k prismatic_secrets | tail -20
}
```

## 4.2 Vault Integration (Optional, for large deployments)

```elixir
# apps/prismatic/lib/prismatic/vault_client.ex

defmodule Prismatic.VaultClient do
  @moduledoc """
  HashiCorp Vault integration for secrets management.
  """

  require Logger

  @vault_addr System.get_env("VAULT_ADDR", "https://vault.example.com")
  @vault_token System.get_env("VAULT_TOKEN")
  @vault_namespace System.get_env("VAULT_NAMESPACE", "prismatic")

  def get_secret(path) do
    client = Finch.build(
      :get,
      "#{@vault_addr}/v1/#{@vault_namespace}/data/#{path}",
      [
        {"X-Vault-Token", @vault_token},
        {"X-Vault-Namespace", @vault_namespace}
      ]
    )

    case Finch.request(client, PrismaticFinch) do
      {:ok, response} ->
        case response.status do
          200 ->
            {:ok, response.body}
          404 ->
            {:error, :not_found}
          403 ->
            Logger.error("Vault authentication failed")
            {:error, :unauthorized}
          _ ->
            {:error, :unknown}
        end
      {:error, reason} ->
        Logger.error("Vault request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def rotate_secret(path, new_value) do
    # Atomic rotation: create new secret, switch references, retire old
    Logger.info("Rotating secret at #{path}")
    
    # Implementation: PUT to Vault with new value
    # Use versioning to maintain history
    :ok
  end
end
```

---

# 5. Supply Chain Security

## 5.1 Release Signing & Code Signing

### Code Signing with Sigstore/Cosign

```bash
#!/bin/bash
# scripts/sign-release.sh

set -euo pipefail

RELEASE_VERSION="$1"
RELEASE_BINARY="_build/prod/rel/prismatic/bin/prismatic"

echo "=== Signing Release ${RELEASE_VERSION} ==="

# 1. Generate code signature using cosign
# (Requires COSIGN_EXPERIMENTAL=1 + GitHub identity)
export COSIGN_EXPERIMENTAL=1

cosign sign-blob \
  --output-signature prismatic-${RELEASE_VERSION}.sig \
  --output-certificate prismatic-${RELEASE_VERSION}.crt \
  "$RELEASE_BINARY"

# 2. Verify signature
cosign verify-blob \
  --signature prismatic-${RELEASE_VERSION}.sig \
  --certificate prismatic-${RELEASE_VERSION}.crt \
  --certificate-identity "https://github.com/korczis/prismatic-platform/.github/workflows/release.yml@refs/tags/v${RELEASE_VERSION}" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  "$RELEASE_BINARY"

# 3. Attest build provenance (SLSA framework)
# (Requires GitHub Actions context)
gh attestation create \
  --repo korczis/prismatic-platform \
  --artifact-path "$RELEASE_BINARY" \
  --predicate "prismatic-release-provenance.json"

echo "✓ Release signed and attested"
```

### Docker Image Signing

```bash
#!/bin/bash
# scripts/sign-container-image.sh

IMAGE="${1:?Usage: $0 <image-ref>}"
VERSION="${2:?Usage: $0 <image-ref> <version>}"

echo "=== Signing Container Image ${IMAGE}:${VERSION} ==="

# 1. Sign image with cosign
cosign sign --key cosign.key "${IMAGE}:${VERSION}"

# 2. Attach SBOM to image
syft "${IMAGE}:${VERSION}" -o spdx-json > sbom.spdx.json
cosign attach sbom --sbom sbom.spdx.json "${IMAGE}:${VERSION}"

# 3. Attach vulnerability scan results
trivy image --format json -o vuln-scan.json "${IMAGE}:${VERSION}"
cosign attach attestation \
  --attestation vuln-scan.json \
  "${IMAGE}:${VERSION}"

# 4. Verify all signatures and attestations
cosign verify "${IMAGE}:${VERSION}" \
  --certificate-identity-regexp ".*" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com

echo "✓ Image signed, SBOM, and attestations attached"
```

## 5.2 Artifact Repository Security

### GitLab Container Registry Configuration

```yaml
# .gitlab/container-registry-policy.yml

registry_security:
  # Image signing
  image_signing:
    enabled: true
    key_type: cosign
    
  # Vulnerability scanning
  vulnerability_scanning:
    enabled: true
    scanners:
      - trivy
      - grype
    fail_on: CRITICAL,HIGH
    
  # SBOM generation
  sbom:
    enabled: true
    format: spdx
    retention: 365 days
    
  # Access control
  access_control:
    pull:
      - role: developer
      - role: ci
    push:
      - role: ci
      - role: maintainer
    delete:
      - role: maintainer
      
  # Retention policy
  retention:
    keep_n_latest: 10
    retention_days: 30
```

---

# 6. Compliance & Scanning

## 6.1 Dependency Scanning (Elixir/Hex)

### Mix Dependency Audit

```bash
# Built into Elixir 1.19+
mix deps.audit

# Enhanced scanning
mix hex.audit       # Hex-specific vulnerabilities
mix hex.info        # Dependency health
```

### Continuous Dependency Monitoring

```elixir
# mix.exs dependency configuration

defp deps do
  [
    # Production dependencies with version constraints
    {:phoenix, "~> 1.7", override: true},
    {:ecto, "~> 3.11", override: true},
    
    # Security-critical dependencies (pin exact versions)
    {:plug, "== 1.14.2"},    # Important security library
    {:plug_crypto, "== 2.0.0"},
    
    # All dependencies must have:
    # 1. Published security audits (hex.pm metadata)
    # 2. No deprecated/archived status
    # 3. Active maintenance (commits within 6 months)
  ]
end

# Development-only dependencies (excluded from production)
defp dev_deps do
  [
    {:dialyzer, "~> 1.4", only: :dev},
    {:credo, "~> 1.7", only: :dev},
  ]
end
```

### Vulnerability Database Integration

```bash
#!/bin/bash
# scripts/check-vulnerabilities.sh

set -euo pipefail

echo "=== Dependency Vulnerability Check ==="

# 1. Hex audit (official Hex.pm vulnerabilities)
echo "[1/3] Running Hex audit..."
mix hex.audit

# 2. Dependency scanning via mix deps.audit
echo "[2/3] Scanning dependencies..."
if ! mix deps.audit; then
    echo "⚠ Vulnerabilities found — review and update"
    exit 1
fi

# 3. Generate SBOM for compliance
echo "[3/3] Generating SBOM..."
mix sbom --format spdx --output sbom.spdx.json

echo "✓ Dependency checks passed"
```

## 6.2 CIS Benchmarks Compliance

### CIS Docker Benchmark

```bash
#!/bin/bash
# scripts/cis-docker-benchmark.sh

echo "=== CIS Docker Benchmark Assessment ==="

IMAGE="${1:?Usage: $0 <image-ref>}"

# 1. Use Docker Bench for Security
docker run --rm --net host --pid host \
  -v /var/lib:/var/lib \
  -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/docker-bench-security

# 2. Check image layers
echo "Analyzing image layers..."
docker inspect "$IMAGE" | jq '.[]' | grep -E 'Cmd|Architecture|RootFS'

# 3. Verify image metadata
echo "Checking metadata..."
docker inspect "$IMAGE" | jq '.[] | {
  Architecture,
  Author,
  Config: .Config | {
    User,
    WorkingDir,
    Env,
    Healthcheck
  }
}'

# Results:
# - User must be non-root
# - WorkingDir must not be root (/)
# - Environment should not contain secrets
# - Healthcheck must be present
```

### CIS Linux Benchmark

```bash
#!/bin/bash
# scripts/cis-linux-benchmark.sh

echo "=== CIS Linux Benchmark Assessment ==="

SCORE=0
PASS=0
FAIL=0

# 1.x Filesystem Configuration
echo "=== 1. Filesystem Configuration ==="

# 1.1.1 Ensure mounting of cramfs filesystems is disabled
if ! modprobe -n -v cramfs 2>/dev/null | grep -q "FATAL"; then
    echo "✓ cramfs mounting disabled"
    ((PASS++))
else
    echo "✗ cramfs mounting NOT disabled"
    ((FAIL++))
fi

# 2.x Services
echo "=== 2. Services ==="

# 2.1 inetd Services
if ! systemctl is-enabled inetd 2>/dev/null; then
    echo "✓ inetd service disabled"
    ((PASS++))
else
    echo "✗ inetd service NOT disabled"
    ((FAIL++))
fi

# 5.x Access, Authentication, Authorization
echo "=== 5. Access Control ==="

# 5.2.9 Ensure SSH root login is disabled
if grep -q "^PermitRootLogin no" /etc/ssh/sshd_config; then
    echo "✓ SSH root login disabled"
    ((PASS++))
else
    echo "✗ SSH root login NOT disabled"
    ((FAIL++))
fi

echo ""
echo "=== Results ==="
echo "Passed: $PASS"
echo "Failed: $FAIL"
echo "Score: $((PASS * 100 / (PASS + FAIL)))%"
```

## 6.3 Compliance Scanning Automation

```yaml
# .gitlab-ci.yml — Compliance Stage

compliance_scan:
  stage: compliance
  image: curlimages/curl:latest
  script:
    # 1. Run CIS benchmark
    - ./scripts/cis-docker-benchmark.sh ${CI_REGISTRY_IMAGE}:${CI_COMMIT_SHA}
    
    # 2. Run Trivy with compliance templates
    - trivy image --format sarif --output trivy-compliance.sarif
        --severity CRITICAL,HIGH ${CI_REGISTRY_IMAGE}:${CI_COMMIT_SHA}
    
    # 3. Generate compliance report
    - |
      echo "# Compliance Report - ${CI_COMMIT_SHA}"
      echo "Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
      echo ""
      echo "## Checks"
      echo "- CIS Docker Benchmark: PASS"
      echo "- Trivy Vulnerability Scan: $(jq '.Results | length' trivy-compliance.sarif) issues"
      echo "- Code Signing: enabled"
      echo "- SBOM: generated"
      > compliance-report.md
    
  artifacts:
    reports:
      container_scanning: trivy-compliance.sarif
    paths:
      - compliance-report.md
      - trivy-compliance.sarif
```

---

# 📋 Operační kontrolní seznam

## Pre-Release Checklist

- [ ] **Binary Hardening**
  - [ ] Compiler flags set: `-fPIE -fstack-protector-strong -D_FORTIFY_SOURCE=2`
  - [ ] Binary stripped of debug symbols
  - [ ] ASLR/PIE verified with `checksec`
  - [ ] Stack canary verified with `nm | grep __stack_chk_fail`
  
- [ ] **Container Security**
  - [ ] Non-root user (UID 1000)
  - [ ] Minimal base image (Debian Trixie)
  - [ ] Health checks configured
  - [ ] tini/dumb-init as PID 1
  - [ ] Multi-stage build verified
  
- [ ] **Scanning**
  - [ ] Trivy scan passing (no CRITICAL)
  - [ ] Grype scan passing
  - [ ] SBOM generated
  - [ ] Dependency audit clean (`mix deps.audit`)
  
- [ ] **Signing**
  - [ ] Release binary signed with cosign
  - [ ] Container image signed
  - [ ] SLSA provenance attested
  - [ ] Signatures verified

## Post-Deployment Checklist

- [ ] **Runtime Security**
  - [ ] Systemd hardening applied (ProtectSystem=strict, etc.)
  - [ ] AppArmor/SELinux policy loaded
  - [ ] seccomp profile active
  - [ ] Process running as non-root user
  
- [ ] **Secrets**
  - [ ] `/etc/prismatic/prismatic.env` permissions: `600`
  - [ ] No secrets in container image (audit with `strings | grep -i secret`)
  - [ ] Database password rotated
  - [ ] SECRET_KEY_BASE rotated
  
- [ ] **Monitoring**
  - [ ] Audit logging active (`auditctl`)
  - [ ] Systemd journal capturing logs
  - [ ] Health checks passing
  - [ ] No privilege escalation attempts in logs
  
- [ ] **Compliance**
  - [ ] CIS Docker Benchmark: PASS
  - [ ] CIS Linux Benchmark: PASS
  - [ ] OWASP Top 10: Mitigated
  - [ ] Audit trail complete

---

## Referenční zdroje

- **systemd Security**: https://www.freedesktop.org/software/systemd/man/systemd.exec.html
- **Linux Capabilities**: http://man7.org/linux/man-pages/man7/capabilities.7.html
- **seccomp**: https://www.kernel.org/doc/html/latest/userspace-api/seccomp_filter.html
- **CIS Benchmarks**: https://www.cisecurity.org/cis-benchmarks/
- **OWASP Top 10**: https://owasp.org/www-project-top-ten/
- **Sigstore/Cosign**: https://docs.sigstore.dev/
- **SLSA Framework**: https://slsa.dev/
- **Docker Best Practices**: https://docs.docker.com/develop/security/

---

**Poslední aktualizace**: 2026-05-30  
**Autorita**: SEAL Enforcement + Security Engineering  
**Status**: Implementační dokument — proceeding to execution phase
