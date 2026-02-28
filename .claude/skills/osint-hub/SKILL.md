---
name: osint-hub
description: Central OSINT investigation hub - coordinate sources, run investigations, manage intelligence across 8 OSINT apps
argument-hint: <target> [--type=person|company|domain|email] [--sources=all|specific] [--depth=shallow|deep]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: intelligence
---

## OSINT Intelligence Hub for Prismatic Platform

Central coordination for 8 OSINT apps with 250+ intelligence providers.

## Core Operations

### Run Investigation
```bash
# Investigate a person
/osint-hub "John Doe" --type=person --depth=deep

# Investigate a company
/osint-hub "Acme Corp" --type=company --sources=all

# Domain reconnaissance
/osint-hub example.com --type=domain

# Email OSINT
/osint-hub user@example.com --type=email
```

### Source Coordination

The OSINT hub coordinates across 8 specialized apps:

| App | Domain | Providers |
|-----|--------|-----------|
| `prismatic_osint_core` | Core engine | Base infrastructure |
| `prismatic_osint_business_financial` | Business intel | Financial records, corporate data |
| `prismatic_osint_czech_legal` | Czech legal | Czech business registry, ARES, Justice.cz |
| `prismatic_osint_eu_institutions` | EU institutions | EU regulatory bodies |
| `prismatic_osint_monitoring` | Continuous monitoring | Alert system, change detection |
| `prismatic_osint_network` | Network intel | DNS, WHOIS, certificates |
| `prismatic_osint_social_media` | Social media | Public social profiles |
| `prismatic_osint_sources` | Source management | Provider registry, rate limiting |

### Investigation Workflow

1. **Target identification** - Parse and classify target type
2. **Source selection** - Choose relevant providers based on target type
3. **Data collection** - Run providers in parallel with rate limiting
4. **Correlation** - Cross-reference findings across sources
5. **Risk assessment** - Score findings by severity and confidence
6. **Report generation** - Structured intelligence report

### Related Skills

- `/email-osint` - Deep email investigation
- `/person-investigate` - Person-focused investigation
- `/google-hacking` - Advanced Google dorking
- `/ghost-recon` - Stealth reconnaissance
- `/delta-force` - Precision targeting
- `/navy-seal` - Deep-water operations

## Key Paths

- **OSINT apps**: `apps/prismatic_osint_*/`
- **Core engine**: `apps/prismatic_osint_core/`
- **Providers**: `apps/prismatic_osint_sources/lib/`
- **Reports**: `apps/prismatic_dd/priv/data/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
