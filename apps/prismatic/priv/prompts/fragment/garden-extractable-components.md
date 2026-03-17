+++
title = "Garden Extractable Components Fragment"
description = "Comprehensive catalog of extractable components from garden repositories for injection into prompts"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "garden-extractable-components"]
source = "aiad/fragments"
source_file = ".aiad/fragments/garden-extractable-components.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 915
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Extractable Components Fragment

Comprehensive catalog of extractable components from garden repositories for injection into prompts
and agent contexts.

## Fragment Specification

`fragment-spec yaml id: "garden-extractable-components" version: "1.0.0" type: "catalog" inject_into: ["agents", "commands", "prompts"] auto_update: true source: "garden/GARDEN_CATALOG.yaml"`

## Tier 1: High Value - Ready for Extraction

### Blackboard Architecture

```yaml
id: blackboard
source: sig
path: garden/sig/lib/sig/blackboard/
files: 4
lines: ~400
complexity: medium

description: |
  Distributed AI coordination via shared knowledge spaces.
  Enables multi-agent collaboration through event-driven updates.

modules:
  - Sig.Blackboard → PrismaticAgents.Blackboard
  - Sig.Blackboard.Space → PrismaticAgents.Blackboard.Space
  - Sig.Blackboard.Entry → PrismaticAgents.Blackboard.Entry
  - Sig.Blackboard.Supervisor → PrismaticAgents.Blackboard.Supervisor

dependencies:
  internal: [GenServer, PubSub]
  external: [phoenix_pubsub]

target: apps/prismatic_agents/lib/prismatic_agents/blackboard/

usage: |
  {:ok, space} = Blackboard.create_space(:ai_coordination)
  Blackboard.post(space, :goal, %{objective: "complete task"})
  entries = Blackboard.query(space, :goal)

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### LLM Middleware Pipeline

```yaml
id: llm_middleware
source: prismatic
path: garden/prismatic/lib/prismatic/llm/middleware/
files: 8
lines: ~600
complexity: low

description: |
  Pluggable middleware chain for LLM interactions.
  Supports request/response transformation, caching, rate limiting.

modules:
  - Prismatic.LLM.Middleware.Behaviour
  - Prismatic.LLM.Middleware.Cache
  - Prismatic.LLM.Middleware.RateLimit
  - Prismatic.LLM.Middleware.Logger
  - Prismatic.LLM.Middleware.Retry

dependencies:
  internal: []
  external: [req, jason, cachex]

target: apps/prismatic_llm/lib/prismatic_llm/middleware/

usage: |
  pipeline = [
    {Middleware.Cache, ttl: 3600},
    {Middleware.RateLimit, requests_per_minute: 60},
    {Middleware.Logger, level: :info}
  ]
  {:ok, response} = LLM.complete(prompt, middleware: pipeline)
```

### OSINT Provider System

```yaml
id: osint_providers
source: sig
path: garden/sig/lib/sig/providers/
files: 50+
lines: ~4200
complexity: high

description: |
  Behavior-based provider system for 250+ Czech registries.
  Unified interface for data extraction and normalization.

modules:
  - Sig.Providers.Behaviour → PrismaticOsintSources.Providers.Behaviour
  - Sig.Providers.Ares → PrismaticOsintSources.Adapters.Ares
  - Sig.Providers.Justice → PrismaticOsintSources.Adapters.Justice
  - "... 47 more providers"

dependencies:
  internal: [Tesla, Floki]
  external: [req, floki, sweet_xml]

target: apps/prismatic_osint_sources/lib/prismatic_osint_sources/providers/

usage: |
  {:ok, data} = Provider.fetch(:ares, ico: "12345678")
  {:ok, normalized} = Provider.normalize(:ares, data)
```

### ADR Management System

```yaml
id: adr_management
source: sig
path: garden/sig/lib/mix/tasks/adr/
files: 5
lines: ~350
complexity: low

description: |
  Architecture Decision Records lifecycle management.
  Mix tasks for creating, updating, and querying ADRs.

modules:
  - Mix.Tasks.Adr.New
  - Mix.Tasks.Adr.List
  - Mix.Tasks.Adr.Status
  - Mix.Tasks.Adr.Link

dependencies:
  internal: []
  external: [earmark, toml]

target: apps/prismatic/lib/mix/tasks/adr/

usage: |
  mix adr.new "Use Blackboard for AI Coordination"
  mix adr.list --status=accepted
  mix adr.link ADR-0001 ADR-0025
```

### Multi-Level Cache

```yaml
id: multi_level_cache
source: platform
path: garden/platform/apps/insighter/lib/insighter/cache/
files: 6
lines: ~300
complexity: low

description: |
  Nebulex-based distributed caching with multiple levels.
  Local, partitioned, and replicated cache support.

modules:
  - Insighter.Cache → PrismaticStorage.Cache
  - Insighter.Cache.Local → PrismaticStorage.Cache.Local
  - Insighter.Cache.Partitioned → PrismaticStorage.Cache.Partitioned

dependencies:
  internal: []
  external: [nebulex, cachex]

target: apps/prismatic_storage_core/lib/prismatic_storage_core/cache/

usage: |
  Cache.put(:user, user_id, user_data, ttl: 3600)
  {:ok, user} = Cache.get(:user, user_id)
  Cache.invalidate(:user, user_id)
```

## Tier 2: Medium Value - Requires Adaptation

### Hugging Face Client

```yaml
id: hugging_face_client
source: prismatic-legacy
path: garden/prismatic-legacy/lib/hugging_face/
files: 12
lines: ~800
complexity: medium

description: |
  Complete HuggingFace API client with model management.
  Supports inference, model download, dataset access.

modules:
  - HuggingFace.Client
  - HuggingFace.Models
  - HuggingFace.Inference
  - HuggingFace.Datasets

adaptation_required:
  - Update to latest HF API
  - Replace HTTPoison with Req
  - Add streaming support
```

### NLP Document Framework

```yaml
id: nlp_framework
source: prismatic-legacy
path: garden/prismatic-legacy/lib/nlp/
files: 15
lines: ~1200
complexity: medium

description: |
  Document parsing and sentence extraction framework.
  Protocol-based extensibility for multiple formats.

modules:
  - NLP.Document
  - NLP.Document.Parser
  - NLP.Document.Sentence
  - NLP.Document.Position

adaptation_required:
  - Update to modern Elixir patterns
  - Add support for new document types
  - Improve performance
```

### LSP Server

```yaml
id: lsp_server
source: code-weaver
path: garden/code-weaver/lib/code_weaver/lsp/
files: 20
lines: ~1500
complexity: high

description: |
  Full Language Server Protocol implementation.
  Multi-transport support (stdio, TCP, WebSocket).

modules:
  - CodeWeaver.LSP.Server
  - CodeWeaver.LSP.Handler
  - CodeWeaver.LSP.Transport
  - CodeWeaver.LSP.Protocol

adaptation_required:
  - Integrate with existing GenLSP
  - Add Elixir-specific features
  - Performance optimization
```

## Tier 3: Reference Value

### Chat Command System

```yaml
id: chat_commands
source: prismatic-legacy
path: garden/prismatic-legacy/lib/prismatic/chat/command/
use_for: "Inspiration for CLI command systems"
```

### Browser Worker Pool

```yaml
id: browser_pool
source: prismatic-legacy, crisstal
paths:
  - garden/prismatic-legacy/lib/prismatic/browsers/
  - garden/crisstal/lib/crisstal/browser/
use_for: "Web scraping infrastructure patterns"
```

### Graph Database Integration

```yaml
id: graph_integration
source: platform, prismatic, crisstal
use_for: "Relationship modeling patterns"
```

## Usage in Prompts

Include full catalog:

```
{{include:garden-extractable-components}}
```

Include specific tier:

```
{{include:garden-extractable-components#tier1}}
```

Include specific component:

```
{{include:garden-extractable-components#blackboard}}
```

---

**Fragment ID**: garden-extractable-components **Version**: 1.0.0 **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
