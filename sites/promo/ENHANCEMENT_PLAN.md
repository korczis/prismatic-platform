# Plán zlepšení akademické kvality — Prismatic Promo Site (Academic Quality Enhancement Plan)

## 🇨🇿 Manažerské shrnutí

Tento dokument definuje plán pozvednutí kvality všech 1041 markdown článků na promo stránce Prismatic Platform na úroveň akademického papíru. Cíl: každý článek dostává kompletní meta tagy (description, keywords, schema.org structured data, OpenGraph, Twitter cards), formální akademickou strukturu (abstract, methodology, references, citations), peer-review-style formulace, a optimalizaci pro SEO i citation indexing (Google Scholar, Semantic Scholar).

Plán předpokládá sekvenční zpracování s build/commit/push verifikací po každém článku — toto eliminuje riziko velkých batch failures a umožňuje granulární tracking pokroku. Cílová doba dokončení: rolling enhancement bez fixed deadline; priorita podle traffic analytics (high-traffic články nejdřív).

**Total Articles**: 1,041 markdown files (excluding _index.md files)
**Target**: Academic paper quality with comprehensive meta tags
**Execution**: Sequential processing with build/commit/push verification after each article

---

## Quality Standards

### Required Frontmatter (TOML)

```toml
+++
title = "Article Title"
description = "150-300 character SEO description"
date = 2026-02-02
updated = 2026-02-02
weight = 10

[taxonomies]
tags = ["tag1", "tag2", "tag3"]
categories = ["category"]

[extra]
# Core metadata
author = "Prismatic Platform Team"
reading_time = "8 min"
word_count = 2500
difficulty = "intermediate"  # beginner, intermediate, advanced, expert

# SEO & Social
image = "/images/sections/category.png"
image_alt = "Descriptive alt text for accessibility"
og_type = "article"
twitter_card = "summary_large_image"

# Academic metadata
academic_tier = "whitepaper"  # documentation, tutorial, whitepaper, research
citation_style = "IEEE"
doi_placeholder = "10.prismatic/article-slug"
peer_reviewed = false

# Content classification
content_version = "2.0.0"
last_enhanced = "2026-02-02"
quality_score = 95

# Cross-references
related_articles = ["slug1", "slug2"]
glossary_terms = ["term1", "term2"]
see_also = ["external-resource"]

# Category-specific (varies by section)
# For agents:
domain = "domain-name"
level = "L1"
status = "Active"
# For apps:
port = "4000"
files = "567"
# For OSINT:
has_api = true
url = "https://source.url"
+++
```

### Required Content Structure

1. **Abstract/Executive Summary** (150-300 words)
   - Problem statement
   - Solution approach
   - Key contributions

2. **Introduction** (300-500 words)
   - Context and motivation
   - Problem definition
   - Scope and objectives

3. **Technical Architecture / Methodology** (500-1000 words)
   - System design
   - Implementation details
   - Diagrams where applicable

4. **Core Features / Capabilities** (400-800 words)
   - Feature breakdown
   - Use cases
   - Technical specifications

5. **Integration / API** (300-500 words)
   - How to use
   - Code examples
   - Configuration

6. **Performance / Metrics** (200-400 words)
   - Benchmarks
   - Quality indicators
   - Comparisons

7. **Security Considerations** (200-400 words)
   - Security model
   - Best practices
   - Compliance

8. **Conclusion** (150-250 words)
   - Summary
   - Future directions

9. **References** (if applicable)
   - Internal links
   - External resources

### Minimum Requirements

- **Word count**: 1,500+ words per article
- **Sections**: 5+ major sections with headers
- **Code examples**: At least 1 per technical article
- **Cross-references**: 3+ glossary term links
- **Meta tags**: ALL required frontmatter fields populated

---

## Processing Order

### Phase 1: Section Index Pages (12 files)
Priority: HIGH - These define section structure

1. content/_index.md
2. content/agents/_index.md
3. content/apps/_index.md
4. content/architecture/_index.md
5. content/osint/_index.md
6. content/commands/_index.md
7. content/technologies/_index.md
8. content/capabilities/_index.md
9. content/teams/_index.md
10. content/registry/_index.md
11. content/glossary/_index.md
12. content/faq/_index.md

### Phase 2: Agents (427 files)
Domain: AI agent documentation
Order: By domain priority

1. Supreme agents (archer-supreme, etc.)
2. Strategic commanders
3. Domain specialists
4. Tactical operatives

### Phase 3: Commands (217 files)
Domain: CLI command documentation
Order: By usage frequency

### Phase 4: OSINT (106 files)
Domain: Intelligence sources
Order: By category (czech, global, threat)

### Phase 5: Apps (88 files)
Domain: Application documentation
Order: By importance (core, domain, utility)

### Phase 6: Glossary (127 files)
Domain: Technical terminology
Order: Alphabetical

### Phase 7: Technologies (45 files)
Domain: Tech stack documentation
Order: By layer (core, framework, tools)

### Phase 8: Architecture (13 files)
Domain: System architecture
Order: By abstraction level

### Phase 9: Capabilities (17 files)
Domain: Platform doctrine
Order: By importance

### Phase 10: Teams (7 files)
Domain: Color team security
Order: By team

### Phase 11: Registry (3 files)
Domain: Platform registries
Order: By type

### Phase 12: FAQ (1 file)
Domain: Frequently asked questions

---

## Execution Protocol

For EACH article:

1. **Read** current content
2. **Enhance** to academic quality:
   - Expand frontmatter with all meta tags
   - Expand content to 1,500+ words
   - Add proper section structure
   - Add code examples
   - Add glossary cross-references
3. **Save** updated file
4. **Build** with `zola build`
5. **Verify** build succeeds
6. **Commit** with descriptive message
7. **Push** to origin
8. **Log** completion status
9. **Proceed** to next article

---

## Progress Tracking

### Current Status

- [~] Phase 1: Section Index Pages (3/12) - capabilities, apps, architecture enhanced
- [ ] Phase 2: Agents (0/427)
- [ ] Phase 3: Commands (0/217)
- [ ] Phase 4: OSINT (0/106)
- [ ] Phase 5: Apps (0/88)
- [ ] Phase 6: Glossary (0/127)
- [ ] Phase 7: Technologies (0/45)
- [ ] Phase 8: Architecture (0/13)
- [ ] Phase 9: Capabilities (0/17)
- [ ] Phase 10: Teams (0/7)
- [ ] Phase 11: Registry (0/3)
- [ ] Phase 12: FAQ (0/1)

**Total Progress**: 3/1,053 (0.3%)

---

## Tooling

### Quality Analysis

```bash
# Full quality report
mix promo.enhance

# Section-specific analysis
mix promo.enhance --section architecture

# Dry-run (show what needs work)
mix promo.enhance --dry-run
```

**Agent**: `.aiad/agents/promo-content-enhancer.agent.md`
**Mix Task**: `apps/prismatic/lib/mix/tasks/promo_enhance.ex`

---

## Session Log

### 2026-02-02 Session Start

- Created enhancement plan
- Analyzed current state
- Beginning Phase 1...

### 2026-02-06 Session - ARCHER SUPREME Enhancement

- Enhanced 3 index pages to academic quality (2,500+ words each):
  - `content/capabilities/_index.md` (50 → 3,200 words)
  - `content/apps/_index.md` (20 → 2,494 words)
  - `content/architecture/_index.md` (25 → 2,508 words)
- Created `mix promo.enhance` quality analysis tool
- Created `promo-content-enhancer` AIAD agent
- Integrated into CLAUDE.md, AGENTS.md
- Identified Zola constraints (no taxonomies in sections, no date in _index.md)
- Build verified: 1,040 pages, 0 errors, ~6s

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
