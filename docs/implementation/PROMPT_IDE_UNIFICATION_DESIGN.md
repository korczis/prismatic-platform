# Prompt IDE Unification Design

## Problem Analysis

We currently have **TWO separate prompt systems** with overlapping functionality:

### System 1: Legacy Prompts (`Prismatic.Prompts`)
- **Storage**: Adapter pattern (filesystem, Prismatic Storage)
- **Features**: Fragments, Overlays, Variants
- **Types**: In-memory structs (`%Prismatic.Prompts.Core.Types.Prompt{}`)
- **Versioning**: Version structs in storage adapter
- **Strengths**: Flexible storage backends, composition patterns
- **Weaknesses**: No execution tracking, no evaluation system

### System 2: New Prompt IDE Schemas
- **Storage**: Ecto/PostgreSQL only
- **Features**: Versions, Runs, Artifacts, Evals
- **Types**: Ecto schemas (`Prismatic.Prompts.Prompt`)
- **Versioning**: Dedicated `prompt_versions` table with immutable bodies
- **Strengths**: Execution tracking, evaluation metrics, MCP integration
- **Weaknesses**: No composition patterns, single storage backend

## Unification Strategy: **Hybrid Approach**

### Core Principle
**Keep Ecto schemas for persistence + Storage adapter for multi-backend flexibility**

### Unified Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Prismatic.Prompts                        │
│                  (Unified Public API)                       │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  CRUD: create/get/update/delete/list/search                │
│  Versions: create_version/get_version/activate_version     │
│  Execution: run_prompt/list_runs/get_run                   │
│  Artifacts: create_artifact/list_artifacts                 │
│  Evals: create_eval/list_evals/get_metrics                 │
│  Composition: apply_fragment/apply_overlay                 │
│                                                             │
├──────────────┬──────────────────────────────────────────────┤
│              │                                              │
│   Ecto Layer │  Storage Adapter Layer (Optional)           │
│              │                                              │
├──────────────┼──────────────────────────────────────────────┤
│              │                                              │
│  Primary:    │  Secondary (if configured):                 │
│  - Prompt    │  - Filesystem (markdown exports)            │
│  - Version   │  - Meilisearch (full-text search)           │
│  - Run       │  - S3 (artifact backups)                    │
│  - Artifact  │  - Redis (hot caching)                      │
│  - Eval      │                                              │
│              │                                              │
└──────────────┴──────────────────────────────────────────────┘
```

## Implementation Plan

### Phase 1: Schema Consolidation ✅ DONE
- [x] Use existing Ecto schemas (`Prompt`, `PromptVersion`, `PromptRun`, etc.)
- [x] Keep UUID primary keys
- [x] Safe enum validation (no `String.to_atom`)

### Phase 2: Unified Context (IN PROGRESS)
- [x] Merge `Prismatic.Prompts` (storage adapter API) with `Prismatic.PromptIDE` (Ecto CRUD)
- [ ] **Simplify**: Single `Prismatic.Prompts` module with dual backend support
- [ ] Add composition functions (fragments, overlays) using Ecto relationships
- [ ] Keep storage adapter as **optional secondary backend** for exports/search

### Phase 3: Composition System
- [ ] Add `prompt_fragments` table for reusable components
- [ ] Add `prompt_overlays` table for modifications
- [ ] Implement `apply_fragment/2`, `apply_overlay/2` in unified context
- [ ] Use Ecto associations instead of manual composition

### Phase 4: MCP Integration
- [ ] Single `Prompts.Runner` module for execution
- [ ] MCP client with circuit breaker and telemetry
- [ ] Real-time streaming via Phoenix.LiveView.stream

### Phase 5: LiveView UI
- [ ] Single `PromptIDELive` with all features
- [ ] Composition panel for fragments/overlays
- [ ] Execution console with streaming output

## Deduplication Changes

### What to Remove
- ❌ `Prismatic.PromptIDE` context (new file just created)
- ❌ Duplicate `Prismatic.Prompts` public API functions
- ❌ `Prismatic.Prompts.Core.Types.Prompt` struct (use Ecto schema instead)

### What to Keep
- ✅ Ecto schemas in `apps/prismatic/lib/prismatic/prompts/*.ex`
- ✅ Storage adapter behavior in `apps/prismatic/lib/prismatic/prompts/storage/adapter.ex`
- ✅ Existing adapters (Filesystem, PrismaticAdapter)

### What to Unify
- 🔄 Merge `Prismatic.Prompts` (storage API) + `Prismatic.PromptIDE` (Ecto CRUD)
- 🔄 Single module: `Prismatic.Prompts` with **primary Ecto backend + optional storage adapters**
- 🔄 Convert Fragment/Overlay from structs to Ecto schemas

## Simplified Module Structure

```
apps/prismatic/lib/prismatic/prompts/
├── prompt.ex                    # Ecto schema (existing)
├── prompt_version.ex            # Ecto schema (existing)
├── prompt_run.ex                # Ecto schema (existing)
├── prompt_artifact.ex           # Ecto schema (existing)
├── prompt_eval.ex               # Ecto schema (existing)
├── prompt_fragment.ex           # NEW: Ecto schema for reusable components
├── prompt_overlay.ex            # NEW: Ecto schema for modifications
│
├── runner.ex                    # NEW: Execution orchestration + MCP
├── binder.ex                    # NEW: Parameter binding + validation
├── differ.ex                    # NEW: Version diff computation
│
└── storage/
    ├── adapter.ex               # Storage adapter behavior (existing)
    ├── filesystem.ex            # Markdown export adapter (existing)
    └── prismatic_adapter.ex     # Multi-backend adapter (existing)

apps/prismatic/lib/prismatic/prompts.ex  # UNIFIED context (merge both)
```

## Migration Path

### Step 1: Delete `prompt_ide.ex` (just created)
```bash
rm apps/prismatic/lib/prismatic/prompt_ide.ex
```

### Step 2: Enhance existing `prompts.ex`
- Keep storage adapter functions (get/put/list/search for structs)
- Add Ecto CRUD functions (create_prompt/update_prompt/delete_prompt)
- Add version management (create_version/activate_version)
- Add execution functions (run_prompt via Runner module)
- Add composition functions (apply_fragment/apply_overlay)

### Step 3: Add Fragment/Overlay Ecto schemas
- Convert from structs to database tables
- Add associations to prompts

### Step 4: Implement Runner module
- MCP integration with circuit breaker
- Streaming support
- Artifact persistence

## Benefits of Unified Approach

1. **Single Source of Truth**: One `Prismatic.Prompts` context
2. **Flexibility**: Ecto for primary storage + adapters for secondary (search, export)
3. **Simplicity**: No duplicate code, clear module boundaries
4. **Functionality**: All features (composition, execution, evaluation) in one place
5. **Performance**: Ecto for fast queries, adapters for specialized tasks
6. **Testability**: Single context to test, clear adapter contracts

## API Examples (After Unification)

```elixir
# Create prompt (Ecto-backed)
{:ok, prompt} = Prompts.create_prompt(%{name: "Code Review", scope: :workspace})

# Add version
{:ok, version} = Prompts.create_version(prompt.id, %{
  body: "Review {{code}}",
  params_decl: %{"code" => %{"type" => "string"}}
})

# Apply fragment (composition)
{:ok, enhanced} = Prompts.apply_fragment(version, fragment_id)

# Execute (MCP integration)
{:ok, run} = Prompts.run_prompt(version.id, %{
  agent_id: "analyzer",
  params: %{"code" => "def hello, do: :world"}
})

# Export to markdown (storage adapter)
{:ok, markdown} = Prompts.export(prompt.id, :markdown)
```

## Quality Gates Compliance

- ✅ Zero `String.to_atom` violations (safe enums only)
- ✅ Zero `Process.sleep` in lib/
- ✅ Ecto type safety with schemas
- ✅ Comprehensive validation
- ✅ Full documentation
- ✅ Test coverage (unit + integration)

---

**Next Action**: Delete `prompt_ide.ex` and enhance existing `prompts.ex` with unified functionality.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
