---
name: investigate
description: Central OSINT investigation hub for domains, companies, emails, IPs, and social handles - routes to source apps, multi-engine search, Google dorking, and email mesh expansion. Use for non-person targets; use person-investigate for named individuals.
argument-hint: <target> [--type=domain|company|email|ip|social] [--depth=quick|standard|comprehensive]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write, WebFetch
version: 2.0.0
category: intelligence
---

## OSINT Investigation Hub for Prismatic Platform

Central coordination point for OSINT operations across 7 specialized apps. Absorbs what used
to be separate `osint-hub`, `osint-engines`, `google-hacking`, `email-osint`, and `reconnaissance`
skills - one entry point, routed by target type.

## Core Operations

```bash
# Company (routes to Czech registry sources when target looks like an IČO or CZ company)
/investigate "Acme Corp" --type=company --depth=standard

# Domain / infrastructure
/investigate example.com --type=domain

# Email - profile construction + mesh expansion
/investigate user@example.com --type=email --depth=comprehensive

# IP / infrastructure intelligence
/investigate 192.0.2.10 --type=ip

# Social handle
/investigate @username --type=social
```

For a **named individual**, use `/person-investigate` instead - it runs the dedicated Czech
registry pipeline (`mix investigate.person`) with identity confidence scoring, not this hub's
generic routing.

### Target-Type Routing

| Target pattern | Route |
|-----------------|-------|
| `user@domain.tld` | Email mesh expansion (below) |
| `domain.tld` / `https://...` | `prismatic_osint_network` (WHOIS, DNS, certs) |
| `IČO: 12345678` / Czech company name | `prismatic_osint_czech_legal` (ARES, Justice.cz) |
| `192.0.2.0`, CIDR | `prismatic_osint_network` infrastructure lookup |
| `@handle` | `prismatic_osint_social_media` |
| Full person name | Hand off to `/person-investigate` |

### Source Coordination

| App | Domain | Providers |
|-----|--------|-----------|
| `prismatic_osint_core` | Core engine | Base infrastructure, provider registry |
| `prismatic_osint_business_financial` | Business intel | Financial records, corporate data |
| `prismatic_osint_czech_legal` | Czech legal | ARES, Justice.cz, insolvency register |
| `prismatic_osint_eu_institutions` | EU institutions | EU regulatory bodies |
| `prismatic_osint_network` | Network intel | DNS, WHOIS, certificates |
| `prismatic_osint_social_media` | Social media | Public social profiles |
| `prismatic_osint_sources` | Source management | Provider registry, rate limiting |

Investigation workflow: target classification -> source selection -> parallel collection with
rate limiting -> cross-source correlation -> risk scoring -> report.

### Google Dorking Cheat Sheet

Concrete `site:`/`filetype:`/`inurl:` patterns for search-engine intelligence gathering:

```
# Exposed documents
site:{target} filetype:pdf (confidential | internal use only)
site:{target} filetype:xls (budget | salary | financial)

# Configuration / backup exposure
site:{target} filetype:env OR filetype:conf
site:{target} intitle:"Index of" backup

# Admin surfaces
site:{target} inurl:admin OR inurl:wp-admin

# Czech-specific
site:ares.gov.cz IČO:{ico}
site:justice.cz "{company_name}" OR "{ico}"
site:sreality.cz "{person}" OR "{phone}"
```

Treat all of these as passive reconnaissance only - no authentication bypass, no exploitation.
Space queries out (search engines rate-limit and flag bursty automated querying).

### Email Mesh Expansion

Given an email, expand outward in degrees rather than treating it as a single lookup:

1. **Direct**: search engines (Google, DuckDuckGo, Bing) for the literal address
2. **Platform match**: professional (LinkedIn), developer (GitHub/GitLab), social networks
3. **Mesh expansion**: discovered phone numbers -> reverse lookup; discovered names -> name
   search; discovered addresses -> property registry; discovered handles -> cross-platform
   correlation
4. **Czech enhancement**: ARES/Justice.cz if a company affiliation surfaces, Sreality.cz if an
   address surfaces

Stop expanding a branch once two consecutive hops return nothing new - that is a signal the
mesh has been exhausted, not a bug.

### Codebase Reconnaissance Mode

A distinct mode of this hub: pointing "investigation" at the platform's own source tree instead
of an external target, via the real `mix quality.reconnaissance` task
(`apps/prismatic/lib/mix/tasks/quality/reconnaissance.ex`). Same discipline applies - findings
carry file:line evidence, not vibes.

```bash
mix quality.reconnaissance --priority high --categories security,performance
```

## The Two Rules That Matter

These are the domain's actual failure modes, not process theater:

1. **A source that fails to parse returns an error, never `{:ok, []}`.** Reporting "screened,
   nothing found" when the screen actually failed is the most dangerous answer the system can
   produce - it looks identical to a clean result. Every report must state which sources were
   checked and which were unreachable, separately from what those sources returned.
2. **Every claim that reaches a report carries its source, retrieval time, and confidence.**
   Two sources are not independent corroboration if both ultimately derive from the same third
   source (e.g. two news sites both quoting the same press release) - trace provenance before
   counting confirmations.

## Related Skills

- `/person-investigate` - Named-individual due diligence via Czech registries
- `/perimeter-ops` - External attack surface management, security ratings, compliance
- `/web-crawler` - Building a new ethical scraper for a specific site

## Key Paths

- **OSINT apps**: `apps/prismatic_osint_*/`
- **Providers**: `apps/prismatic_osint_sources/lib/`
- **DD reports**: `apps/prismatic_dd/priv/data/`
- **Reconnaissance task**: `apps/prismatic/lib/mix/tasks/quality/reconnaissance.ex`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
