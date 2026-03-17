+++
title = "Garden - What We Tried Where"
description = "**Version**: 1.0.0 **Purpose**: Historical record of experiments and lessons learned **Last"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "garden-tried-what-where"]
source = "aiad/fragments"
source_file = ".aiad/fragments/garden-tried-what-where.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 967
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden - What We Tried Where

**Version**: 1.0.0 **Purpose**: Historical record of experiments and lessons learned **Last
Updated**: 2025-12-15

## Fragment Specification

`fragment-spec yaml id: "garden-tried-what-where" version: "1.0.0" type: "historical_reference" inject_into: ["prompts", "agents"] purpose: "lessons_learned"`

## Successful Experiments ✅

### Multi-Agent Coordination (sig)

**What**: Blackboard architecture for agent coordination **Where**: `garden/sig/lib/sig/blackboard/`
**Result**: Excellent - powers 250+ OSINT providers **Reusable**: YES - High priority extraction
candidate **Key Learning**: Shared knowledge space + PubSub = scalable coordination

### Rust NIFs for Performance (v6)

**What**: Rustler NIFs for CPU-intensive operations **Where**: `garden/v6/native/v6_nif/`
**Result**: 10x speedup for hash operations **Reusable**: YES - Pattern fully documented **Key
Learning**: Use `schedule = "DirtyCpu"` for long operations

### Broadway Data Pipelines (crisstal, v6)

**What**: Broadway for web scraping pipelines **Where**: `garden/crisstal/lib/crisstal/broadway/`,
`garden/v6/lib/v6/pipeline.ex` **Result**: Excellent throughput, good backpressure **Reusable**: YES
**Key Learning**: Batch size 100, timeout 1000ms works well for web scraping

### KuzuDB Graph SDK (kuzu-ex)

**What**: Elixir SDK for KuzuDB graph database **Where**: `garden/kuzu-ex/lib/` **Result**: Clean
DSL, type-safe queries **Reusable**: YES - Direct extraction to prismatic_storage_kuzudb **Key
Learning**: Macro-based DSL simplifies graph operations

### Playwright Persistent Browser Pool (browser-scout)

**What**: Managed browser instances with session persistence **Where**: `garden/browser-scout/lib/`
**Result**: Stable automation, recovered from crashes **Reusable**: YES **Key Learning**: Health
checks + automatic recovery essential

### OSINT Provider System (sig)

**What**: Behaviour-based provider architecture **Where**: `garden/sig/lib/sig/providers/`
**Result**: 250+ providers, consistent interface **Reusable**: YES - Core extraction candidate **Key
Learning**: Behaviour contract = easy onboarding of new providers

---

## Partially Successful ⚠️

### LSP Server in Pure Elixir (code-weaver)

**What**: Full Language Server Protocol implementation **Where**:
`garden/code-weaver/lib/code_weaver/lsp/` **Result**: Works but complex, needs GenLSP integration
**Reusable**: PARTIAL - Needs modernization **Key Learning**: Use GenLSP library for transport,
custom logic for analysis

### Bumblebee ML Integration (crisstal)

**What**: Local ML inference with Bumblebee **Where**: `garden/crisstal/lib/crisstal/ml/`
**Result**: Works but memory-intensive **Reusable**: PARTIAL - Good for specific use cases **Key
Learning**: Pre-load models, use batching, monitor memory

### Multi-Tenant Schema (prismatic)

**What**: Tenant isolation via Ecto schema prefix **Where**:
`garden/prismatic/lib/prismatic/tenant/` **Result**: Complex, requires careful extraction
**Reusable**: CAREFUL - Consider Triplex library instead **Key Learning**: Multi-tenancy adds
significant complexity

### HuggingFace Client (prismatic-legacy)

**What**: Complete HuggingFace API client with model download **Where**:
`garden/prismatic-legacy/lib/hugging_face/` **Result**: Functional but API evolved **Reusable**:
NEEDS UPDATE - API version upgrade required **Key Learning**: External APIs evolve, keep clients
current

---

## Deprecated / Don't Use ❌

### HTTPoison HTTP Client (hydra, older projects)

**What**: HTTP client library **Where**: Various legacy projects **Why Deprecated**: Req/Finch are
better, more modern **Alternative**: Use `Req` for HTTP requests **Migration**: Replace
`HTTPoison.get` with `Req.get`

### Distillery Releases (hydra)

**What**: Release management tool **Where**: `garden/hydra/rel/` **Why Deprecated**: Mix releases
are built-in since Elixir 1.9 **Alternative**: Use native `mix release` **Migration**: Remove
Distillery, use `mix release`

### Poison JSON (older projects)

**What**: JSON encoding/decoding **Where**: Various legacy projects **Why Deprecated**: Jason is
faster and standard **Alternative**: Use `Jason` **Migration**: Replace `Poison.encode` with `Jason.encode`

### Custom HTTP Server (older projects)

**What**: Mochiweb, Cowboy direct usage **Where**: Very old code **Why Deprecated**: Use Bandit or
Phoenix **Alternative**: Phoenix with Bandit

### File-based Configuration (older projects)

**What**: Config files in `config/` with compile-time values **Where**: Legacy patterns **Why
Deprecated**: Runtime configuration is better **Alternative**: Use `config/runtime.exs`

---

## Never Finished / Abandoned 🚫

### PRISM Pattern Recognition (prism)

**What**: Behavioral analysis framework **Where**: `garden/prism/README.md` **Status**: Planning
only, never implemented **Useful For**: Reading spec for ideas

### Complete NLP Framework (prismatic-legacy)

**What**: Full NLP pipeline with entity extraction **Where**: `garden/prismatic-legacy/lib/nlp/`
**Status**: Partially implemented, abandoned **Useful For**: Reference for document parsing patterns

---

## Technology Evolution Timeline


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
2015-2017: HTTPoison, Distillery, Poison
           ↓
2018-2020: Phoenix 1.4-1.5, LiveView early
           ↓
2021-2022: Phoenix 1.6, Broadway, Bumblebee
           ↓
2023-2024: Phoenix 1.7-1.8, Bandit, Req, Jason
           ↓
2025:      Current stack (sig, prismatic-platform)
```

## Quick Decision Guide

| If you need... | Check first | Don't use | |----------------|-------------|-----------| | HTTP
Client | Req | HTTPoison | | JSON | Jason | Poison | | Releases | mix release | Distillery | | Web
Server | Bandit | Cowboy direct | | ML Local | Bumblebee (careful) | Custom | | Graph DB | kuzu-ex |
Custom client | | Browser | browser-scout | Playwright direct |

---

**Fragment ID**: garden-tried-what-where **Purpose**: Learn from history, don't repeat mistakes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
