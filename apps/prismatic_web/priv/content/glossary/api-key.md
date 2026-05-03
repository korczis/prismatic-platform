+++
title = "API Key"
weight = 100

[extra]
category = "security"
description = "Credential token granting programmatic access to protected resources."
related_terms = ["authentication", "authorization", "oauth", "token", "credential-management"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "security"]
quality_score = 35
status = "stub"
+++

## Definition

**API key** is a cryptographic credential used to authenticate programmatic requests to a service or API. API keys are typically long, random strings passed in HTTP headers or query parameters to prove the client's identity and authorization.

In the Prismatic Platform, API keys provide token-based authentication for tool execution and adapter integration. The platform enforces rate limiting, scope restrictions, and rotation policies on all API keys as part of its [security posture](@/glossary/security-posture.md) framework. API keys differ from [OAuth](@/glossary/oauth.md) tokens by being simpler to implement but requiring more careful management to prevent leakage.

## See Also

- [Glossary index](@/glossary/_index.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
