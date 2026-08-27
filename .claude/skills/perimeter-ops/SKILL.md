---
name: perimeter-ops
description: External Attack Surface Management - security scanning, ratings, asset discovery, NIS2/ZKB compliance checks. Use for infrastructure/security posture of a domain, not for OSINT profiling of people or companies.
argument-hint: <domain> [--scan] [--rating] [--compliance=nis2|zkb] [--assets]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 1.1.0
category: platform-ops
---

## Prismatic Perimeter EASM Operations

External Attack Surface Management - security ratings, asset discovery, and compliance.

## Core Operations

### Security Scan
```bash
# Full security scan
/perimeter-ops example.com --scan

# Get security rating (A-F, 300-900)
/perimeter-ops example.com --rating

# Compliance check
/perimeter-ops example.com --compliance=nis2,zkb

# Asset discovery
/perimeter-ops example.com --assets
```

### API Usage
```elixir
# Discover attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Assess compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
```

### Security Rating Scale

| Grade | Score Range | Description |
|-------|------------|-------------|
| **A** | 800-900 | Excellent security posture |
| **B** | 700-799 | Good, minor improvements needed |
| **C** | 600-699 | Average, notable gaps |
| **D** | 400-599 | Below average, significant risks |
| **F** | 300-399 | Critical security failures |

### Compliance Frameworks

**NIS2 Directive** (EU 2022/2555):
- Network security, incident handling, supply chain, encryption, access control

**ZKB 264/2025 Sb.** (Czech Cybersecurity Act):
- Czech-specific requirements overlapping with NIS2

## Failure Handling

A scan probe that times out or gets blocked is a **failure**, not a clean result. If a check
can't complete (blocked port scan, TLS handshake failure, unreachable subdomain enumerator),
the rating and compliance output must mark that check `unreachable`/`inconclusive` - never fold
it into "no issues found." A grade of A built on three unreachable checks is worse than no grade
at all, because it is read as verified rather than untested.

## Key Paths

- **Core app**: `apps/prismatic_perimeter/`
- **Web routes**: `/perimeter`, `/perimeter/assets`, `/perimeter/compliance`, `/perimeter/easm`
- **LiveView**: `apps/prismatic_web/lib/prismatic_web/live/perimeter/`
- **Docs**: `apps/prismatic_perimeter/CLAUDE.md`

## Dashboard Routes

- `/perimeter` - Main dashboard with overview metrics
- `/perimeter/assets` - Asset inventory with filtering
- `/perimeter/compliance` - Detailed compliance assessment
- `/perimeter/easm` - Advanced EASM dashboard

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
