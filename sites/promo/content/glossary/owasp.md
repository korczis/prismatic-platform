+++
title = "OWASP"
weight = 46
[extra]
category = "security"
description = "Open Web Application Security Project providing security standards and tools"
related_terms = ["penetration-testing", "vulnerability-assessment", "rbac", "rate-limiting", "tls", "compliance-framework"]
+++

## Definition

OWASP (Open Web Application Security Project) is a nonprofit foundation that produces freely available standards, tools, and documentation for web application security. The OWASP Top 10 is the most widely referenced list of critical web application security risks, covering injection, broken authentication, sensitive data exposure, XML external entities, broken access control, security misconfiguration, cross-site scripting, insecure deserialization, vulnerable components, and insufficient logging. OWASP also maintains testing guides, code review guides, and security verification standards (ASVS).

## Context in Prismatic

The Prismatic Platform's security posture is built around OWASP guidelines across all web-facing components. Phoenix's built-in protections address many OWASP Top 10 risks: Ecto parameterized queries prevent injection, CSRF tokens protect form submissions, and Content Security Policy headers mitigate XSS. The Hawkeye Security & Compliance milestone (MS-6251342) explicitly targets OWASP compliance. Prismatic Perimeter's security rating engine evaluates external assets against OWASP criteria, and the Color-Team Red Team generates adversarial scenarios based on the OWASP testing guide taxonomy.

## Key Characteristics

- **Top 10 Risk List**: Industry-standard categorization of critical web application security vulnerabilities
- **Testing Methodology**: Comprehensive testing guide covering manual and automated security assessment
- **ASVS Standard**: Application Security Verification Standard for tiered security requirements
- **Community Driven**: Open-source tools, cheat sheets, and documentation maintained by global contributors

## Related Terms

- [Penetration Testing](@/glossary/penetration-testing.md) - Security testing methodology guided by OWASP standards
- [Vulnerability Assessment](@/glossary/vulnerability-assessment.md) - Evaluation process using OWASP risk categories
- [RBAC](@/glossary/rbac.md) - Access control addressing OWASP broken access control risk
- [Rate Limiting](@/glossary/rate-limiting.md) - Protection against OWASP brute force and DoS risks
- [Compliance Framework](@/glossary/compliance-framework.md) - Regulatory standards that reference OWASP guidelines

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
