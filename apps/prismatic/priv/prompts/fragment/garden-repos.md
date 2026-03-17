+++
title = "Garden Repository Reference Fragment"
description = "**Version**: 2.0.0 **Last Updated**: 2025-12-15 **Total Repositories**: 22"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "garden-repos"]
source = "aiad/fragments"
source_file = ".aiad/fragments/garden-repos.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1396
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Repository Reference Fragment

**Version**: 2.0.0 **Last Updated**: 2025-12-15 **Total Repositories**: 22

Reusable reference fragment containing garden repository metadata for injection into prompts and
agent contexts.

## Fragment Specification

`fragment-spec yaml id: "garden-repos" version: "2.0.0" type: "reference" inject_into: ["agents", "commands", "prompts"] auto_update: true mycelial_connected: true`

## Repository Catalog (22 Repositories)

```yaml
garden_repositories:

  # ═══════════════════════════════════════════════════════════════
  # TIER 1: PRODUCTION READY
  # ═══════════════════════════════════════════════════════════════

  - name: sig
    path: garden/sig
    url: git@gitlab.com:korczis/sig.git
    status: production
    files: 770
    languages: [elixir]
    frameworks: [phoenix_1.8, liveview_1.1, oban, broadway]
    description: Advanced OSINT & Multi-Agent Platform
    key_features:
      - 250+ Czech registry providers
      - Multi-agent orchestration
      - Blackboard architecture
      - ADR management system
    explore_for:
      - OSINT provider patterns
      - Agent coordination
      - Blackboard architecture
      - ADR workflows

  - name: prismatic
    path: garden/prismatic
    url: git@gitlab.com:korczis/prismatic.git
    status: production
    files: 179
    languages: [elixir]
    frameworks: [phoenix_1.7, liveview, ecto]
    description: AI Agent Framework with BEAM Introspection
    key_features:
      - LLM + Prolog integration
      - BEAM VM introspection
      - Middleware pipeline
      - Cognitive modeling
    explore_for:
      - LLM middleware patterns
      - AI agent design
      - BEAM introspection

  # ═══════════════════════════════════════════════════════════════
  # TIER 2: ACTIVE DEVELOPMENT / BETA
  # ═══════════════════════════════════════════════════════════════

  - name: code-weaver
    path: garden/code-weaver
    url: git@gitlab.com:korczis/code-weaver.git
    status: beta
    files: 87
    languages: [elixir]
    frameworks: [phoenix_1.7, liveview, gen_lsp]
    description: Language Server & Code Intelligence
    key_features:
      - Full LSP implementation
      - Multi-transport (stdio, TCP, WebSocket)
      - Code analysis & fixing
      - LLM code generation
    explore_for:
      - LSP implementation
      - Code analysis patterns
      - Sourceror AST manipulation

  - name: crisstal
    path: garden/crisstal
    url: git@gitlab.com:korczis/crisstal.git
    status: beta
    files: 114
    languages: [elixir]
    frameworks: [phoenix_1.7, broadway, bumblebee]
    description: Web Scraping & Data Processing
    key_features:
      - Playwright browser automation
      - Bumblebee ML integration
      - Broadway pipelines
      - CLDR internationalization
    explore_for:
      - Broadway pipelines
      - Bumblebee patterns
      - Web scraping

  - name: kuzu-ex
    path: garden/kuzu-ex
    url: git@gitlab.com:korczis/kuzu-ex.git
    status: beta
    files: 29
    languages: [elixir]
    frameworks: []
    description: KuzuDB Graph Database SDK
    key_features:
      - Graph query DSL
      - Connection pooling
      - Schema management
    explore_for:
      - Graph database patterns
      - DSL design
      - Client libraries

  - name: browser-scout
    path: garden/browser-scout
    url: git@gitlab.com:korczis/browser-scout.git
    status: beta
    files: 4
    languages: [elixir]
    frameworks: [playwright]
    description: Persistent Playwright Browser Management
    key_features:
      - Browser pool management
      - Persistent sessions
      - Health monitoring
    explore_for:
      - Browser automation
      - Pool management
      - Playwright integration

  - name: v6
    path: garden/v6
    url: git@gitlab.com:korczis/v6.git
    status: beta
    files: 32
    languages: [elixir, rust]
    frameworks: [phoenix, broadway, rustler]
    description: Async Task Processing with Rust NIFs
    key_features:
      - Rust NIFs via Rustler
      - Broadway pipelines
      - Web crawling
      - Flow pipelines
    explore_for:
      - Rust NIF patterns
      - Broadway + Flow
      - Async processing

  - name: korczis.github.io
    path: garden/korczis.github.io
    url: git@gitlab.com:korczis/korczis.github.io.git
    status: beta
    files: 20
    languages: [elixir, rust]
    frameworks: [phoenix, rustler]
    description: Personal Website with Rust NIFs
    explore_for:
      - Elixir + Rust integration
      - Static site patterns

  - name: grasp
    path: garden/grasp
    url: git@gitlab.com:korczis/grasp.git
    status: scaffold
    files: 17
    languages: [elixir]
    frameworks: [phoenix]
    description: Fresh Phoenix Scaffold
    explore_for:
      - Phoenix 1.7 scaffolding
      - Project structure

  - name: the-con-one
    path: garden/the-con-one
    url: git@gitlab.com:korczis/the-con-one.git
    status: research
    files: 51
    languages: [elixir, markdown]
    description: NLP Persona & Manipulation Pattern Research
    key_features:
      - Persona modeling
      - Manipulation patterns
      - NLP analysis
    explore_for:
      - NLP research patterns
      - Persona modeling

  # ═══════════════════════════════════════════════════════════════
  # TIER 3: LIBRARIES & TOOLS
  # ═══════════════════════════════════════════════════════════════

  - name: simple_geocoder
    path: garden/simple_geocoder
    url: git@gitlab.com:korczis/simple_geocoder.git
    status: complete
    files: 15
    languages: [elixir]
    description: Geocoding and Routing Library
    key_features:
      - OpenStreetMap integration
      - Caching support
    explore_for:
      - External API clients
      - Caching patterns

  - name: job-processor
    path: garden/job-processor
    url: git@gitlab.com:korczis/job-processor.git
    status: complete
    files: 3
    languages: [elixir]
    frameworks: [plug]
    description: Task Dependency DAG Processor
    key_features:
      - Topological sorting
      - Dependency resolution
    explore_for:
      - DAG processing
      - Task scheduling

  - name: dispatcher
    path: garden/dispatcher
    url: git@gitlab.com:korczis/dispatcher.git
    status: complete
    files: 6
    languages: [typescript]
    description: Type-safe Chrome Extension Messaging
    explore_for:
      - TypeScript patterns
      - Browser extension messaging

  # ═══════════════════════════════════════════════════════════════
  # TIER 4: ARCHIVE / LEGACY
  # ═══════════════════════════════════════════════════════════════

  - name: prismatic-legacy
    path: garden/prismatic-legacy
    url: git@gitlab.com:korczis/prismatic-legacy.git
    status: archive
    files: 1302
    languages: [elixir]
    description: Historical AI Framework (Largest Codebase)
    key_features:
      - HuggingFace client
      - NLP framework
      - LSP server
      - Chat commands
      - Browser automation
    explore_for:
      - HuggingFace integration
      - NLP document processing
      - Historical patterns

  - name: platform
    path: garden/platform
    url: git@gitlab.com:korczis/platform.git
    status: archive
    files: 331
    languages: [elixir]
    description: Multi-app Development Platform
    key_features:
      - Nebulex multi-level cache
      - GIS visualization
      - Graph database
    explore_for:
      - Multi-level caching
      - Umbrella patterns

  - name: hydra
    path: garden/hydra
    url: git@gitlab.com:korczis/hydra.git
    status: archive
    files: 29
    languages: [elixir]
    description: Distributed Web Automation (Legacy)
    explore_for:
      - Early Elixir patterns
      - Distillery releases

  - name: GHT
    path: garden/GHT
    url: git@gitlab.com:korczis/GHT.git
    status: published
    files: legal
    languages: [prose]
    description: General Honest License (Custom)

  - name: prism
    path: garden/prism
    url: git@gitlab.com:korczis/prism.git
    status: planning
    files: 1
    description: Pattern Recognition Specification

  - name: psychonautic
    path: garden/psychonautic
    url: git@gitlab.com:korczis/psychonautic.git
    status: research
    files: 71
    languages: [markdown]
    frameworks: [zola]
    description: Scientific Documentation (Zola Static Site)
    explore_for:
      - Zola static site patterns
      - Scientific documentation

  # ═══════════════════════════════════════════════════════════════
  # TIER 5: R&D / EXPERIMENTAL
  # ═══════════════════════════════════════════════════════════════

  - name: comtesse
    path: garden/comtesse
    url: git@gitlab.com:korczis/comtesse.git
    status: alpha
    languages: [rust]
    frameworks: [tokio, clap]
    description: Evidence-first Commit Analysis Engine
    key_features:
      - Static metrics (0-10 scoring)
      - Evidence ID system
      - No hallucination policy
    explore_for:
      - Rust CLI patterns
      - Tokio async
      - Evidence-based analysis

  - name: prismatic-scrapper
    path: garden/prismatic-scrapper
    url: git@gitlab.com:korczis/prismatic-scrapper.git
    status: alpha
    files: 20
    languages: [elixir]
    frameworks: [phoenix_1.8, bandit]
    description: Modern Web Scraping
    explore_for:
      - Phoenix 1.8 patterns
      - Bandit web server

  # ═══════════════════════════════════════════════════════════════
  # REFERENCE (Submodule links)
  # ═══════════════════════════════════════════════════════════════

  - name: prismatic-platform-aiad
    path: garden/prismatic-platform-aiad
    status: reference
    description: AIAD Standard Reference Link

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Quick Reference by Category

### By Language

```yaml
elixir: [sig, prismatic, code-weaver, crisstal, kuzu-ex, browser-scout, v6, korczis.github.io, grasp, the-con-one, simple_geocoder, job-processor, prismatic-legacy, platform, hydra, prismatic-scrapper]
rust: [comtesse, v6, korczis.github.io]
typescript: [dispatcher]
markdown: [prism, psychonautic, GHT]
```

### By Framework

```yaml
phoenix: [sig, prismatic, code-weaver, crisstal, v6, korczis.github.io, grasp, platform, hydra, prismatic-scrapper, prismatic-legacy]
liveview: [sig, prismatic, code-weaver, crisstal]
broadway: [sig, crisstal, v6]
oban: [sig]
rustler: [v6, korczis.github.io]
plug: [job-processor]
```

### By Status

```yaml
production: [sig, prismatic]
beta: [code-weaver, crisstal, kuzu-ex, browser-scout, v6, korczis.github.io, grasp]
complete: [simple_geocoder, job-processor, dispatcher]
archive: [prismatic-legacy, platform, hydra]
research: [the-con-one, psychonautic]
alpha: [comtesse, prismatic-scrapper]
```

## Usage in Prompts

Include full catalog:

```
{{include:garden-repos}}
```

Include by tier:

```
{{include:garden-repos#production}}
{{include:garden-repos#beta}}
```

Include by language:

```
{{include:garden-repos#elixir}}
{{include:garden-repos#rust}}
```

---

**Fragment ID**: garden-repos **Version**: 2.0.0 **Mycelial Status**: CONNECTED

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
