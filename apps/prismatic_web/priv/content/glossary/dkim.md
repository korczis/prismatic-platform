+++
title = "DKIM (DomainKeys Identified Mail)"
weight = 50
[extra]
category = "security"
description = "Email authentication via cryptographic signatures over message headers/body."
related_terms = [
  "spf",
  "dmarc",
  "email",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "security"]
quality_score = 75
status = "stub"
+++

## Definition

DKIM (DomainKeys Identified Mail) is an email authentication mechanism using cryptographic signatures over message headers and body. Sender's domain publishes a DNS TXT record with the public key; receivers verify the DKIM-Signature header. Combined with [SPF](@/glossary/spf.md) and DMARC for layered email auth. Prismatic Perimeter validates DKIM as part of email-domain hygiene scoring.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Spf](@/glossary/spf.md)
- [Dmarc](@/glossary/dmarc.md)
- [Email](@/glossary/email.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
