---
name: security-audit
description: Multi-agent security review with OWASP compliance, vulnerability assessment, and comprehensive threat analysis
argument-hint: [SCOPE]
allowed-tools: Task, Read, Grep, Glob, Bash, WebFetch
version: 1.0.0
category: developer-experience
classification: SECURITY & COMPLIANCE
operational-authority: Multi-Agent Security Analysis + Threat Modeling
mission-type: Comprehensive Security Audit with OWASP Compliance
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: VULNERABILITY REPORT + OWASP COMPLIANCE + REMEDIATION PLAN
requires-user-input: false
interactive: false
estimated-duration: 10-30 minutes
success-metrics: Zero critical vulnerabilities, OWASP compliance, security best practices followed
quality-gates: Vulnerability severity assessment, OWASP Top 10 compliance, remediation validation
---

## Core Workflow

When `/security-audit` is invoked with optional "$ARGS" (scope like "apps/prismatic_web" or "all"):

### Step 1: Determine Scope
- Default: recently changed files (`git diff --name-only HEAD~10 -- '*.ex'`)
- If $ARGS specifies a path: scan that directory
- If $ARGS is "all": scan all lib/ directories

### Step 2: SEAL Doctrine Scan
Run these checks in parallel using Grep:
- **SQL Injection**: `fragment(".*#\{` in Ecto queries
- **Hardcoded Secrets**: patterns like `api_key = "sk-`, `password = "`, `token = "`
- **Code Eval**: `Code.eval_string`, `Code.eval_quoted` with user input
- **Command Injection**: `System.cmd` with interpolated user input

### Step 3: ZERO Doctrine Scan
- **Bare Rescue**: `rescue _ ->` or `rescue _e ->` without specific exception
- **Unsafe Atoms**: `String.to_atom` (should be `String.to_existing_atom`)
- **Unsafe Binary**: `:erlang.binary_to_term` without `[:safe]`

### Step 4: Dependency Audit
```bash
mix hex.audit 2>&1 | head -20
```

### Step 5: Authentication/Authorization Check
- Grep for routes without authentication plugs
- Check for missing CSRF protection
- Look for open admin endpoints

### Step 6: Report
Output findings grouped by severity:
- CRITICAL: SQL injection, hardcoded secrets, code eval
- HIGH: bare rescue, unsafe atoms, missing auth
- MEDIUM: dependency vulnerabilities
- LOW: style issues

Include file:line references and fix suggestions for each finding.

### Example 2: API Endpoint Security
```bash
/security-audit "api-endpoints"
```

**Findings**:

**OWASP Top 10 Compliance**:
- ✅ A01 (Access Control): 95% compliant
- ❌ A02 (Crypto): 60% compliant - Missing TLS on some endpoints
- ✅ A03 (Injection): 100% compliant - Ecto parameterized queries
- ⚠️ A05 (Misconfiguration): 75% compliant - Missing security headers
- ❌ A09 (Logging): 40% compliant - Insufficient security logging

**Recommendations**:
1. Enable HTTPS on all API endpoints
2. Add security headers (CSP, X-Frame-Options, etc.)
3. Implement comprehensive security logging
4. Add rate limiting
5. Implement API key rotation

---

### Example 3: Data Handling Audit
```bash
/security-audit "osint-data-handling"
```

**Privacy & Compliance**:
- ✅ GDPR Article 6 lawful basis documented
- ✅ Data minimization applied
- ⚠️ Retention policy needs implementation
- ❌ Missing right to erasure implementation
- ✅ Encryption at rest for sensitive data

**Vulnerabilities**:
- PII in application logs (Medium)
- Insufficient access controls on OSINT data (High)
- No audit trail for data access (Medium)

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

- **Threat Modeling**: 2-5s
- **Agent Discovery**: <500ms
- **Vulnerability Scanning**: 10-30s
- **Code Analysis**: 5-15s
- **Compliance Check**: 5-10s
- **Total**: 22-60s

## Related Commands

- `/security-audit` → `/fix` (remediate vulnerabilities)
- `/code` → `/security-audit` (implement then audit)
- `/security-audit` → `/test` (add security tests)
- `/refactor` → `/security-audit` (ensure secure refactoring)

## Configuration

```bash
/security-audit "scope" --standard=owasp --severity=high --compliance=gdpr
```

**Flags**:
- `--standard=[owasp|cwe|all]` - Security standard
- `--severity=[critical|high|medium|low|all]` - Minimum severity
- `--compliance=[gdpr|hipaa|pci|all]` - Compliance requirements
- `--report-format=[markdown|json|pdf]` - Report format

## Tips for Best Results

1. **Scope Wisely**: Start with high-risk areas (auth, payment, PII)
2. **Act Immediately**: Fix critical/high severity issues immediately
3. **Test Fixes**: Validate all security fixes with tests
4. **Regular Audits**: Run security audits regularly (monthly)
5. **Stay Updated**: Keep dependencies updated

**Good Examples**:
```bash
/security-audit "authentication-flow"
/security-audit "api-endpoints --severity=high"
/security-audit "data-handling --compliance=gdpr"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
