# Universal Workflow Definition System (UWDS)

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-12-05

---

## Overview

UWDS is an **LLM-agnostic workflow definition standard** that enables consistent AI assistant behavior across multiple providers (Claude Code, Gemini, Zed, etc.).

### Key Benefits

- **Provider Independence**: Same workflows work across Claude, Gemini, Zed
- **Modular Knowledge**: Chunked documentation for efficient context usage
- **Session Continuity**: Cross-provider session state synchronization
- **Automatic Startup**: Enforced workflows on every session start
- **Quality Enforcement**: Integrated QDP tracking across providers

---

## Architecture

```
.aiad/
├── universal/
│   ├── schemas/
│   │   ├── uwds-schema.json           # UWDS workflow schema
│   │   └── knowledge-chunk-schema.json # Knowledge chunk schema
│   ├── workflows/
│   │   └── startup-workflow.uwds.yaml  # Universal startup workflow
│   └── README.md                       # This file
├── knowledge-chunks/
│   ├── platform-core-rules.chunk.yaml  # Core platform rules
│   ├── quality-requirements.chunk.yaml # Quality gate requirements
│   ├── agent-registry-summary.chunk.yaml
│   └── command-registry-summary.chunk.yaml
├── providers/
│   ├── claude/adapter.yaml             # Claude Code adapter
│   ├── gemini/adapter.yaml             # Gemini adapter
│   └── zed/adapter.yaml                # Zed Editor adapter
└── sync/
    ├── session-sync-protocol.yaml      # Sync protocol definition
    └── current-session.yaml            # Current session state
```

---

## Quick Start

### For Claude Code

Claude Code automatically loads UWDS on startup via:
1. `CLAUDE.md` references UWDS components
2. Session startup workflow executes automatically
3. Knowledge chunks loaded based on priority

### For Gemini

```python
# Load UWDS knowledge chunks
with open('.aiad/knowledge-chunks/platform-core-rules.chunk.yaml') as f:
    rules = yaml.safe_load(f)
    # Apply rules to session
```

### For Zed

```bash
# UWDS components available via terminal
cat .aiad/universal/workflows/startup-workflow.uwds.yaml
```

---

## Components

### 1. UWDS Schema (`schemas/uwds-schema.json`)

Defines the structure for universal workflows:

```yaml
uwds_version: "1.0.0"

workflow:
  id: "workflow-id"
  name: "Human-readable name"
  classification: "P0-MANDATORY"
  trigger:
    type: "session-start"

phases:
  - id: "phase-0"
    name: "Phase Name"
    actions:
      - type: "read-file"
        params:
          path: "file.md"
```

**Action Types**:
- `read-file`, `read-files`: File reading
- `glob-files`, `grep-search`: File search
- `execute-command`: Shell execution
- `validate`: Condition checking
- `generate-output`, `display-message`: Output
- `conditional`, `loop`, `parallel`: Control flow
- `call-workflow`: Workflow composition

### 2. Knowledge Chunks (`knowledge-chunks/`)

Modular documentation units (500-1500 tokens each):

```yaml
chunk_id: "platform-core-rules"
category: "platform-rules"
priority: "P0-MANDATORY"
max_tokens: 1500

content:
  title: "Platform Core Rules"
  summary: "Brief summary for context-limited scenarios"
  body: |
    ## Full documentation content
    ...
```

**Categories**:
- `platform-rules`: Core requirements
- `quality-requirements`: Quality gates
- `agent-registry`: Agent catalog
- `command-reference`: Command catalog

### 3. Provider Adapters (`providers/`)

Map UWDS actions to provider-specific tools:

```yaml
provider:
  id: "claude"
  name: "Claude Code"

tool_mapping:
  read-file:
    tool: "Read"
    params_map:
      path: "file_path"
```

### 4. Session Sync (`sync/`)

Cross-provider session state:

```yaml
session_id: "2025-12-05-task"
provider: "claude"
mission:
  description: "Current task"
  status: "active"

actions:
  - timestamp: "2025-12-05T10:00:00Z"
    type: "create_file"
    description: "Created feature"

next_steps:
  - priority: 1
    description: "Next task"
```

---

## Startup Workflow

The universal startup workflow (`startup-workflow.uwds.yaml`) executes automatically:

1. **Phase 0**: Environment Detection
   - Detect LLM provider
   - Verify UWDS support

2. **Phase 1**: Documentation Currency Check
   - Load CLAUDE.md, AGENT_REGISTRY.md, AIAD README
   - Warn if documents >7 days old

3. **Phase 2**: Session Context Loading
   - Find latest session context
   - Parse previous session state

4. **Phase 3**: Platform State Analysis
   - Check compilation status
   - Get quality score

5. **Phase 4**: Knowledge Chunk Loading
   - Load mandatory chunks
   - Load applicable optional chunks

6. **Phase 5**: Command Registration
   - Register AIAD commands with provider

7. **Phase 6**: Debrief Generation
   - Generate session summary
   - Show recommendations

8. **Phase 7**: Await Directive
   - Signal readiness
   - Wait for user input

---

## Provider Support Matrix

| Feature | Claude | Gemini | Zed |
|---------|--------|--------|-----|
| Parallel tools | Yes | No | Yes |
| File operations | Yes | Yes | Yes |
| Command execution | Yes | Python | Terminal |
| Web access | Yes | Yes | No |
| Subagents | Yes | No | No |
| Todo tracking | Yes | No | No |
| Max context | 200K | 1M | 128K |

---

## Usage Examples

### Loading Knowledge Chunks

```yaml
# In workflow definition
knowledge_requirements:
  mandatory:
    - chunk_id: "platform-core-rules"
      path: ".aiad/knowledge-chunks/platform-core-rules.chunk.yaml"
```

### Cross-Provider Handoff

```yaml
# Session state automatically synced to:
.aiad/sync/current-session.yaml

# Any provider can read and continue
```

### Custom Workflows

```yaml
# Create .aiad/universal/workflows/my-workflow.uwds.yaml
uwds_version: "1.0.0"

workflow:
  id: "my-workflow"
  trigger:
    type: "command"
    command: "/my-command"

phases:
  - id: "phase-0"
    actions:
      - type: "execute-command"
        params:
          command: "mix my_task"
```

---

## Integration with AIAD

UWDS is part of the AIAD (AI-Assisted Development) ecosystem:

- **AIAD Agents**: 251 agents accessible via UWDS workflows
- **AIAD Commands**: 94 commands registerable through UWDS
- **AIAD Quality**: QDP enforcement integrated into sync state

---

## Roadmap

### Phase 1 (Complete)
- UWDS schema definition
- Knowledge chunk architecture
- Provider adapters (Claude, Gemini, Zed)
- Session sync protocol

### Phase 2 (Planned)
- UWDS loader implementation
- Cross-provider testing
- Additional provider adapters

### Phase 3 (Future)
- Real-time sync via MCP
- Workflow marketplace
- Visual workflow editor

---

## Contributing

1. Create workflows in `.aiad/universal/workflows/`
2. Add knowledge chunks to `.aiad/knowledge-chunks/`
3. Update provider adapters as needed
4. Test across providers

---

**Built for provider independence. Designed for consistency. Ready for any LLM.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
