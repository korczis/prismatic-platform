+++
title = "OWASP"
weight = 46
[extra]
category = "security"
description = "Open Web Application Security Project providing security standards and tools"
related_terms = ["penetration-testing", "vulnerability-assessment", "rbac", "rate-limiting", "tls", "compliance-framework"]
+++

## Definition

OWASP (Open Web Application Security Project) is a nonprofit foundation dedicated to improving the security of software through freely available standards, tools, documentation, and community-driven research. Founded in 2001, OWASP produces the most widely referenced security resources in the industry, including the OWASP Top 10 -- a periodically updated list of the most critical web application security risks -- along with the Application Security Verification Standard (ASVS), the Web Security Testing Guide (WSTG), and numerous open-source security tools. OWASP operates through local chapters worldwide, with contributions from thousands of security professionals who develop and maintain its projects under open-source licenses.

The significance of OWASP extends beyond its individual publications. It has become the de facto common language for application security discussions, referenced by regulatory frameworks (PCI DSS, SOC 2, GDPR technical measures), enterprise security policies, and security tool vendors alike. When organizations say they are "OWASP compliant," they typically mean they have addressed the risks enumerated in the Top 10 and follow the testing methodologies prescribed in the WSTG.

## Overview

OWASP organizes its work into flagship projects, lab projects, and incubator projects, each maintained by dedicated project leaders and community contributors. The flagship projects represent the most mature and widely adopted resources, having undergone extensive peer review and real-world validation across thousands of organizations.

The foundation's governance model ensures that all output remains vendor-neutral -- no commercial tool or service receives preferential treatment. This neutrality has made OWASP the trusted reference for regulators, auditors, and security teams who need objective criteria for evaluating application security without commercial bias.

OWASP's methodology is fundamentally risk-based rather than vulnerability-based. The Top 10 categories are determined by analyzing reported vulnerability data weighted by exploitability, prevalence, detectability, and business impact. This means the list reflects real-world risk rather than theoretical vulnerability severity, making it immediately actionable for engineering and security teams prioritizing remediation efforts.

## Technical Details

### OWASP Top 10 (2021 Edition)

The current Top 10 reflects significant shifts from previous editions, consolidating some categories and introducing new ones based on evolving threat landscapes:

| Rank | Category | Description | Phoenix/Elixir Relevance |
|------|----------|-------------|--------------------------|
| A01 | Broken Access Control | Unauthorized access to resources | RBAC plugs, authorization checks |
| A02 | Cryptographic Failures | Sensitive data exposure | TLS configuration, secret management |
| A03 | Injection | SQL, NoSQL, LDAP, OS command injection | Ecto parameterized queries |
| A04 | Insecure Design | Missing or ineffective security controls | Threat modeling, secure architecture |
| A05 | Security Misconfiguration | Default configs, open cloud storage | Production config hardening |
| A06 | Vulnerable Components | Using components with known vulnerabilities | `mix audit`, dependency scanning |
| A07 | Authentication Failures | Broken authentication mechanisms | Session management, token validation |
| A08 | Software and Data Integrity | Untrusted deserialization, CI/CD attacks | Release verification, supply chain |
| A09 | Security Logging Failures | Insufficient logging and monitoring | Structured logging, audit trails |
| A10 | Server-Side Request Forgery | Server making unvalidated external requests | URL validation, allowlisting |

### Application Security Verification Standard (ASVS)

ASVS defines three verification levels with increasing rigor:

| Level | Target | Typical Application | Verification Depth |
|-------|--------|--------------------|--------------------|
| **L1** | All applications | Standard web apps | Automated + basic manual testing |
| **L2** | Sensitive applications | Financial, healthcare, PII-handling | L1 + thorough manual testing |
| **L3** | Critical applications | Infrastructure, military, safety-critical | L2 + source code review + architecture analysis |

ASVS organizes requirements into 14 chapters covering authentication, session management, access control, validation, cryptography, error handling, data protection, communications, HTTP security, malicious code, business logic, files, API, and configuration.

### Web Security Testing Guide (WSTG)

The WSTG provides step-by-step procedures for testing each OWASP category:

```
Testing Methodology Flow:
1. Information Gathering (WSTG-INFO)
   |-- Fingerprint web server, frameworks, technologies
   |-- Map application architecture and entry points

2. Configuration and Deployment Management (WSTG-CONF)
   |-- Test network configuration, platform configuration
   |-- Test file extensions handling, backup files

3. Identity Management (WSTG-IDNT)
   |-- Test role definitions, user registration
   |-- Test account provisioning, enumeration

4. Authentication Testing (WSTG-ATHN)
   |-- Test credentials transport, default credentials
   |-- Test lockout, bypass, password change, MFA

5. Authorization Testing (WSTG-ATHZ)
   |-- Test directory traversal, privilege escalation
   |-- Test IDOR, business logic authorization

6. Session Management (WSTG-SESS)
   |-- Test session management schema, cookies
   |-- Test session fixation, CSRF, logout

7. Input Validation (WSTG-INPV)
   |-- Test XSS, injection (SQL, LDAP, XML, SSI)
   |-- Test code injection, command injection
```

## Implementation in Prismatic Platform

The Prismatic Platform's security posture is built around OWASP guidelines across all web-facing components, with both preventive controls and active monitoring:

```elixir
defmodule PrismaticWeb.Security.OWASPCompliance do
  @moduledoc """
  OWASP Top 10 compliance mapping for the Prismatic Platform.
  Each control maps to specific OWASP categories and ASVS requirements.
  """

  @type control :: %{
    owasp_category: String.t(),
    asvs_requirement: String.t(),
    implementation: module(),
    verification: :automated | :manual | :both,
    status: :compliant | :partial | :non_compliant
  }

  @spec compliance_matrix() :: [control()]
  def compliance_matrix do
    [
      %{
        owasp_category: "A01:2021 - Broken Access Control",
        asvs_requirement: "V4 - Access Control",
        implementation: PrismaticWeb.Plugs.RequireAdmin,
        verification: :automated,
        status: :compliant
      },
      %{
        owasp_category: "A03:2021 - Injection",
        asvs_requirement: "V5 - Validation, Sanitization, Encoding",
        implementation: Ecto.Query,
        verification: :automated,
        status: :compliant
      },
      %{
        owasp_category: "A05:2021 - Security Misconfiguration",
        asvs_requirement: "V14 - Configuration",
        implementation: PrismaticWeb.Plugs.SecureHeaders,
        verification: :automated,
        status: :compliant
      },
      %{
        owasp_category: "A07:2021 - Authentication Failures",
        asvs_requirement: "V2 - Authentication",
        implementation: PrismaticWeb.Plugs.APIAuth,
        verification: :both,
        status: :compliant
      },
      %{
        owasp_category: "A09:2021 - Security Logging Failures",
        asvs_requirement: "V7 - Error Handling and Logging",
        implementation: PrismaticWeb.Plugs.AuditLogger,
        verification: :automated,
        status: :compliant
      }
    ]
  end
end
```

**A01 - Broken Access Control**: RBAC authorization plugs enforce role-based access on every route. The `RequireAdmin` plug protects administrative routes. LiveView mounts verify session authentication before rendering sensitive data.

**A03 - Injection**: Ecto's parameterized queries prevent SQL injection by construction. All database queries pass through Ecto's query builder, which separates query structure from user-supplied values at the protocol level.

**A05 - Security Misconfiguration**: The `put_secure_browser_headers` plug sets Content-Security-Policy, X-Frame-Options, X-Content-Type-Options, and other security headers. Production configuration disables debug endpoints and error detail exposure.

**A07 - Authentication Failures**: Bearer token authentication with configurable expiration, rate limiting on authentication endpoints to prevent credential stuffing, and session management with secure cookie attributes (HttpOnly, Secure, SameSite).

**A09 - Security Logging Failures**: Structured JSON logging with request metadata, authentication events, and authorization decisions. The audit logger creates immutable records of administrative actions for forensic analysis.

### Perimeter OWASP Assessment

Prismatic Perimeter's security rating engine evaluates external assets against OWASP criteria, incorporating OWASP risks into the A-F security grade calculation:

```elixir
defmodule PrismaticPerimeter.Rating.OWASPFactor do
  @spec assess(String.t()) :: {:ok, float()} | {:error, term()}
  def assess(domain) do
    checks = [
      {:security_headers, check_security_headers(domain)},
      {:tls_configuration, check_tls_configuration(domain)},
      {:cookie_security, check_cookie_security(domain)},
      {:cors_policy, check_cors_policy(domain)},
      {:content_security_policy, check_csp(domain)}
    ]

    score = calculate_weighted_score(checks)
    {:ok, score}
  end
end
```

### Color-Team OWASP Integration

The Red Team generates adversarial scenarios based on the OWASP testing guide taxonomy. Each of the 329 entries in the Red Team's attack taxonomy maps to one or more OWASP categories, ensuring comprehensive coverage of known web application security risks. Blue Team defensive posture assessments reference OWASP ASVS requirements as verification criteria.

## Comparison with Alternatives

| Standard | Scope | Update Frequency | Enforcement | Cost |
|----------|-------|------------------|-------------|------|
| **OWASP Top 10** | Web application risks | Every 3-4 years | Voluntary / regulatory reference | Free |
| **SANS Top 25 (CWE)** | Software weakness enumeration | Annual | Voluntary | Free |
| **NIST SP 800-53** | Federal information systems | Continuous | Mandatory (US federal) | Free |
| **PCI DSS** | Payment card data | Every 3 years | Mandatory (card processors) | Assessment costs |
| **ISO 27001** | Information security management | Periodic revision | Voluntary certification | Certification costs |
| **SOC 2** | Service organization controls | Annual audit | Market-driven requirement | Audit costs |

OWASP is unique in being completely free, community-driven, and focused specifically on application-layer security rather than organizational or infrastructure controls. It complements broader standards like NIST and ISO by providing detailed technical guidance that those frameworks reference but do not themselves specify.

## Best Practices

**Risk-Based Prioritization**: Address OWASP categories in order of risk to your specific application. A public-facing API serving financial data should prioritize A01 (Access Control) and A02 (Cryptographic Failures) over A10 (SSRF) if the application makes no outbound requests.

**Defense in Depth**: Never rely on a single control for any OWASP category. Injection prevention should combine parameterized queries, input validation, output encoding, and least-privilege database accounts. Each layer catches what the previous layer misses.

**Automated Verification**: Integrate OWASP ZAP or similar DAST tools into CI/CD pipelines for continuous security regression testing. Static analysis tools (SAST) like Sobelow for Elixir catch common security patterns at compile time.

**Security Headers as Code**: Define security headers in plug pipelines rather than web server configuration. This keeps security controls version-controlled, testable, and consistent across environments.

**Dependency Scanning**: Run `mix audit` regularly to check for known vulnerabilities in Hex dependencies. The OWASP Dependency-Check tool provides broader coverage across ecosystems.

**Threat Modeling**: Before implementing features, perform lightweight threat modeling using OWASP's STRIDE or PASTA methodologies to identify security requirements proactively rather than reactively.

## Use Cases

**Regulatory Compliance**: Organizations subject to PCI DSS, HIPAA, or GDPR reference OWASP standards as evidence of technical security controls. An OWASP-aligned security program satisfies the technical requirement component of these regulations.

**Security Rating Assessment**: Prismatic Perimeter uses OWASP criteria when evaluating external attack surfaces, checking for security header presence, TLS configuration quality, and known vulnerability exposure.

**Penetration Testing Scope**: OWASP WSTG provides the methodology and test case catalog for authorized penetration testing engagements, ensuring comprehensive and reproducible security assessments.

**Developer Training**: OWASP's WebGoat and Juice Shop provide hands-on vulnerable applications for training developers to recognize and prevent common security flaws in their own code.

**Supply Chain Security**: OWASP's Software Component Verification Standard (SCVS) and CycloneDX SBOM format address A08 (Software and Data Integrity) through systematic dependency verification.

## Related Concepts

- [Penetration Testing](@/glossary/penetration-testing.md) - Security testing methodology guided by OWASP standards
- [Vulnerability Assessment](@/glossary/vulnerability-assessment.md) - Evaluation process using OWASP risk categories
- [RBAC](@/glossary/rbac.md) - Access control addressing OWASP broken access control risk
- [Rate Limiting](@/glossary/rate-limiting.md) - Protection against OWASP brute force and DoS risks
- [Compliance Framework](@/glossary/compliance-framework.md) - Regulatory standards that reference OWASP guidelines
- [Red Team](@/glossary/red-team.md) - Adversarial simulation using OWASP testing taxonomy
- [TLS](@/glossary/tls.md) - Transport security addressing OWASP cryptographic failures

## See Also

- [Architecture](@/architecture/_index.md) - Platform security architecture
- [Technologies](@/technologies/_index.md) - Security tooling and frameworks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)