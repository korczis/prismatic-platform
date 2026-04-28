# Open Source IP Protection — Ochrana duševního vlastnictví v open-source kontextu (Open Source IP Protection Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autor**: Security Architecture Team
**Datum**: 2026-02-21
**Autorita**: COSMIC CLEARANCE
**Vynucování**: AUTOMATICKÉ + POVINNÉ

## 🇨🇿 Manažerské shrnutí

Tato politika chrání duševní vlastnictví Prismatic Platform při interakci s open-source ekosystémy a externími přispěvateli. Hlavní rizika: neúmyslný leak proprietárních algoritmů přes copy-paste do veřejných gist souborů nebo Stack Overflow odpovědí, copy z LLM kontextu do veřejných ChatGPT/Claude konverzací, vendoring proprietárních dependency balíčků do open-source forků, nebo distribuce platformy pod nesprávnou licencí.

Politika definuje GHL licenci (proprietární licence Tomáš Korčák, Able Group), která určuje, co lze a nelze sdílet. Code, který obsahuje business-critical algoritmy (DD scoring engine, OSINT adapter implementations specifické pro CZ trh, M&A risk evaluation logika), není možné publikovat v open-source kontextu bez explicitního souhlasu vlastníka. Naproti tomu, generická infrastrukturní vrstva (supervision tree patterns, telemetry helpers, generic OTP utilities) může být open-sourcovaná pod GHL.

V praxi pre-commit hook scanuje staged files pro signature business-critical modules a varuje při potenciálním leaku. CI gate kontroluje LICENSE soubor v každé umbrella aplikaci. AI assistanty mají v system promptu zákaz citovat z proprietárních modulů do veřejných odpovědí.

Politika souvisí s SEAL pilířem (security enforcement) v širším smyslu — leak duševního vlastnictví je security incident, ne jen legal incident. Reaguje se na něj jako na security breach: incident response, root cause analysis, mitigation, post-mortem.

## Original English specification

---

## Policy Statement

**ABSOLUTE PROTECTION**: All selective open source releases MUST undergo comprehensive IP protection scanning to prevent leakage of proprietary content, internal infrastructure details, and competitive intelligence.

## Scope

### Protected Content Categories

| Category | Description | Risk Level |
|----------|-------------|------------|
| **Credentials & Secrets** | API keys, passwords, tokens, certificates | CRITICAL |
| **Internal Infrastructure** | Production URLs, internal IP ranges, hostnames | HIGH |
| **Confidential Content** | Proprietary blocks, competitive intelligence | HIGH |
| **Configuration Sensitivity** | Database configs, service endpoints | MEDIUM |
| **Development Context** | Internal comments, debug information | MEDIUM |

### Repository Classification

| Type | Protection Level | Scanning Frequency |
|------|------------------|-------------------|
| **Public OSS Repos** | MAXIMUM | Every commit |
| **Public Forks** | HIGH | Every push |
| **Demo/Example Repos** | MEDIUM | Daily |
| **Documentation Sites** | LOW | Weekly |

## Automated Scanning Rules

### 1. Credential Detection Patterns

```regex
# API Keys & Tokens
[Aa][Pp][Ii]_?[Kk][Ee][Yy]\s*[=:]\s*["\']([A-Za-z0-9_\-]{20,})["\']
[Ss][Ee][Cc][Rr][Ee][Tt]_?[Kk][Ee][Yy]\s*[=:]\s*["\']([A-Za-z0-9_\-/+=]{20,})["\']
[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]\s*[=:]\s*["\']([^"']{8,})["\']

# Service-specific patterns
ghp_[A-Za-z0-9]{36}                    # GitHub personal access token
sk-[A-Za-z0-9]{48}                     # OpenAI API key
xox[baprs]-[A-Za-z0-9\-]+             # Slack token
AK[A-Z0-9]{18}                         # AWS Access Key ID
[A-Za-z0-9/+=]{40}                     # AWS Secret Access Key

# Private Keys
-----BEGIN\s+(RSA\s+)?PRIVATE\s+KEY-----

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### 2. Internal Infrastructure Patterns

```regex
# Production domains
prismatic-prod\.fly\.dev
prismatic-staging\.fly\.dev
prismatic-[a-z]+-[0-9]+\.fly\.dev

# Internal hostnames
[a-z0-9\-]+\.internal
[a-z0-9\-]+\.local
[a-z0-9\-]+\.corp

# Private IP ranges
10\.\d{1,3}\.\d{1,3}\.\d{1,3}         # 10.0.0.0/8
172\.(1[6-9]|2[0-9]|3[0-1])\.\d{1,3}\.\d{1,3}  # 172.16.0.0/12
192\.168\.\d{1,3}\.\d{1,3}            # 192.168.0.0/16

# Database connection strings
postgresql://[^@]+@[^/]+/[^"'\s]+
mysql://[^@]+@[^/]+/[^"'\s]+
redis://[^@]+@[^/]+/[^"'\s]*
```

### 3. Confidential Content Patterns

```regex
# Explicit confidential blocks
\*\*CONFIDENTIAL\s+AND\s+PROPRIETARY\*\*
PROPRIETARY.*INFORMATION
TRADE\s+SECRET
INTERNAL\s+USE\s+ONLY

# Competitive intelligence markers
competitor|competitive\s+analysis
market\s+intelligence|business\s+strategy
revenue|pricing\s+model|financial
client\s+list|customer\s+data
```

### 4. Configuration Sensitivity

```regex
# Environment-specific configs
production\s*[=:]\s*true
debug\s*[=:]\s*false
log_level\s*[=:]\s*:debug

# Internal service endpoints
https?://[^/]+\.(internal|local|corp)
localhost:[0-9]+(?!/docs)
127\.0\.0\.1:[0-9]+(?!/docs)
```

## Scanning Implementation

### Core Scanner Module

```elixir
defmodule PrismaticSecurity.IPLeakageScanner do
  @moduledoc """
  Comprehensive IP leakage prevention scanner for open source releases.

  This module implements multi-layer scanning to detect and prevent
  proprietary content leakage in public repositories.
  """

  defstruct [
    :scan_id,
    :repository_path,
    :scan_type,
    :findings,
    :status,
    :confidence_threshold,
    :scan_timestamp
  ]

  @type scan_result :: %{
    status: :pass | :warning | :blocked,
    findings: [finding()],
    summary: scan_summary()
  }

  @type finding :: %{
    category: :credentials | :infrastructure | :confidential | :config,
    severity: :critical | :high | :medium | :low,
    file_path: String.t(),
    line_number: integer(),
    matched_pattern: String.t(),
    context: String.t(),
    confidence: float()
  }

  def scan_repository(repo_path, opts \\ []) do
    # Implementation details
  end

  def scan_extraction(source_modules, target_repo, opts \\ []) do
    # Implementation details
  end
end
```

### Pre-commit Hook Integration

```bash
#!/bin/bash
# .githooks/pre-commit-ip-leakage-prevention

echo "🔒 IP LEAKAGE PREVENTION SCAN"
echo "────────────────────────────────────────────────"

# Get staged files for analysis
STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM)

if [ -z "$STAGED_FILES" ]; then
    echo "✅ No files staged for commit"
    exit 0
fi

# Run comprehensive IP leakage scan
SCAN_RESULT=$(mktemp)
if mix security.ip_leakage_scan --staged-only --json > "$SCAN_RESULT" 2>&1; then
    # Parse results
    BLOCKED_COUNT=$(jq -r '.findings | map(select(.severity == "critical")) | length' "$SCAN_RESULT")
    WARNING_COUNT=$(jq -r '.findings | map(select(.severity == "high")) | length' "$SCAN_RESULT")

    if [ "$BLOCKED_COUNT" -gt 0 ]; then
        echo "❌ COMMIT BLOCKED: $BLOCKED_COUNT critical IP leakage issues"
        jq -r '.findings[] | select(.severity == "critical") | "  - \(.category): \(.file_path):\(.line_number)"' "$SCAN_RESULT"
        rm -f "$SCAN_RESULT"
        exit 1
    elif [ "$WARNING_COUNT" -gt 0 ]; then
        echo "⚠️  $WARNING_COUNT high-severity warnings detected (non-blocking)"
        jq -r '.findings[] | select(.severity == "high") | "  - \(.category): \(.file_path):\(.line_number)"' "$SCAN_RESULT"
    fi

    echo "✅ IP leakage scan passed"
    rm -f "$SCAN_RESULT"
    exit 0
else
    echo "❌ SCAN FAILED: Unable to complete IP leakage scan"
    rm -f "$SCAN_RESULT"
    exit 1
fi
```

## Extraction Pipeline Safety

### Safe Module Extraction Process

1. **Module Dependency Analysis**
   - Identify all dependencies of target modules
   - Flag any dependencies on internal/proprietary code
   - Generate dependency graph for extraction validation

2. **Content Sanitization**
   - Replace internal URLs with generic examples
   - Remove proprietary comments and documentation blocks
   - Sanitize configuration values to generic defaults
   - Strip debug information and internal logging

3. **Reference Replacement**
   - Convert absolute paths to relative paths
   - Replace internal service references with mock/example endpoints
   - Anonymize database schema references
   - Generic-ize business logic comments

### Extraction Safety Checklist

```yaml
extraction_checklist:
  pre_extraction:
    - [ ] Source modules identified and approved for OSS
    - [ ] Dependency tree analyzed for proprietary content
    - [ ] Target repository configured with security hooks
    - [ ] Extraction approval obtained from Security Team

  during_extraction:
    - [ ] Real-time IP leakage scanning active
    - [ ] Configuration sanitization applied
    - [ ] Internal references replaced with generics
    - [ ] Documentation scrubbed of competitive intelligence

  post_extraction:
    - [ ] Full repository scan completed
    - [ ] Continuous monitoring configured
    - [ ] Public repository access verified safe
    - [ ] Team notification of extraction completion
```

## Continuous Validation

### Monitoring Requirements

| Check Type | Frequency | Alert Threshold |
|------------|-----------|-----------------|
| **New Commit Scan** | Every commit | 1 critical finding |
| **Full Repository Scan** | Daily | 3 high findings |
| **Configuration Drift** | Weekly | Any production URLs |
| **Third-party Dependency Audit** | Monthly | CVE severity 7+ |

### Automated Remediation

```yaml
remediation_actions:
  critical_findings:
    - action: "immediate_commit_block"
    - notification: "security_team_alert"
    - escalation: "within_15_minutes"

  high_findings:
    - action: "create_security_issue"
    - notification: "development_team"
    - timeline: "fix_within_24_hours"

  medium_findings:
    - action: "add_to_security_backlog"
    - review: "weekly_security_review"
    - timeline: "fix_within_1_week"
```

## Compliance Requirements

### Industry Standards Alignment

- **OWASP Top 10** - Prevent sensitive data exposure
- **NIST Cybersecurity Framework** - Asset management and protection
- **ISO 27001** - Information security management
- **SOC 2 Type II** - Security and confidentiality controls

### Legal Protection

- **Trade Secret Protection** - Maintain legal confidentiality status
- **IP Rights Preservation** - Protect proprietary algorithms and processes
- **Compliance Documentation** - Audit trail for extraction decisions
- **Third-party Obligations** - Honor customer/partner confidentiality

## Emergency Response

### IP Leakage Incident Response

1. **Immediate Response** (0-1 hour)
   - Identify leaked content and scope
   - Take affected repositories private if possible
   - Block further distribution channels

2. **Assessment** (1-4 hours)
   - Evaluate business impact and legal exposure
   - Determine if trade secret status is compromised
   - Assess competitive intelligence disclosure

3. **Containment** (4-24 hours)
   - Remove leaked content from all public locations
   - Notify affected customers/partners if required
   - Implement additional security controls

4. **Recovery** (1-7 days)
   - Strengthen scanning and prevention measures
   - Review and improve extraction processes
   - Update policies and training materials

## Implementation Timeline

### Phase 1: Foundation (Week 1-2)
- [ ] Create core scanning modules
- [ ] Implement pattern detection engines
- [ ] Build pre-commit hook integration
- [ ] Set up basic monitoring

### Phase 2: Advanced Features (Week 3-4)
- [ ] Add extraction pipeline safety
- [ ] Implement continuous validation
- [ ] Create automated remediation
- [ ] Build compliance reporting

### Phase 3: Integration (Week 5-6)
- [ ] Integrate with existing security tools
- [ ] Train development teams on new processes
- [ ] Establish incident response procedures
- [ ] Complete end-to-end testing

---

## Policy Enforcement

**Authority**: COSMIC CLEARANCE
**Bypass**: None - All OSS releases subject to scanning
**Review Frequency**: Monthly
**Emergency Contact**: Security Architecture Team

---

*This policy ensures comprehensive protection of proprietary intellectual property while enabling strategic open source contributions.*
