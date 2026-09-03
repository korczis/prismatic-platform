# Source Archive Automation Pipeline

**AUTOMATED SOURCE ARCHIVING FOR AI/LLM CONTEXT SHARING**

This pipeline automates source archive creation with quality integration, session context, and
multi-platform upload support.

## Machine-Readable Specification

`pipeline-spec yaml name: source-archive-automation version: "1.0.0" category: archive priority: 5 # Normal priority authority: "ARCHER SUPREME" # TRIGGER CONFIGURATION trigger_events: - on_tag_push # Archive on new version tags - on_deployment # Archive before deployments - on_major_milestone # Archive on significant achievements - schedule: "0 0 * * 0" # Weekly archive (Sunday midnight) - manual: "/archive" # Manual trigger via command # ENFORCEMENT enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: optional bypass_allowed: true # MYCELIAL INTEGRATION mycelial_intelligence: generation: 15 network_role: "archive_coordinator" propagation_channels: primary: "mcp:archive_core" secondary: "mcp:quality_score" quality_integration: true # INPUTS inputs: - source_files: "apps/**/*.ex" - config_files: "config/**/*.exs" - aiad_ecosystem: ".aiad/**" - claude_ecosystem: ".claude/**" - documentation: "**/*.md" - quality_state: ".claude/quality-dna/current-state.json" - session_context: ".claude/session-context/LATEST_SESSION.md" # OUTPUTS outputs: - archive: "prismatic-platform-*.zip" - manifest: "prismatic-platform-*.manifest.json" - upload_status: ".aiad/archive/upload-status.json" - archive_history: ".aiad/archive/history.jsonl" # STAGE DEFINITIONS stages: - stage_1_quality_check - stage_2_session_capture - stage_3_archive_creation - stage_4_manifest_generation - stage_5_quality_enrichment - stage_6_upload_distribution - stage_7_history_update - stage_8_notification # CONFIGURATION OPTIONS options: default_mode: "balanced" include_quality: true include_session: true manifest_required: true upload_targets: - chatgpt: false - s3: false - fly: false metadata: author: "ARCHER SUPREME" tags: ["archive", "automation", "ai-context", "chatgpt", "claude"] created_at: "2025-12-28" updated_at: "2025-12-28"`

---

## Pipeline Architecture

```
                    SOURCE ARCHIVE AUTOMATION PIPELINE
+-------------------------------------------------------------------------+
|                                                                         |
|  STAGE 1               STAGE 2               STAGE 3                    |
|  QUALITY CHECK         SESSION CAPTURE       ARCHIVE CREATION           |
|  +-------------+       +-------------+       +-------------+            |
|  | Load quality|  -->  | Capture     |  -->  | Execute     |            |
|  | DNA state   |       | session ctx |       | pack-sources|            |
|  | Verify 100% |       | Get latest  |       | with opts   |            |
|  +-------------+       +-------------+       +-------------+            |
|         |                    |                    |                     |
|         v                    v                    v                     |
|  +-------------+       +-------------+       +-------------+            |
|  | STAGE 4     |       | STAGE 5     |       | STAGE 6     |            |
|  | MANIFEST    |       | QUALITY     |       | UPLOAD      |            |
|  | GENERATION  |       | ENRICHMENT  |       | DISTRIBUTION|            |
|  +-------------+       +-------------+       +-------------+            |
|         |                    |                    |                     |
|         +--------------------+--------------------+                     |
|                              |                                          |
|                              v                                          |
|                    +-----------------+                                  |
|                    | STAGE 7 & 8     |                                  |
|                    | HISTORY UPDATE  |                                  |
|                    | NOTIFICATION    |                                  |
|                    +-----------------+                                  |
|                                                                         |
+-------------------------------------------------------------------------+
```

---

## Stage Definitions

### Stage 1: Quality Check

```yaml
stage_1_quality_check:
  purpose: "Verify platform quality before archiving"
  tools:
    - mix: "quality.gates --fast"
    - read: ".claude/quality-dna/current-state.json"

  validation:
    quality_score_minimum: 95
    compilation_warnings: 0
    credo_violations: 0

  outputs:
    quality_score: integer
    quality_status: string
```

### Stage 2: Session Capture

```yaml
stage_2_session_capture:
  purpose: "Capture current session context"
  tools:
    - read: ".claude/session-context/LATEST_SESSION.md"
    - copy: "session-context → archive"

  outputs:
    session_file: path
    session_summary: string
```

### Stage 3: Archive Creation

```yaml
stage_3_archive_creation:
  purpose: "Create source archive using pack-sources.sh"
  tools:
    - bash: "./scripts/pack-sources.sh"
    - mix: "pack"

  parameters:
    profile: "balanced | core | full | llm-max"
    manifest: true
    session: true

  outputs:
    archive_path: path
    archive_size: bytes
```

### Stage 4: Manifest Generation

```yaml
stage_4_manifest_generation:
  purpose: "Generate comprehensive manifest"
  auto: true  # Generated by pack-sources.sh

  outputs:
    manifest_path: path
    manifest_version: "2.1.0"
```

### Stage 5: Quality Enrichment

```yaml
stage_5_quality_enrichment:
  purpose: "Manifest is automatically generated by pack-sources.sh"
  tools:
    - bash: "./scripts/pack-sources.sh"

  outputs:
    - manifest with exclusion telemetry
    - breakdown by extension/app/directory
```

### Stage 6: Upload Distribution

```yaml
stage_6_upload_distribution:
  purpose: "Distribute archive to configured targets"
  conditional: true  # Only if upload targets configured

  targets:
    chatgpt:
      enabled: false
      requires: "OPENAI_API_KEY"
      api: "files"

    s3:
      enabled: false
      requires: "PRISMATIC_S3_BUCKET"
      path: "/archives/"

    fly:
      enabled: false
      requires: "FLY_APP_NAME"
      path: "/opt/archives/"
```

### Stage 7: History Update

```yaml
stage_7_history_update:
  purpose: "Update archive history log"
  tools:
    - append: ".aiad/archive/history.jsonl"

  record:
    timestamp: datetime
    archive: path
    size: bytes
    quality_score: integer
    mode: string
    git_commit: string
```

### Stage 8: Notification

```yaml
stage_8_notification:
  purpose: "Notify completion and results"
  channels:
    - console: always
    - mcp: "mcp:archive:complete"

  message:
    - archive_created
    - size
    - quality_score
    - upload_status
```

---

## Usage

### CLI Triggers

```bash
# Standard archive (balanced profile)
mix pack

# Fast archive (core profile)
mix pack --profile core

# Full archive
mix pack --profile full

# Largest LLM upload
mix pack --profile llm-max
```

### MCP Triggers

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "pack.create",
    "arguments": {
      "mode": "balanced",
      "quality": true,
      "manifest": true
    }
  }
}
```

### Scheduled Triggers

- **Weekly**: Sunday midnight UTC - **On Tag**: When version tags are pushed - **On Deploy**: Before
production deployments

---

## Integration Points

### Quality DNA Integration

```elixir
# Reads quality score from
".claude/quality-dna/current-state.json"

# Adds to manifest
%{
  "quality" => %{
    "score" => 100,
    "source" => "quality-dna",
    "status" => "legendary"
  }
}
```

### Session Context Integration

```bash
# Includes in archive
.claude/session-context/LATEST_SESSION.md
.claude/session-context/2025-12-28-*.md
```

### MCP Tool Integration

```elixir
# Available MCP tools
Prismatic.MCP.Tools.Pack.tool_definitions()
# => ["pack.create", "pack.fast", "pack.full", "pack.estimate"]
```

---

## Metrics

| Metric | Target | Description | |--------|--------|-------------| | Archive Creation Time | <60s |
Fast mode | | Archive Creation Time | <300s | Full mode | | Manifest Generation | <5s | With quality
| | Upload Time (ChatGPT) | <120s | 512MB limit | | Quality Score | 100/100 | Legendary |

---

## Related Resources

- **Script**: `scripts/pack-sources.sh` (canonical packer, v6 — single source of truth)
- **Mix Tasks**: `mix pack`, `mix pack.fast`, `mix pack.full`, `mix pack.chatgpt`, `mix pack.estimate`
- **MCP Tools**: `pack.create`, `pack.fast`, `pack.full`
- **Profiles**: 14 profiles (default, balanced, core, claude, chatgpt, bugfix, infra, product, dd, promo, analyst, full, llm-max, forensic)
- **Docs**: `docs/ops/archive-profiles.md` — full operational guide

---

**Authority**: ARCHER SUPREME **Classification**: ARCHIVE AUTOMATION | AI CONTEXT | DEPLOYMENT
SUPPORT **Evolution Status**: v1.0.0 (Quality-Integrated)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
