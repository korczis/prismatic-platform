
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/security-audit`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /security-audit - Command Specification

**Command**: `/security-audit` **Agent**: `security-operations-specialist` **Category**:
intelligence **Priority**: normal

## Description

Multi-agent security review with OWASP compliance, vulnerability assessment, and comprehensive
threat analysis

## Command Specification

`command-spec yaml command-spec: id: "security-audit" name: "/security-audit" version: "1.0.0" agent: "security-audit-specialist" invocation: prefix: "/" argument_hint: "[SCOPE]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Bash, WebFetch] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/security-audit.md" migrated_at: "2025-11-13T20:33:10.685337Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **security-audit-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/security-audit "authentication-flow"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🔐 /security-audit - Security Analysis Command

| Attribute | Value | |-----------|-------| | **Classification** | SECURITY & COMPLIANCE | |
**Operational Authority** | Multi-Agent Security Analysis | | **Mission Type** | Comprehensive
Security Audit | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | VULNERABILITIES
+ COMPLIANCE + REMEDIATION |

Comprehensive security review with OWASP compliance, vulnerability assessment, and threat modeling.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Scope** | $1 (authentication, API, data handling, or
full system) | | **Agent Discovery** | AUTOMATIC (security + domain experts) | | **Standards** |
OWASP Top 10, CWE Top 25, industry best practices | | **Severity Levels** | Critical, High, Medium,
Low, Info |

## Command Workflow

```
USER INPUT: /security-audit "authentication-flow"
    ↓
PHASE 1: THREAT MODELING
    ├── Identify assets and data flows
    ├── Map attack surface
    ├── Identify threat actors
    ├── Analyze security boundaries
    └── Create threat model diagram
    ↓
PHASE 2: AGENT DISCOVERY
    ├── Discover security specialists
    ├── Select domain experts
    ├── Include compliance experts
    └── Assemble security team
    ↓
PHASE 3: VULNERABILITY SCANNING
    ├── OWASP Top 10 assessment
    ├── CWE Top 25 check
    ├── Authentication vulnerabilities
    ├── Authorization flaws
    ├── Data exposure risks
    ├── Injection vulnerabilities
    └── Configuration issues
    ↓
PHASE 4: CODE ANALYSIS
    ├── Static analysis (patterns)
    ├── Dependency scanning
    ├── Secret detection
    ├── Insecure functions
    └── Security anti-patterns
    ↓
PHASE 5: COMPLIANCE VALIDATION
    ├── OWASP compliance
    ├── GDPR requirements (if applicable)
    ├── Industry standards
    ├── Security best practices
    └── Encryption standards
    ↓
PHASE 6: REMEDIATION PLANNING
    ├── Prioritize by severity
    ├── Generate fix recommendations
    ├── Provide code examples
    ├── Create remediation roadmap
    └── Deliverable: Security audit report
```

## Agent Discovery Algorithm

**Security Team Selection**:

1. **Security Expertise** (50%): - Security specialists (general security) - Penetration testing
experts - Compliance specialists

2. **Domain Matching** (35%): - "authentication" → auth security experts - "API" → API security
specialists - "data handling" → data protection experts - "OSINT" → privacy and GDPR experts

3. **Technology Matching** (15%): - Elixir/Phoenix → Elixir security patterns - Database → SQL
injection, access control - Web → XSS, CSRF, clickjacking

## OWASP Top 10 (2021) Checklist

### A01:2021 – Broken Access Control **Checks**: - ✓ Authorization checks on all endpoints - ✓
Role-based access control (RBAC) - ✓ Horizontal privilege escalation prevention - ✓ Vertical
privilege escalation prevention - ✓ Resource-level authorization

**Example Vulnerability**:

```elixir
# VULNERABLE: No authorization check
def get_user_data(conn, %{"id" => id}) do
  user = Accounts.get_user!(id)
  json(conn, user)
end

# SECURE: Proper authorization
def get_user_data(conn, %{"id" => id}) do
  current_user = conn.assigns.current_user

  if authorized?(current_user, :read, id) do
    user = Accounts.get_user!(id)
    json(conn, user)
  else
    conn
    |> put_status(:forbidden)
    |> json(%{error: "Access denied"})
  end
end
```

### A02:2021 – Cryptographic Failures **Checks**: - ✓ Passwords hashed with bcrypt/argon2 - ✓
TLS/SSL for data in transit - ✓ Encryption for sensitive data at rest - ✓ Secure random number
generation - ✓ No hardcoded secrets

**Example Vulnerability**:

```elixir
# VULNERABLE: Weak hashing
password_hash = :crypto.hash(:md5, password)

# SECURE: Strong hashing
password_hash = Bcrypt.hash_pwd_salt(password)
```

### A03:2021 – Injection **Checks**: - ✓ Parameterized queries (Ecto prevents SQL injection) - ✓
Input validation and sanitization - ✓ Command injection prevention - ✓ LDAP injection prevention - ✓
XPath injection prevention

**Example Vulnerability**:

```elixir
# VULNERABLE: Command injection risk
{result, _} = System.cmd("convert", [user_input])

# SECURE: Whitelist validation
defp sanitize_filename(filename) do
  if Regex.match?(~r/^[a-zA-Z0-9_\-\.]+$/, filename) do
    {:ok, filename}
  else
    {:error, :invalid_filename}
  end
end
```

### A04:2021 – Insecure Design **Checks**: - ✓ Threat modeling performed - ✓ Security requirements
defined - ✓ Defense in depth implemented - ✓ Least privilege principle - ✓ Secure defaults

### A05:2021 – Security Misconfiguration **Checks**: - ✓ Debug mode disabled in production - ✓ Error
messages don't leak information - ✓ Unnecessary features disabled - ✓ Security headers configured -
✓ Default credentials changed

**Example Vulnerability**:

```elixir
# VULNERABLE: Debug info in production
config :my_app, MyAppWeb.Endpoint,
  debug_errors: true  # Exposes stack traces

# SECURE: Proper production config
config :my_app, MyAppWeb.Endpoint,
  debug_errors: false,
  check_origin: ["https://example.com"],
  force_ssl: [rewrite_on: [:x_forwarded_proto]]
```

### A06:2021 – Vulnerable and Outdated Components **Checks**: - ✓ Dependencies up to date - ✓ No
known vulnerabilities (mix audit) - ✓ Unused dependencies removed - ✓ Security patches applied

### A07:2021 – Identification and Authentication Failures **Checks**: - ✓ Multi-factor
authentication (MFA) available - ✓ Weak password prevention - ✓ Session management secure - ✓
Credential stuffing prevention - ✓ Account lockout after failed attempts

### A08:2021 – Software and Data Integrity Failures **Checks**: - ✓ Code signing - ✓ Dependency
integrity (checksums) - ✓ Secure CI/CD pipeline - ✓ Unsigned packages rejected

### A09:2021 – Security Logging and Monitoring Failures **Checks**: - ✓ Security events logged - ✓
Failed login attempts tracked - ✓ Anomaly detection - ✓ Log tampering prevention - ✓ Audit trail
maintained

### A10:2021 – Server-Side Request Forgery (SSRF) **Checks**: - ✓ URL validation - ✓ Whitelist
allowed hosts - ✓ Network segmentation - ✓ Response validation

## Usage Examples

### Example 1: Authentication Flow Audit

```bash
/security-audit "authentication-flow"
```

**Findings**:

**Critical Vulnerabilities** (1):

```
CVE-2021-XXXX: Session fixation vulnerability
Severity: CRITICAL
OWASP: A07:2021 (Identification and Authentication Failures)

Description:
Session ID not regenerated after login, allowing session fixation attacks.

Location: lib/my_app_web/controllers/session_controller.ex:23

Vulnerable Code:
def create(conn, %{"user" => user_params}) do
  case Accounts.authenticate(user_params) do
    {:ok, user} ->
      conn
      |> put_session(:user_id, user.id)  # Does not regenerate session
      |> redirect(to: "/dashboard")
  end
end

Remediation:
def create(conn, %{"user" => user_params}) do
  case Accounts.authenticate(user_params) do
    {:ok, user} ->
      conn
      |> configure_session(renew: true)  # Regenerate session
      |> put_session(:user_id, user.id)
      |> redirect(to: "/dashboard")
  end
end

Impact: High - Attackers can hijack user sessions
Effort: Low - 5 minutes to fix
```

**High Vulnerabilities** (2): 1. Missing rate limiting on login endpoint 2. Weak password policy
(minimum 6 characters)

**Medium Vulnerabilities** (5): - Session timeout too long (7 days) - No MFA available - Password
reset tokens don't expire - Passwords stored in logs - No account lockout after failed attempts

---

### Example 2: API Endpoint Security

```bash
/security-audit "api-endpoints"
```

**Findings**:

**OWASP Top 10 Compliance**: - ✅ A01 (Access Control): 95% compliant - ❌ A02 (Crypto): 60% compliant
- Missing TLS on some endpoints - ✅ A03 (Injection): 100% compliant - Ecto parameterized queries - ⚠️
A05 (Misconfiguration): 75% compliant - Missing security headers - ❌ A09 (Logging): 40% compliant -
Insufficient security logging

**Recommendations**: 1. Enable HTTPS on all API endpoints 2. Add security headers (CSP,
X-Frame-Options, etc.) 3. Implement comprehensive security logging 4. Add rate limiting 5. Implement
API key rotation

---

### Example 3: Data Handling Audit

```bash
/security-audit "osint-data-handling"
```

**Privacy & Compliance**: - ✅ GDPR Article 6 lawful basis documented - ✅ Data minimization applied -
⚠️ Retention policy needs implementation - ❌ Missing right to erasure implementation - ✅ Encryption
at rest for sensitive data

**Vulnerabilities**: - PII in application logs (Medium) - Insufficient access controls on OSINT data
(High) - No audit trail for data access (Medium)

---

## Security Headers Validation

Required security headers:

```elixir
# config/prod.exs
config :my_app, MyAppWeb.Endpoint,
  http: [
    protocol_options: [
      extra_response_headers: [
        {"x-frame-options", "DENY"},
        {"x-content-type-options", "nosniff"},
        {"x-xss-protection", "1; mode=block"},
        {"strict-transport-security", "max-age=31536000; includeSubDomains"},
        {"content-security-policy", "default-src 'self'"},
        {"referrer-policy", "strict-origin-when-cross-origin"},
        {"permissions-policy", "geolocation=(), microphone=(), camera=()"}
      ]
    ]
  ]
```

## Quality Gates

```
GATE 1: CRITICAL VULNERABILITIES
├── Zero critical vulnerabilities
├── All high-severity issues addressed
└── PASS/FAIL

GATE 2: OWASP TOP 10 COMPLIANCE
├── ≥90% compliance across all categories
├── No failing categories
└── PASS/FAIL

GATE 3: BEST PRACTICES
├── Security headers configured
├── Dependencies up to date
├── No hardcoded secrets
├── Proper error handling
└── PASS/FAIL

GATE 4: COMPLIANCE
├── GDPR (if applicable)
├── Industry standards
├── Encryption standards
└── PASS/FAIL
```

## Deliverable Structure

```
security-audit-deliverable-[scope]-[timestamp]/
├── executive-summary.md
├── vulnerabilities/
│   ├── critical/
│   │   ├── vuln-001-session-fixation.md
│   │   └── vuln-002-sql-injection.md
│   ├── high/
│   ├── medium/
│   └── low/
├── compliance/
│   ├── owasp-top-10-report.md
│   ├── cwe-top-25-report.md
│   └── gdpr-compliance.md
├── remediation/
│   ├── priority-1-fixes.md
│   ├── priority-2-fixes.md
│   ├── priority-3-fixes.md
│   └── code-examples/
├── threat-model/
│   ├── threat-model-diagram.md
│   ├── attack-surface-analysis.md
│   └── data-flow-diagrams.md
└── SECURITY-AUDIT-SUMMARY.md
```

## Performance

- **Threat Modeling**: 2-5s - **Agent Discovery**: <500ms - **Vulnerability Scanning**: 10-30s -
**Code Analysis**: 5-15s - **Compliance Check**: 5-10s - **Total**: 22-60s

## Related Commands

- `/security-audit` → `/fix` (remediate vulnerabilities) - `/code` → `/security-audit` (implement
then audit) - `/security-audit` → `/test` (add security tests) - `/refactor` → `/security-audit`
(ensure secure refactoring)

## Configuration

```bash
/security-audit "scope" --standard=owasp --severity=high --compliance=gdpr
```

**Flags**: - `--standard=[owasp|cwe|all]` - Security standard -
`--severity=[critical|high|medium|low|all]` - Minimum severity - `--compliance=[gdpr|hipaa|pci|all]`
- Compliance requirements - `--report-format=[markdown|json|pdf]` - Report format

## Tips for Best Results

1. **Scope Wisely**: Start with high-risk areas (auth, payment, PII) 2. **Act Immediately**: Fix
critical/high severity issues immediately 3. **Test Fixes**: Validate all security fixes with tests
4. **Regular Audits**: Run security audits regularly (monthly) 5. **Stay Updated**: Keep
dependencies updated

**Good Examples**:

```bash
/security-audit "authentication-flow"
/security-audit "api-endpoints --severity=high"
/security-audit "data-handling --compliance=gdpr"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/security-audit.md - **Migrated**:
2025-11-13T20:33:10.686743Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
