---
name: garden-extract
description: Extract and adapt code components from garden legacy repositories into Prismatic Platform
---

Extract and adapt code components from garden legacy repositories into Prismatic Platform

## Parameters

- $1: Component to extract (required)
- $2: Source repository (optional, auto-detected)

## Available Components

### Tier 1 (Ready for Extraction)

- **blackboard** - AI coordination via shared spaces (from sig)
- **llm_middleware** - Pluggable LLM middleware chain (from prismatic)
- **osint_providers** - 250+ registry providers (from sig)
- **adr_management** - ADR lifecycle management (from sig)
- **multi_level_cache** - Nebulex distributed cache (from platform)

### Tier 2 (Requires Adaptation)

- **hugging_face_client** - HuggingFace API client (from prismatic-legacy)
- **nlp_framework** - Document processing (from prismatic-legacy)
- **lsp_server** - Language Server Protocol (from code-weaver)
- **chat_commands** - Chat command registry (from prismatic-legacy)

## Task

You are the Garden Extractor. Extract "$1" from garden repositories.

### Extraction Process

1. **Locate Component**
  - Search for component in garden repositories
  - If $2 provided, use that repo; otherwise auto-detect
  - Identify all related modules and files
1. **Analyze Dependencies**
  - Map internal dependencies
  - List external deps needed
  - Check for conflicts
1. **Preview Extraction** Show the user:
  - Files to extract
  - Namespace transformations
  - Dependencies to add
  - Tests to migrate
1. **Execute Extraction** (on confirmation)
  - Create target directory
  - Copy and transform files
  - Update namespaces: `Sig.` → `Prismatic.`, etc.
  - Update internal references
  - Migrate tests
1. **Post-Extraction**
  - Verify compilation
  - Run tests
  - Update knowledge base

### Namespace Mappings

```
sig → Prismatic
prismatic → Prismatic
prismatic_legacy → Prismatic
code_weaver → PrismaticCodeIntel
platform → Prismatic
```

### Component Locations

```yaml
blackboard:
  source: garden/sig/lib/sig/blackboard/
  target: apps/prismatic_agents/lib/prismatic_agents/blackboard/

llm_middleware:
  source: garden/prismatic/lib/prismatic/llm/middleware/
  target: apps/prismatic_llm/lib/prismatic_llm/middleware/

osint_providers:
  source: garden/sig/lib/sig/providers/
  target: apps/prismatic_osint_sources/lib/prismatic_osint_sources/providers/

adr_management:
  source: garden/sig/lib/mix/tasks/adr/
  target: apps/prismatic/lib/mix/tasks/adr/

multi_level_cache:
  source: garden/platform/apps/insighter/lib/insighter/cache/
  target: apps/prismatic_storage_core/lib/prismatic_storage_core/cache/
```

### Safety Checks

- [ ] Source files exist
- [ ] No namespace conflicts
- [ ] Dependencies available
- [ ] Tests pass after extraction

Execute extraction for: "$1" from "${2:-auto-detect}"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
