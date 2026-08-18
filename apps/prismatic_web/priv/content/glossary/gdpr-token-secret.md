+++
title = "GDPR Token Secret"
description = "The HMAC signing secret behind GDPR data-subject-request tokens -- a fail-closed, per-operation-salted credential that makes Article 15/17/20 self-service links unforgeable."
weight = 60

[extra]
category = "security"
tags = ["gdpr", "privacy", "hmac", "phoenix-token", "secret", "data-subject-rights", "erasure", "fail-closed"]
date_created = "2026-08-17"
date_updated = "2026-08-17"
difficulty = "intermediate"
audience = ["security-engineers", "backend-engineers", "compliance-officers", "architects"]
related_terms = ["gdpr", "hmac-signature", "secrets", "right-to-erasure", "privacy-by-design", "hawkeye", "token", "audit-trail"]
key_concepts = ["signing-secret", "salt-as-scope-boundary", "fail-closed-configuration", "minimum-key-length", "no-hardcoded-default"]
platforms = ["beam", "elixir", "phoenix"]
prerequisites = ["gdpr", "hmac-signature"]
use_cases = ["erasure-authorization", "export-authorization", "data-subject-request-links"]
complexity = "medium"
stability = "stable"
author = "Tomas Korcak (korczis)"
reading_time = "4 min"
word_count = 780
date_modified = "2026-08-17"
keywords = ["GDPR", "token", "secret", "HMAC", "Phoenix.Token", "salt", "erasure", "export", "glossary", "security", "Prismatic Platform"]
quality_score = 85
see_also = ["architecture", "capabilities"]
image = "/images/sections/glossary.png"
image_alt = "GDPR Token Secret - Prismatic Platform"
+++

## Definition and Overview

A **GDPR token secret** is the server-side signing key used to authenticate the self-service links that carry out [GDPR](@/glossary/gdpr.md) data-subject requests. When a visitor asks the platform to export (Articles 15 and 20) or erase (Article 17) their personal data, the platform hands them a token. That token is the only thing standing between a stranger and someone else's personal data: whoever presents a valid token gets the data exported to them, or gets it destroyed. The secret is what makes the token unforgeable.

In the Prismatic Platform this is implemented by `PrismaticVisitorIntelligence.GDPR.TokenSecret`, the single resolution point for that credential in the visitor-intelligence application. The module does three things and refuses to do a fourth: it resolves the configured secret, it publishes the per-operation salts, it enforces a minimum secret length -- and it never supplies a default.

## Why It Is a Distinct Concept

It is tempting to treat this as "just another config key". It is not, for three reasons that follow directly from what the tokens authorize.

**The tokens are destructive.** An erasure token triggers irreversible deletion of another person's records. A forged erasure token is a remote data-destruction primitive; a forged export token is a remote data-exfiltration primitive. Both are reachable by anyone who can guess or reconstruct the signing key.

**A hardcoded default is equivalent to no secret at all.** If the signing key ships in source control, every person with repository access -- and everyone who ever obtains a copy of the repository -- can mint valid tokens. This is the reason the module raises instead of falling back: a default value would convert a loud configuration error into a silent authentication bypass.

**Length is a security property, not a style preference.** The module requires at least 32 bytes. A short secret is brute-forceable offline against a single observed token, at which point the [HMAC signature](@/glossary/hmac-signature.md) provides no protection whatsoever.

## Salt as the Scope Boundary

`Phoenix.Token` takes a *salt* in addition to the secret. The salt is not itself secret -- it namespaces the signed payload. The Prismatic implementation assigns one salt per GDPR operation:

| Operation | GDPR basis | Consequence | Salt |
|-----------|-----------|-------------|------|
| Export | Article 15 / Article 20 | Read-only disclosure | `...gdpr.export_authorization` |
| Erasure | Article 17 | Irreversible destruction | `...gdpr.deletion_authorization` |

The separation matters because export links leak in ordinary, non-malicious ways: email clients pre-fetch links for previews, browser history syncs across devices, recipients forward messages. An export link that leaks should remain an export link. Because `Phoenix.Token.verify/4` rejects any token signed under a different salt outright, the salt -- not the `purpose` field carried inside the payload -- is the enforcement boundary. The payload field remains useful for audit trails, but it is documentation, not a control.

## Fail-Closed Behaviour

The module raises when the secret is missing or too short, rather than returning `{:error, _}` or an unsigned token. This is deliberate: an unconfigured deployment should refuse to issue data-subject-request links at all, loudly, at the first attempt. The alternative -- degrading to an unsigned or weakly signed token -- would leave a system that appears to work while accepting forged authorizations.

In production the value is supplied through the environment (`GDPR_TOKEN_SECRET`) and wired in `config/runtime.exs`, keeping it out of the repository in line with the platform's [secrets](@/glossary/secrets.md) handling. Generate one with `mix phx.gen.secret 64`.

## Relationship to the Wider Privacy Architecture

This secret is one concrete control inside the platform's [privacy-by-design](@/glossary/privacy-by-design.md) posture. It sits at the authorization edge of the data-subject-rights workflow: [right to erasure](@/glossary/right-to-erasure.md) defines *what* must happen, the token secret defines *who is allowed to ask for it*. Requests authorized by these tokens are recorded through the platform's [audit trail](@/glossary/audit-trail.md) infrastructure so that a controller can later demonstrate both that the request was honoured and that it was legitimately authorized -- the accountability principle of Article 5.

Within the [HAWKEYE](@/glossary/hawkeye.md) visitor-intelligence subsystem, which is the component actually holding visitor personal data, this is the mechanism by which a visitor's own request is distinguished from an attacker's.

## Common Pitfalls

**Reusing the application `secret_key_base`.** Convenient, but it widens the blast radius: one leaked value then compromises sessions, LiveView payloads, and GDPR authorizations at once. Keep the GDPR signing key separate.

**Sharing one salt across operations.** Collapses export and erasure into a single capability. The distinction is legal as well as technical -- one right is read-only, the other is destructive.

**Adding a development default "just so tests pass".** Test configuration should set an explicit throwaway secret. A default in the module body is a production hazard that will outlive the convenience that motivated it.

**Treating the raise as a bug.** The exception is the control. Silencing it with a rescue re-introduces exactly the failure mode the module exists to prevent.

## Related Concepts

- [GDPR](@/glossary/gdpr.md) - The regulation defining the rights these tokens authorize
- [HMAC Signature](@/glossary/hmac-signature.md) - The cryptographic construction behind `Phoenix.Token`
- [Secrets](@/glossary/secrets.md) - Platform-wide secret handling and storage
- [Right to Erasure](@/glossary/right-to-erasure.md) - Article 17 workflow gated by the deletion token
- [Privacy by Design](@/glossary/privacy-by-design.md) - Architectural principle this control implements
- [Audit Trail](@/glossary/audit-trail.md) - Accountability record for authorized requests
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence subsystem holding the personal data
- [Token](@/glossary/token.md) - General token concept and lifecycle

## See Also

- [Architecture](@/architecture/_index.md) - Privacy architecture and data protection patterns
- [Technologies](@/technologies/_index.md) - Security and privacy technology stack
- [Apps](@/apps/_index.md) - Applications implementing GDPR compliance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
