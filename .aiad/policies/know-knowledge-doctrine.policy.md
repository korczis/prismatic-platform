# KNOW — Doktrína znalostního pokrytí (Knowledge Network Omnipresent Wiki)

**Policy ID**: KNOW-KNOWLEDGE-DOCTRINE
**Plný název**: Knowledge Network Omnipresent Wiki
**Akronym**: KNOW
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook blokující
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Vytvořeno**: 2026-03-16
**Autor**: Tomáš Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

KNOW pilíř (Knowledge Network Omnipresent Wiki) je 15. doktrinální pilíř a stojí na principu: **kód bez vzdělávacího kontextu je technický dluh nové generace**. Prismatic Platforma rozlišuje mezi *kódem*, který stroje vykonávají, a *znalostí*, kterou lidé potřebují, aby rozuměli tomu, *proč* kód existuje a *jak* ho používat. KNOW tuto díru mezi implementací a porozuměním zavírá tím, že vynucuje znalostní triádu: Glossary (slovník pojmů), Academy (učební témata) a Labs (interaktivní cvičení).

**Glossary coverage** je povinná pro každý nový modul, který zavádí doménový pojem. Glossary entry žije v `apps/prismatic_web/priv/content/glossary/` (nebo `sites/promo/content/glossary/`) s TOML frontmatterem obsahujícím title, description, category, difficulty, tags a related_terms. Cíl je jednoduchý: když narazíte v kódu na termín jako „Decision Envelope“ nebo „Outbox Pattern“, musí existovat jednovětná definice na jednom známém místě. Bez glossary se z platformy stává jazyk, který lze používat pouze tehdy, pokud jste byli u jeho vzniku — což je pro novou krev fatální.

**Academy coverage** je povinná pro významné featurové moduly: nové umbrella apps, nové GenServer-based systémy, nové integrace překračující app boundaries, nové bezpečnostní/OSINT capability a nové data processing pipelines. Academy témata implementují `PrismaticAcademy.Topic` behaviour, deklarují interconnections k glossary a labs, a obsahují learning objectives plus alespoň jedno cvičení. Interní utility moduly, schémata, test helpers a konfigurace jsou exempted — KNOW cílí na *koncepty*, ne na implementační detaily.

**Labs coverage** se vyžaduje u interaktivních feature, které mají uživatelskou plochu: OSINT investigation tools, data analysis pipelines, security scanning, API integrace a LiveView interaktivní stránky. Labs nabízejí čtyři typy executorů — Playbook (krok-za-krokem), Blackboard (kolaborativní řešení), Lean4 (formální verifikace) a Smalltalk (interaktivní explorace). **Knowledge triad interconnection** vyžaduje, aby všechny tři systémy byly propojené a `PrismaticAcademy.InterconnectionEngine` ověřoval bidirectional links.

KNOW je v současnosti WARNING-level (non-blocking), aby umožnil postupnou adopci — současný baseline je 890 glossary entries, 20 Academy témat a 4 Labs executors. Cíl je dlouhodobý: každý významný modul má pokrytí znalostní triádou. Bez KNOW se platforma stává „write-only“ codebasí, která je čitelná jen pro svého autora.

---

## Original English specification

## Doctrine Statement

**Every significant module, feature, and concept in the Prismatic Platform MUST be covered by the knowledge triad: Academy topics for learning, Glossary entries for terminology, and Labs exercises for hands-on practice. No code exists in isolation from its educational ecosystem.**

KNOW is the 15th doctrine pillar: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW**

---

## Core Principles

### 1. GLOSSARY COVERAGE (MANDATORY)

Every new public module MUST have corresponding glossary entries for its key concepts.

**Requirements**:
- New modules introducing domain concepts MUST have glossary entries in `sites/promo/content/glossary/`
- Each glossary entry uses TOML frontmatter format with title, description, category, tags, related_terms
- Key technical terms introduced by the module MUST be defined
- Cross-references between related terms MUST be maintained

**Glossary Entry Format**:
```toml
# sites/promo/content/glossary/{concept-slug}.md
+++
title = "Concept Name"
description = "One-sentence definition of the concept"
category = "domain-category"
difficulty = "beginner|intermediate|advanced|expert"
tags = ["tag1", "tag2", "tag3"]
related_terms = ["related-concept-1", "related-concept-2"]
+++

## Overview

Detailed explanation of the concept...

## Key Properties

- Property 1
- Property 2

## Usage in Prismatic Platform

How this concept is used in the platform...

## Related Concepts

- [Related Term 1](@/glossary/related-concept-1.md)
- [Related Term 2](@/glossary/related-concept-2.md)
```

**Validation Rules**:
- New `apps/*/lib/**/*.ex` modules with `@moduledoc` containing domain-specific terms
- Domain-specific terms (not standard Elixir/OTP terms) need glossary coverage
- Minimum fields: title, description, category, tags

### 2. ACADEMY COVERAGE (MANDATORY for feature modules)

Significant feature modules MUST have associated Academy topics.

**What Requires Academy Topics**:
- New umbrella apps (`apps/prismatic_*`)
- New GenServer-based systems
- New integration modules crossing app boundaries
- New security/OSINT capabilities
- New data processing pipelines

**What is Exempt**:
- Internal utility modules
- Schema/type definition modules
- Test helpers
- Configuration modules
- Mix tasks (unless user-facing)

**Academy Topic Format**:
```elixir
defmodule PrismaticAcademy.Topics.NewFeatureName do
  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "feature-name",
    title: "Feature Name",
    description: "What this feature does and why it matters",
    category: :category_name,
    difficulty: :intermediate,
    tags: ["tag1", "tag2"],
    interconnections: %{
      labs: ["lab-feature-basics", "lab-feature-advanced"],
      glossary: ["concept-1", "concept-2"],
      related_topics: ["related-topic-1"],
      prerequisites: ["prerequisite-topic-1"]
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      overview: "...",
      learning_objectives: ["..."],
      sections: [%{title: "...", content: "..."}]
    }
  end

  @impl true
  def get_exercises do
    [%{title: "...", type: :hands_on, difficulty: :beginner}]
  end
end
```

**Academy Topic Requirements**:
- Implements `PrismaticAcademy.Topic` behaviour
- Declares interconnections to glossary terms and labs
- Has content with learning objectives
- Has at least one exercise

### 3. LABS COVERAGE (MANDATORY for interactive features)

Features with user-facing interaction MUST have corresponding Labs exercises.

**What Requires Labs**:
- OSINT investigation tools
- Data analysis pipelines
- Security scanning features
- API integrations
- LiveView interactive features

**Labs Exercise Types**:
| Type | Executor | Description |
|------|----------|-------------|
| `playbook` | PlaybookExecutor | Step-by-step guided exercises |
| `blackboard` | BlackboardExecutor | Collaborative problem solving |
| `lean4` | Lean4Executor | Formal verification exercises |
| `smalltalk` | SmalltalkExecutor | Interactive exploration |

**Labs Integration Pattern**:
```elixir
# In Academy topic interconnections:
interconnections: %{
  labs: [
    "lab-feature-basics",      # Playbook: basic usage
    "lab-feature-advanced",    # Blackboard: advanced patterns
    "lab-feature-verification" # Lean4: formal verification
  ]
}
```

### 4. KNOWLEDGE TRIAD INTERCONNECTION (MANDATORY)

All three knowledge systems MUST be interconnected:

```
Academy Topic ←→ Glossary Terms ←→ Labs Exercises
      ↑                                    ↑
      └────────────────────────────────────┘
```

**Requirements**:
- Academy topics MUST declare glossary interconnections
- Academy topics MUST declare labs interconnections (where applicable)
- Glossary terms SHOULD reference related Academy topics
- Labs exercises SHOULD reference Academy learning materials
- `PrismaticAcademy.InterconnectionEngine` validates bidirectional links

### 5. PROMO SITE CONTENT SYNC (RECOMMENDED)

Knowledge content SHOULD be synchronized to the promo site:

| Content | Promo Location | Template |
|---------|---------------|----------|
| Glossary | `sites/promo/content/glossary/*.md` | `sites/promo/templates/glossary/` |
| Academy | `sites/promo/content/academy/*.md` | `sites/promo/templates/academy/` |
| Labs | `sites/promo/content/labs/*.md` | `sites/promo/templates/labs/` |

---

## Enforcement Mechanism

### Pre-Commit Hook Validation

The `36-know-enforcement` pre-commit hook validates:

1. **New modules check**: New `apps/*/lib/**/*.ex` files checked for knowledge coverage
2. **Glossary gap detection**: Domain terms in `@moduledoc` without glossary entries
3. **Academy gap detection**: New apps/features without Academy topics
4. **Interconnection validation**: Declared interconnections exist

### KNOW Compliance Markers

Add to source file to control enforcement:

```elixir
# KNOW:EXEMPT           - Module exempt from all KNOW checks
# KNOW:GLOSSARY_OK      - Module without glossary entries (justified)
# KNOW:ACADEMY_OK       - Feature without Academy topic (justified)
# KNOW:LABS_OK          - Feature without Labs exercises (justified)
# KNOW:INTERNAL         - Internal module, no knowledge coverage needed
```

### Severity Levels

| Check | Severity | Action |
|-------|----------|--------|
| New app without Academy topic | WARNING | Log warning, don't block |
| New domain concept without glossary | WARNING | Log warning, don't block |
| Missing interconnections | INFO | Informational only |
| Broken interconnection references | WARNING | Log warning |

**Note**: KNOW starts as WARNING-level (non-blocking) to allow gradual adoption.
To make blocking, change `KNOW_BLOCKING=true` in the hook.

---

## Compliance Commands

```bash
just validate-know              # Validate KNOW doctrine compliance
just know-audit                 # Audit knowledge coverage gaps
just know-glossary-gaps         # Find modules missing glossary entries
just know-academy-gaps          # Find features missing Academy topics
just know-interconnections      # Validate knowledge interconnections
```

---

## Coverage Metrics

**KNOW Health Metrics**:
- Glossary coverage rate (terms per domain concept)
- Academy coverage rate (topics per feature)
- Labs coverage rate (exercises per interactive feature)
- Interconnection completeness rate
- Knowledge freshness (last update timestamps)

**Current Baseline**:
- Glossary entries: 890
- Academy topics: 20
- Labs executors: 4
- Target: Every significant module has knowledge triad coverage

---

## Integration with Other Doctrines

| Doctrine | KNOW Integration |
|----------|-----------------|
| **DOCS** | DOCS covers code documentation (@moduledoc/@doc/@spec); KNOW covers educational content |
| **NCLB** | Knowledge claims validated through NCLB evidence pipeline |
| **TACH** | Academy topics and Labs exercises have their own test suites |
| **GITL** | Knowledge content changes tracked via GitLab issues |
| **FLLM** | Academy UI follows Flowbite design system |

---

## Exemption Guidelines

**Modules that DON'T need KNOW coverage**:
- Internal utility/helper modules
- Schema definitions and type modules
- Test support modules
- Configuration and release modules
- Migration files
- Mix tasks (unless user-facing)
- Supervisor modules (covered by parent app)

**Modules that DO need KNOW coverage**:
- New umbrella apps (Academy topic + glossary)
- New GenServer systems (glossary at minimum)
- New OSINT/investigation tools (full triad)
- New API endpoints (glossary + Academy)
- New LiveView pages (glossary + Labs)
- New security capabilities (full triad)

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Prismatic Platform
**Doctrine**: KNOW v1.0.0 | ARCHER SUPREME COSMIC CLEARANCE
