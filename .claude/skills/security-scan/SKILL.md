---
"name": "security-scan"
"description": "command-spec yaml command-spec: id: security-scan name: Security Scan version: 1.0.0 description: Execute comprehensive security vulnerability scan category: infrastructure priority: P0 agent: securi"
---

# Security Scan Command

**Execute comprehensive security vulnerability scan**

`command-spec yaml command-spec: id: security-scan name: Security Scan version: 1.0.0 description: Execute comprehensive security vulnerability scan category: infrastructure priority: P0 agent: security-operations-specialist parameters: - name: scope type: string required: false description: Scan scope (full/quick/targeted) - name: severity type: string required: false description: Minimum severity (critical/high/medium/low) usage: /security-scan [scope] [severity] examples: - usage: /security-scan full description: Comprehensive security assessment - usage: /security-scan full critical description: Scan for critical vulnerabilities only quality_gates: - Scan completed successfully - All critical issues identified - Remediation guidance provided - Compliance validated related_commands:`

## Overview

Comprehensive security scanning with vulnerability detection and remediation guidance.

## Parameters

### scope - **Type**: string - **Required**: False - **Description**: Scan scope

(full/quick/targeted)

### severity - **Type**: string - **Required**: False - **Description**: Minimum severity

(critical/high/medium/low)

## Workflow

1. Initialize scan 2. Execute vulnerability detection 3. Analyze findings 4. Prioritize vulnerabilities
  5. Generate security report

## Examples

### Full Security Scan

```bash
/security-scan full
```

Comprehensive security assessment

### Critical Vulnerabilities Only

```bash
/security-scan full critical
```

Scan for critical vulnerabilities only

## Quality Gates

- Scan completed successfully - All critical issues identified - Remediation guidance provided -
  Compliance validated

## Best Practices

1. Run security scans regularly 2. Address critical vulnerabilities immediately 3. Track vulnerability
  trends 4. Document remediation actions 5. Integrate with CI/CD

## Related Commands

- `/deploy` - Deployment command

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
