# Security Domain Knowledge Base

**Version**: 1.0.0 **Generated**: 2025-12-15 **Domain**: Security & Compliance **Total Agents**: 10
specialized security agents **Coverage**: Application security, penetration testing, cloud security,
compliance **Maintainer**: Security Operations Team

## Knowledge Base Specification

`knowledge-spec yaml id: "security-domain-knowledge" version: "1.0.0" type: "knowledge_base" category: "security_operations" auto_index: true searchable: true extractable: true mycelial_connected: true compliance_frameworks: - OWASP Top 10 - CWE/SANS Top 25 - NIST Cybersecurity Framework - ISO 27001`

---

## Security Domain Overview

The Security Domain provides comprehensive security capabilities across application security,
infrastructure protection, penetration testing, and compliance validation. With **10 specialized
agents**, the domain covers the full security lifecycle from threat modeling through remediation.

```
┌─────────────────────────────────────────────────────────────────┐
│                    SECURITY DOMAIN ECOSYSTEM                     │
│                      10 Specialized Agents                       │
├─────────────────────────────────────────────────────────────────┤
│  APPLICATION SECURITY  │  INFRASTRUCTURE SECURITY                │
│  ───────────────────── │  ────────────────────────               │
│  • Web App Security    │  • Cloud Security                       │
│  • Mobile Security     │  • Network Security                     │
│  • API Security        │  • Wireless Security                    │
│                        │                                          │
├─────────────────────────────────────────────────────────────────┤
│  OFFENSIVE SECURITY    │  DEFENSIVE SECURITY                     │
│  ───────────────────── │  ────────────────────────               │
│  • Penetration Testing │  • Security Auditing                    │
│  • Vuln Scanning       │  • Security Operations                  │
│  • Threat Simulation   │  • Incident Response                    │
│                        │                                          │
├─────────────────────────────────────────────────────────────────┤
│  SECRETS & COMPLIANCE  │  MONITORING & DETECTION                 │
│  ───────────────────── │  ────────────────────────               │
│  • Secrets Management  │  • Threat Detection                     │
│  • Access Control      │  • Anomaly Detection                    │
│  • Compliance Checks   │  • Security Logging                     │
└─────────────────────────────────────────────────────────────────┘
```

---

## Core Security Agents (10 Total)

### Application Security (3 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**web-application-security-specialist** | Web app vulnerabilities | XSS, CSRF, SQLi, authentication
flaws | | **mobile-security-specialist** | Mobile app security | iOS/Android security, secure
storage, API security | | **api-security-specialist** | API security patterns | OAuth/JWT, rate
limiting, input validation |

### Infrastructure Security (3 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**cloud-security-specialist** | Cloud security posture | IAM, encryption, compliance, cloud-native
security | | **network-security-specialist** | Network protection | Firewall rules, network
segmentation, traffic analysis | | **wireless-security-specialist** | Wireless security | Wi-Fi
security, encryption protocols, rogue AP detection |

### Offensive Security (2 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**penetration-testing-specialist** | Ethical hacking | Vulnerability exploitation, attack
simulation, reporting | | **vulnerability-scanning-specialist** | Automated scanning | CVE
detection, patch management, risk scoring |

### Defensive Security (2 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**security-audit-specialist** | Security auditing | Code review, configuration audit, compliance
validation | | **security-operations-specialist** | SecOps | Incident response, threat hunting,
security monitoring |

### Secrets Management (1 agent)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**secrets-management-specialist** | Secrets protection | Vault integration, secret rotation,
environment security |

---

## Security Methodologies

### OWASP Top 10 Coverage

**Complete coverage across all 10 OWASP categories:**

1. **Broken Access Control** - Agent: web-application-security-specialist - Patterns: Role-based
access, attribute-based access, least privilege - Tools: Phoenix.Token, Guardian, custom policies

2. **Cryptographic Failures** - Agent: secrets-management-specialist - Patterns: Encryption at
rest/transit, key management, hashing - Tools: Comeonin, Vault, TLS/SSL

3. **Injection** - Agent: web-application-security-specialist - Patterns: Parameterized queries,
input sanitization, CSP - Tools: Ecto safe queries, HTML sanitization, SQL injection prevention

4. **Insecure Design** - Agent: security-audit-specialist - Patterns: Threat modeling, secure
architecture, defense in depth - Tools: Threat Dragon, STRIDE methodology

5. **Security Misconfiguration** - Agent: cloud-security-specialist - Patterns: Secure defaults,
configuration management, hardening - Tools: Config validation, environment checks, security headers

6. **Vulnerable Components** - Agent: vulnerability-scanning-specialist - Patterns: Dependency
scanning, patch management, SCA - Tools: mix audit, Dependabot, Trivy

7. **Authentication Failures** - Agent: web-application-security-specialist - Patterns: MFA, session
management, credential security - Tools: Guardian, Pow, Phx.Gen.Auth

8. **Software and Data Integrity** - Agent: security-operations-specialist - Patterns: Code signing,
supply chain security, CI/CD security - Tools: Git signing, artifact verification, SLSA compliance

9. **Security Logging Failures** - Agent: security-operations-specialist - Patterns: Comprehensive
logging, log protection, monitoring - Tools: Logger, Telemetry, centralized logging

10. **Server-Side Request Forgery (SSRF)** - Agent: web-application-security-specialist - Patterns:
URL validation, network restrictions, allowlists - Tools: URI parsing, network policies, proxy
restrictions

---

## Security Testing Workflows

### Pre-commit Security Checks

```yaml
workflow: pre_commit_security
stages:
  - secrets_scanning:
      agent: secrets-management-specialist
      checks:
        - No hardcoded credentials
        - No API keys in code
        - No private keys committed
      tools: [git-secrets, trufflehog]

  - code_security_analysis:
      agent: security-audit-specialist
      checks:
        - Sobelow security analysis
        - Credo security rules
        - Custom security patterns
      tools: [sobelow, credo --strict]

  - dependency_scanning:
      agent: vulnerability-scanning-specialist
      checks:
        - mix audit for vulnerabilities
        - Outdated dependency detection
        - License compliance
      tools: [mix audit, mix hex.outdated]
```

### Penetration Testing Workflow

```yaml
workflow: penetration_testing
coordinator: penetration-testing-specialist
phases:
  - reconnaissance:
      duration: 2-4 hours
      activities:
        - Target enumeration
        - Service discovery
        - Technology fingerprinting
      tools: [nmap, whatweb, wappalyzer]

  - vulnerability_assessment:
      duration: 4-8 hours
      activities:
        - Automated scanning
        - Manual testing
        - Business logic review
      tools: [burp suite, zap, custom scripts]

  - exploitation:
      duration: 4-8 hours
      activities:
        - Proof of concept development
        - Impact demonstration
        - Privilege escalation
      constraints: [authorized only, no data damage]

  - reporting:
      duration: 4-6 hours
      deliverables:
        - Executive summary
        - Technical findings
        - Remediation roadmap
      format: [markdown, pdf, CVSS scoring]
```

### Security Audit Workflow

```yaml
workflow: comprehensive_security_audit
coordinator: security-audit-specialist
scope: entire_platform
duration: 2-3 days
phases:
  - code_review:
      agents: [security-audit-specialist, web-application-security-specialist]
      focus: [authentication, authorization, input validation, crypto]
      coverage: 100% of security-critical code

  - configuration_audit:
      agents: [cloud-security-specialist, network-security-specialist]
      focus: [infrastructure, network, cloud services]
      checklist: [CIS benchmarks, security baselines]

  - compliance_validation:
      agents: [security-audit-specialist]
      frameworks: [OWASP, NIST, ISO 27001]
      deliverable: compliance_report.md

  - remediation_planning:
      coordinator: security-operations-specialist
      output: prioritized_remediation_roadmap
      format: [risk scoring, timeline, resource allocation]
```

---

## Security Patterns Library

### Authentication Patterns

**Pattern: Multi-Factor Authentication (MFA)**

```elixir
# Location: apps/prismatic_web/lib/prismatic_web/authentication/mfa.ex
# Pattern: TOTP-based MFA with backup codes

defmodule PrismaticWeb.Authentication.MFA do
  @moduledoc """
  Multi-factor authentication using TOTP and backup codes.

  Security Features:
  - Time-based one-time passwords (RFC 6238)
  - Backup code generation and validation
  - Rate limiting on verification attempts
  - Secure secret storage in encrypted fields
  """

  def enable_mfa(user) do
    secret = generate_totp_secret()
    backup_codes = generate_backup_codes()

    # Store encrypted in database
    user
    |> change_mfa_settings(%{
      mfa_enabled: true,
      mfa_secret: encrypt(secret),
      backup_codes: encrypt(backup_codes)
    })
  end

  def verify_totp(user, code) do
    with {:ok, secret} <- decrypt_secret(user.mfa_secret),
         true <- valid_totp?(secret, code),
         :ok <- check_rate_limit(user) do
      :ok
    else
      _ -> {:error, :invalid_code}
    end
  end
end
```

**Pattern: Secure Session Management**

```elixir
# Location: apps/prismatic_web/lib/prismatic_web/authentication/session.ex
# Pattern: Secure, short-lived sessions with automatic renewal

defmodule PrismaticWeb.Authentication.Session do
  @session_ttl :timer.hours(2)
  @renewal_threshold :timer.minutes(15)

  def create_session(user) do
    token = generate_secure_token()

    %Session{
      user_id: user.id,
      token: hash_token(token),
      expires_at: DateTime.add(DateTime.utc_now(), @session_ttl, :millisecond),
      ip_address: get_client_ip(),
      user_agent: get_user_agent()
    }
    |> Repo.insert()

    # Return unhashed token to client (only time it's visible)
    {:ok, token}
  end

  def verify_session(token) do
    with {:ok, session} <- find_session(hash_token(token)),
         :ok <- validate_expiry(session),
         :ok <- validate_ip(session),
         :ok <- check_renewal(session) do
      {:ok, session}
    end
  end
end
```

### Authorization Patterns

**Pattern: Policy-Based Authorization**

```elixir
# Location: apps/prismatic/lib/prismatic/authorization/policy.ex
# Pattern: Attribute-based access control (ABAC)

defmodule Prismatic.Authorization.Policy do
  @moduledoc """
  Policy-based authorization using ABAC pattern.

  Policies are composable, testable, and centralized.
  """

  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.Authorization.Policy

      def authorize(action, user, resource) do
        case policy(action, user, resource) do
          :allow -> :ok
          :deny -> {:error, :unauthorized}
          {:deny, reason} -> {:error, reason}
        end
      end
    end
  end

  @callback policy(atom(), User.t(), term()) :: :allow | :deny | {:deny, term()}
end

# Example: Document policy
defmodule Prismatic.Documents.Policy do
  use Prismatic.Authorization.Policy

  def policy(:read, user, document) do
    cond do
      document.public? -> :allow
      document.owner_id == user.id -> :allow
      document.id in user.shared_document_ids -> :allow
      user.role == :admin -> :allow
      true -> {:deny, :insufficient_permissions}
    end
  end

  def policy(:write, user, document) do
    cond do
      document.owner_id == user.id -> :allow
      user.role == :admin -> :allow
      true -> {:deny, :not_document_owner}
    end
  end
end
```

### Input Validation Patterns

**Pattern: Comprehensive Input Validation**

```elixir
# Location: apps/prismatic/lib/prismatic/validation/input_validator.ex
# Pattern: Multi-layer validation with sanitization

defmodule Prismatic.Validation.InputValidator do
  import Ecto.Changeset

  def validate_user_input(changeset, field, opts \\ []) do
    changeset
    |> validate_required([field])
    |> validate_length(field, opts)
    |> validate_format(field, ~r/^[a-zA-Z0-9\s\-_]+$/,
         message: "contains invalid characters")
    |> sanitize_html(field)
    |> validate_no_sql_injection(field)
    |> validate_no_xss(field)
  end

  defp sanitize_html(changeset, field) do
    update_change(changeset, field, fn value ->
      HtmlSanitizeEx.basic_html(value)
    end)
  end

  defp validate_no_sql_injection(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if Regex.match?(~r/(SELECT|INSERT|UPDATE|DELETE|DROP)/i, value) do
        [{field, "contains potentially dangerous SQL keywords"}]
      else
        []
      end
    end)
  end
end
```

### Secrets Management Patterns

**Pattern: Vault Integration**

```elixir
# Location: apps/prismatic/lib/prismatic/secrets/vault.ex
# Pattern: HashiCorp Vault integration for secrets

defmodule Prismatic.Secrets.Vault do
  @moduledoc """
  Secure secrets management using HashiCorp Vault.

  Features:
  - Dynamic secret generation
  - Automatic secret rotation
  - Audit logging
  - Lease management
  """

  def get_database_credentials do
    with {:ok, lease} <- Vault.read("database/creds/prismatic"),
         :ok <- schedule_renewal(lease) do
      {:ok, %{
        username: lease.data.username,
        password: lease.data.password,
        lease_id: lease.lease_id,
        lease_duration: lease.lease_duration
      }}
    end
  end

  def get_api_key(service) do
    case Vault.read("secret/data/api_keys/#{service}") do
      {:ok, secret} -> {:ok, secret.data.data.key}
      error -> error
    end
  end

  defp schedule_renewal(lease) do
    # Renew at 50% of lease duration
    renewal_time = div(lease.lease_duration, 2) * 1000
    Process.send_after(self(), {:renew_lease, lease.lease_id}, renewal_time)
    :ok
  end
end
```

---

## Security Testing Patterns

### Automated Security Testing

**Pattern: Security Test Suite**

```elixir
# Location: apps/prismatic_web/test/security/
# Pattern: Comprehensive security test coverage

defmodule PrismaticWeb.SecurityTest do
  use PrismaticWeb.ConnCase

  describe "authentication security" do
    test "rejects requests without authentication", %{conn: conn} do
      conn = get(conn, ~p"/api/users")
      assert json_response(conn, 401)
    end

    test "rejects expired tokens", %{conn: conn} do
      expired_token = create_expired_token()
      conn = put_req_header(conn, "authorization", "Bearer #{expired_token}")
      conn = get(conn, ~p"/api/users")
      assert json_response(conn, 401)
    end

    test "rejects tampered tokens", %{conn: conn} do
      token = create_valid_token()
      tampered = String.reverse(token)
      conn = put_req_header(conn, "authorization", "Bearer #{tampered}")
      conn = get(conn, ~p"/api/users")
      assert json_response(conn, 401)
    end
  end

  describe "authorization security" do
    test "prevents privilege escalation", %{conn: conn} do
      user = create_user(role: :user)
      conn = authenticate_as(conn, user)

      # Attempt to access admin-only endpoint
      conn = get(conn, ~p"/api/admin/users")
      assert json_response(conn, 403)
    end

    test "prevents horizontal privilege escalation", %{conn: conn} do
      user1 = create_user()
      user2 = create_user()
      conn = authenticate_as(conn, user1)

      # Attempt to access another user's data
      conn = get(conn, ~p"/api/users/#{user2.id}")
      assert json_response(conn, 403)
    end
  end

  describe "input validation security" do
    test "prevents SQL injection", %{conn: conn} do
      conn = authenticate_as(conn, create_admin())

      # Attempt SQL injection
      conn = get(conn, ~p"/api/users?name=admin' OR '1'='1")
      assert json_response(conn, 400)
    end

    test "prevents XSS attacks", %{conn: conn} do
      conn = authenticate_as(conn, create_user())

      xss_payload = "<script>alert('xss')</script>"
      conn = post(conn, ~p"/api/comments", %{text: xss_payload})

      # Verify response is sanitized
      assert response = json_response(conn, 201)
      refute response["text"] =~ "<script>"
    end
  end
end
```

---

## Agent Integration Points

### Security Agent Coordination

```yaml
coordination_patterns:
  web_security_audit:
    coordinator: security-audit-specialist
    participants:
      - web-application-security-specialist
      - penetration-testing-specialist
      - vulnerability-scanning-specialist
    workflow:
      - Static analysis (security-audit)
      - Dynamic testing (penetration-testing)
      - Automated scanning (vulnerability-scanning)
      - Remediation validation (web-application-security)

  cloud_security_review:
    coordinator: cloud-security-specialist
    participants:
      - network-security-specialist
      - secrets-management-specialist
      - security-operations-specialist
    workflow:
      - Infrastructure audit (cloud-security)
      - Network configuration (network-security)
      - Secrets audit (secrets-management)
      - Monitoring setup (security-operations)

  incident_response:
    coordinator: security-operations-specialist
    participants:
      - penetration-testing-specialist
      - vulnerability-scanning-specialist
      - network-security-specialist
    workflow:
      - Incident detection (security-operations)
      - Impact assessment (penetration-testing)
      - Vulnerability analysis (vulnerability-scanning)
      - Network isolation (network-security)
```

---

## AIAD Integration

### Security Commands

```yaml
commands:
  /security-audit:
    agent: security-audit-specialist
    scope: comprehensive_platform_audit
    deliverables: [audit_report, findings, remediation_plan]

  /pentest:
    agent: penetration-testing-specialist
    scope: authorized_security_testing
    requires: explicit_authorization

  /vuln-scan:
    agent: vulnerability-scanning-specialist
    scope: automated_vulnerability_detection
    frequency: daily

  /secrets-audit:
    agent: secrets-management-specialist
    scope: secrets_detection_and_validation
    critical: true
```

### Security Workflows

```yaml
workflows:
  - security-audit.workflow.md
  - penetration-testing.workflow.md
  - vulnerability-remediation.workflow.md
  - incident-response.workflow.md
  - compliance-validation.workflow.md
```

---

## Compliance Frameworks

### OWASP Compliance

```yaml
owasp_top_10_coverage:
  framework: "OWASP Top 10 2021"
  coverage: 100%
  validation: automated + manual
  agents:
    - web-application-security-specialist
    - security-audit-specialist
    - penetration-testing-specialist
```

### NIST Cybersecurity Framework

```yaml
nist_csf_coverage:
  identify:
    - Asset management
    - Risk assessment
    - Governance
  protect:
    - Access control
    - Data security
    - Protective technology
  detect:
    - Anomaly detection
    - Security monitoring
    - Continuous monitoring
  respond:
    - Incident response
    - Communications
    - Analysis
  recover:
    - Recovery planning
    - Improvements
    - Communications
```

---

## Best Practices

### Security Development Lifecycle

1. **Design Phase** - Threat modeling with security-audit-specialist - Security requirements
definition - Privacy by design principles

2. **Development Phase** - Secure coding guidelines - Code review with security focus -
Security-focused pair programming

3. **Testing Phase** - Automated security testing - Manual penetration testing - Security regression
testing

4. **Deployment Phase** - Security configuration validation - Secrets management verification -
Security monitoring setup

5. **Operations Phase** - Continuous monitoring - Incident response readiness - Regular security
audits

### Security Monitoring

```yaml
monitoring_strategy:
  real_time:
    - Failed authentication attempts
    - Privilege escalation attempts
    - Unusual API patterns
    - Database query anomalies

  periodic:
    - Dependency vulnerability scanning (daily)
    - Configuration drift detection (daily)
    - Access review (weekly)
    - Security audit (monthly)

  alerting:
    critical: immediate_notification
    high: within_15_minutes
    medium: within_1_hour
    low: daily_digest
```

---

## Mycelial Connections

### Cross-Domain Security Integration

```yaml
mycelial_integration:
  quality_domain:
    - Security rules in Credo
    - Sobelow integration in quality gates
    - Security test coverage requirements

  osint_domain:
    - Threat intelligence integration
    - Vulnerability research
    - Attack surface monitoring

  deployment_domain:
    - Secure CI/CD pipelines
    - Container security scanning
    - Infrastructure security validation

  architecture_domain:
    - Security architecture review
    - Secure design patterns
    - Defense in depth implementation
```

---

## Metrics & KPIs

### Security Metrics Dashboard

| Metric | Target | Current | Trend | |--------|--------|---------|-------| | Critical
Vulnerabilities | 0 | 0 | ✅ Stable | | High Vulnerabilities | < 5 | 2 | ✅ Improving | | Medium
Vulnerabilities | < 20 | 8 | ✅ Improving | | Security Test Coverage | > 80% | 85% | ✅ Above target |
| Secrets in Code | 0 | 0 | ✅ Stable | | OWASP Top 10 Coverage | 100% | 100% | ✅ Complete | | Time
to Patch Critical | < 24h | 18h | ✅ Within SLA | | Security Audit Frequency | Monthly | Monthly | ✅
On track |

---

## Quick Reference

### Security Commands

```bash
# Automated scanning
mix security.audit                    # Comprehensive security audit
mix sobelow --config                  # Sobelow security analysis
mix audit                             # Dependency vulnerability scan

# Agent-based security
/security-audit                       # Full platform security audit
/pentest --scope=web                  # Web application penetration test
/vuln-scan --critical-only            # Critical vulnerability scan
/secrets-audit                        # Secrets detection and validation

# Compliance
/compliance-check --framework=owasp   # OWASP compliance validation
/compliance-check --framework=nist    # NIST CSF validation
```

### Security Agent Contacts

| Need | Agent | Command | |------|-------|---------| | Web security review |
web-application-security-specialist | /security-audit --web | | Pentest |
penetration-testing-specialist | /pentest | | Cloud security | cloud-security-specialist |
/cloud-security-review | | Secrets leak | secrets-management-specialist | /secrets-audit | |
Security incident | security-operations-specialist | /incident-response |

---

**Classification**: Knowledge Base v1.0 **Domain**: Security Operations **Mycelial Status**:
CONNECTED **Last Updated**: 2025-12-15 **Maintained By**: Security Domain Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
