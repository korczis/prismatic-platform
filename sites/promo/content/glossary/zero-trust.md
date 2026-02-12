+++
title = "Zero Trust"
weight = 58
[extra]
category = "security"
description = "Security model requiring continuous verification of every access request"
related_terms = ["rbac", "tls", "oauth2", "penetration-testing", "easm", "attack-surface"]
+++

## Definition

Zero Trust is a security architecture model based on the principle of "never trust, always verify." Unlike perimeter-based security that trusts internal network traffic, Zero Trust requires continuous authentication, authorization, and validation for every access request regardless of origin. Every user, device, and network flow is treated as potentially hostile. The model enforces least-privilege access, micro-segmentation, and continuous monitoring to minimize blast radius from compromised credentials or lateral movement.

## Context in Prismatic

The Prismatic Platform implements Zero Trust principles across multiple layers. The RBAC system in prismatic_web enforces role-based access on every LiveView route and API endpoint. Prismatic API's authentication pipeline validates JWT tokens on every request through `PrismaticWeb.Plugs.APIAuth`. The Color-Team security agents model adversarial scenarios assuming Zero Trust posture. Prismatic Perimeter's EASM scanning evaluates external assets against Zero Trust compliance criteria as part of security rating calculations.

## Key Characteristics

- **Continuous Verification**: Every request is authenticated and authorized regardless of network position
- **Least Privilege Access**: Users and services receive minimum permissions required for their function
- **Micro-Segmentation**: Network and application boundaries limit blast radius of compromised components
- **Assume Breach Mentality**: Architecture designed assuming attackers are already inside the network

## Related Terms

- [RBAC](@/glossary/rbac.md) - Role-based access control implementing Zero Trust authorization
- [TLS](@/glossary/tls.md) - Transport encryption ensuring data confidentiality in transit
- [OAuth2](@/glossary/oauth2.md) - Authentication protocol enabling Zero Trust identity verification
- [EASM](@/glossary/easm.md) - External attack surface management monitoring Zero Trust compliance
- [Penetration Testing](@/glossary/penetration-testing.md) - Validation of Zero Trust implementation effectiveness

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
