
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/garden-extract`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /garden-extract - Command Specification

**Command**: `/garden-extract` **Agent**: `garden-extractor` **Category**: development **Priority**:
normal

## Description

Extract and adapt code components from garden legacy repositories into the current Prismatic
Platform with intelligent namespace adaptation and dependency resolution.

## Command Specification

`command-spec yaml command-spec: id: "garden-extract" name: "/garden-extract" version: "1.0.0" agent: "garden-extractor" invocation: prefix: "/" argument_hint: "[COMPONENT] [--from=REPO] [--to=PATH] [--preview] [--adapt]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "component" position: 1 required: true type: "string" description: "Component to extract (blackboard, llm_middleware, osint_providers, etc.)" - name: "from" flag: "--from" required: false type: "string" description: "Source repository (sig, prismatic, prismatic-legacy, etc.)" - name: "to" flag: "--to" required: false type: "string" description: "Target path in current project" - name: "preview" flag: "--preview" required: false type: "boolean" description: "Preview extraction without making changes" - name: "adapt" flag: "--adapt" required: false type: "boolean" default: true description: "Adapt namespaces to current project" - name: "list" flag: "--list" required: false type: "boolean" description: "List all extractable components" metadata: category: "development" priority: "normal" source: ".aiad/commands/garden-extract.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Extractable Components

### Tier 1: High Value (Ready)

| Component | Source | Files | Complexity | |-----------|--------|-------|------------| |
`blackboard` | sig | ~10 | Medium | | `llm_middleware` | prismatic | ~8 | Low | | `osint_providers`
| sig | ~50 | High | | `adr_management` | sig | ~5 | Low | | `multi_level_cache` | platform | ~6 |
Low |

### Tier 2: Medium Value (Adaptation Required)

| Component | Source | Files | Complexity | |-----------|--------|-------|------------| |
`hugging_face_client` | prismatic-legacy | ~12 | Medium | | `nlp_framework` | prismatic-legacy | ~15
| Medium | | `lsp_server` | code-weaver | ~20 | High | | `chat_commands` | prismatic-legacy | ~8 |
Medium |

## Usage Examples

### List Available Components

```bash
/garden-extract --list

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Output:

```
Extractable Components from Garden
==================================

Tier 1 (Ready):
  blackboard          - AI coordination via shared spaces (sig)
  llm_middleware      - Pluggable LLM middleware chain (prismatic)
  osint_providers     - 250+ registry providers (sig)
  adr_management      - ADR lifecycle management (sig)
  multi_level_cache   - Nebulex distributed cache (platform)

Tier 2 (Requires Adaptation):
  hugging_face_client - HuggingFace API client (prismatic-legacy)
  nlp_framework       - Document processing (prismatic-legacy)
  lsp_server          - Language Server Protocol (code-weaver)
  chat_commands       - Chat command registry (prismatic-legacy)

Use: /garden-extract [component] --from=[repo] --preview
```

### Preview Extraction

```bash
/garden-extract blackboard --from=sig --preview
```

Output:

```
Extraction Preview: blackboard from sig
=======================================

Source: garden/sig/lib/sig/blackboard/
Target: apps/prismatic_agents/lib/prismatic_agents/blackboard/

Files to extract:
  sig/blackboard/blackboard.ex      → prismatic_agents/blackboard/blackboard.ex
  sig/blackboard/space.ex           → prismatic_agents/blackboard/space.ex
  sig/blackboard/entry.ex           → prismatic_agents/blackboard/entry.ex
  sig/blackboard/supervisor.ex      → prismatic_agents/blackboard/supervisor.ex

Namespace adaptation:
  Sig.Blackboard         → PrismaticAgents.Blackboard
  Sig.Blackboard.Space   → PrismaticAgents.Blackboard.Space
  Sig.Blackboard.Entry   → PrismaticAgents.Blackboard.Entry

Dependencies required:
  - phoenix_pubsub (already present)

Tests to migrate: 4 files

No conflicts detected.

Run without --preview to execute extraction.
```

### Execute Extraction

```bash
/garden-extract blackboard --from=sig --to=apps/prismatic_agents
```

Output:

```
Extracting: blackboard from sig
===============================

[1/4] Creating target directory...
      apps/prismatic_agents/lib/prismatic_agents/blackboard/

[2/4] Extracting and adapting files...
      ✓ blackboard.ex (Sig → PrismaticAgents)
      ✓ space.ex (Sig → PrismaticAgents)
      ✓ entry.ex (Sig → PrismaticAgents)
      ✓ supervisor.ex (Sig → PrismaticAgents)

[3/4] Updating internal references...
      ✓ Updated 12 module references
      ✓ Updated 4 alias declarations

[4/4] Migrating tests...
      ✓ test/prismatic_agents/blackboard_test.exs
      ✓ test/prismatic_agents/blackboard/space_test.exs

Extraction Complete!
====================

Files created: 6
Lines of code: 423
Tests migrated: 2

Next steps:
1. Add to supervision tree in application.ex
2. Run: mix compile --warnings-as-errors
3. Run: mix test test/prismatic_agents/blackboard/
4. Update documentation

Knowledge base updated: garden-knowledge-base.kb.md
```

### Extract with Custom Target

```bash
/garden-extract osint_providers --from=sig --to=apps/prismatic_osint_sources/lib/prismatic_osint_sources/providers
```

### Extract Without Adaptation

```bash
/garden-extract hugging_face_client --from=prismatic-legacy --adapt=false
```

## Extraction Process

### Phase 1: Analysis 1. Locate component in source repository 2. Identify all related modules 3.
Map internal dependencies 4. Check for conflicts with existing code

### Phase 2: Extraction 1. Create target directory structure 2. Copy source files 3. Apply namespace
transformations 4. Update internal references

### Phase 3: Integration 1. Check for missing dependencies 2. Suggest mix.exs additions 3. Verify
compilation 4. Migrate associated tests

### Phase 4: Documentation 1. Update knowledge base 2. Mark component as extracted 3. Generate usage
documentation

## Namespace Mapping

```yaml
default_mappings:
  sig: "Prismatic"
  prismatic: "Prismatic"
  prismatic_legacy: "Prismatic"
  code_weaver: "PrismaticCodeIntel"
  platform: "Prismatic"
  crisstal: "PrismaticScraping"
```

## Safety Features

- **Preview Mode**: Always preview before extracting - **Conflict Detection**: Warns about namespace
conflicts - **Rollback**: Can undo recent extractions - **Test Migration**: Includes associated
tests - **Documentation**: Auto-generates docs

## Related Commands

- `/garden-explore` - Explore before extracting - `/garden-search` - Find specific patterns -
`/garden-analyze` - Deep analysis - `/garden-sync` - Update repositories

---

**Classification**: Development Utility **Doctrine**: Prismatic Neuroevolution **Status**:
Production Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
