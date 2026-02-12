+++
title = "OAuth2"
weight = 43
[extra]
category = "security"
description = "Authorization framework enabling secure delegated access to resources without sharing credentials"
related_terms = ["jwt", "rbac", "rest-api", "api-gateway", "tls"]
+++

## Definition

OAuth 2.0 is an authorization framework (RFC 6749) that enables applications to obtain limited access to user accounts on third-party services without exposing user credentials. It defines authorization flows (authorization code, client credentials, implicit, device code) that issue access tokens with scoped permissions. OAuth2 separates authentication (proving identity) from authorization (granting access), enabling fine-grained permission delegation.

## Context in Prismatic

The Prismatic Platform supports OAuth2 for third-party integrations and API access delegation. External services accessing Prismatic API endpoints authenticate through OAuth2 client credentials flow, receiving JWT access tokens with scoped permissions. The RBAC system maps OAuth2 scopes to platform roles, ensuring that delegated access respects the same permission boundaries as direct authentication.

## Key Characteristics

- **Delegated Access**: Applications access resources on behalf of users without receiving their credentials
- **Scoped Permissions**: Access tokens carry specific scopes limiting what operations are permitted
- **Token Lifecycle**: Access tokens expire and can be refreshed, limiting the window of compromised credentials

## Related Terms

- [JWT](@/glossary/jwt.md) - Token format commonly used for OAuth2 access tokens
- [RBAC](@/glossary/rbac.md) - Permission model mapping OAuth2 scopes to platform roles
- [REST API](@/glossary/rest-api.md) - API interface secured with OAuth2 tokens
- [TLS](@/glossary/tls.md) - Transport encryption protecting OAuth2 token exchange

## See Also

- [Security](@/glossary/rbac.md) - Authorization patterns
- [Architecture](@/architecture/_index.md) - Authentication architecture
