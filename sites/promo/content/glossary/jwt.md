+++
title = "JWT"
weight = 42
[extra]
category = "security"
description = "JSON Web Token standard for compact, self-contained authentication and authorization claims"
related_terms = ["oauth2", "rest-api", "api-gateway", "rbac", "encryption-at-rest"]
+++

## Definition

JSON Web Token (JWT) is an open standard (RFC 7519) for creating compact, URL-safe tokens that carry claims between parties. A JWT consists of three Base64-encoded parts: header (algorithm and type), payload (claims such as user ID, roles, and expiration), and signature (cryptographic verification). JWTs enable stateless authentication because the server can validate the token without consulting a session store.

## Context in Prismatic

The Prismatic Platform uses JWT for API authentication through `PrismaticWeb.Plugs.APIAuth`. Tokens carry user identity, role assignments for RBAC enforcement, and session metadata. The Prismatic API validates JWTs on every request, extracting claims for authorization decisions without database lookups. Token expiration and refresh mechanisms prevent stale credentials while maintaining the stateless nature of the REST API.

## Key Characteristics

- **Self-Contained**: All necessary claims are embedded in the token, eliminating server-side session storage
- **Cryptographically Signed**: HMAC or RSA signatures prevent token tampering and forgery
- **Stateless Validation**: Servers verify tokens using only the signing key, enabling horizontal scaling

## Related Terms

- [OAuth2](@/glossary/oauth2.md) - Authorization framework that issues JWTs as access tokens
- [REST API](@/glossary/rest-api.md) - Stateless HTTP interface authenticated with JWTs
- [RBAC](@/glossary/rbac.md) - Role-based access control with roles carried in JWT claims
- [API Gateway](@/glossary/api-gateway.md) - Entry point validating JWT tokens

## See Also

- [Security](@/glossary/rbac.md) - Authentication and authorization
- [Architecture](@/architecture/_index.md) - Security architecture
