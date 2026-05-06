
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

**MANDATORY FIRST ACTION** (binding for `/pack-sources`):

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


# /pack-sources - AI-Optimized Source Archive Command

**Command Type**: Utility
**Domain**: Archive Management
**Authority**: Tactical Execution
**Created**: 2025-12-20
**AIAD Compliance**: v1.0
**Evolution**: Mycelial-Enhanced v2.0

## Command Specification

```yaml
command-spec:
  name: pack-sources
  version: "2.0.0"
  type: tactical-execution
  domain: archive-management
  evolution: mycelial-enhanced

  agent: source-archive-specialist

  description: |
    Creates optimized source archives for AI/LLM analysis (ChatGPT, Claude, Gemini).
    Features mycelial evolution options for Garden integration, session context,
    OSINT sources, and focused archive modes. Generates v2.0 manifests with
    git metadata, AI compatibility matrix, and mycelial evolution tracking.

  parameters:
    # Presets
    - name: "--fast"
      type: flag
      description: "Quick pack: no git, essential files only (~50MB)"

    - name: "--full"
      type: flag
      description: "Everything: git + archives + all docs (~400MB)"

    # Content Options
    - name: "--no-git"
      type: flag
      description: "Exclude git history (saves ~180MB)"

    - name: "--include-archives"
      type: flag
      description: "Include .claude/archives (adds ~400MB)"

    - name: "--depth"
      type: integer
      default: 5000
      description: "Git history depth (number of commits)"

    - name: "--no-docs"
      type: flag
      description: "Skip documentation files"

    # Mycelial Evolution Options
    - name: "--garden"
      type: flag
      description: "Include Garden legacy repositories (22 repos)"

    - name: "--session"
      type: flag
      default: true
      description: "Include latest session context"

    - name: "--no-session"
      type: flag
      description: "Exclude session context"

    - name: "--mycelial"
      type: flag
      description: "Include mycelial network patterns and evolution data"

    - name: "--osint"
      type: flag
      description: "Include OSINT sources and adapters metadata"

    - name: "--focus"
      type: enum
      options: ["source", "docs", "agents", "osint", "architecture"]
      description: "Focus mode for specialized archives"

    # Output Options
    - name: "--upload"
      type: flag
      description: "Upload to ChatGPT API (requires OPENAI_API_KEY)"

    - name: "--output-dir"
      type: path
      default: "."
      description: "Save archive to specific directory"

    - name: "--manifest"
      type: flag
      description: "Generate JSON manifest with checksums"

    - name: "--split"
      type: flag
      description: "Split archive into 450MB parts"

    - name: "--split-size"
      type: integer
      default: 450
      description: "Custom split size in MB"

    # Performance Options
    - name: "--compress"
      type: integer
      min: 0
      max: 9
      default: 9
      description: "Compression level (0=none, 9=best)"

    - name: "--parallel"
      type: integer
      default: 4
      description: "Parallel compression jobs"

    # Debug Options
    - name: "--verbose"
      type: flag
      aliases: ["-v"]
      description: "Show detailed progress"

    - name: "--dry-run"
      type: flag
      description: "Show what would be packed without creating archive"

    - name: "--estimate"
      type: flag
      description: "Estimate size without creating archive"

    - name: "--list"
      type: flag
      description: "Show archive contents after creation"

  interfaces:
    cli: "./scripts/pack-sources.sh"
    test: "./scripts/test-pack-sources.sh"

  outputs:
    - type: archive
      format: zip
      path: "prismatic-platform-{mode}-{timestamp}.zip"

    - type: manifest
      format: json
      version: "2.0.0"
      path: "prismatic-platform-{mode}-{timestamp}.manifest.json"

  quality_gates:
    - "archive_size <= 512MB for ChatGPT compatibility"
    - "manifest_valid_json == true"
    - "archive_integrity_check == passed"

  test_coverage:
    total_tests: 74
    categories:
      - name: "Script Existence"
        tests: 2
      - name: "Help Output"
        tests: 2
      - name: "Dry Run"
        tests: 2
      - name: "Estimate Mode"
        tests: 1
      - name: "Error Handling"
        tests: 3
      - name: "Fast Mode"
        tests: 2
      - name: "Archive Integrity"
        tests: 2
      - name: "Manifest"
        tests: 3
      - name: "Split Archive"
        tests: 4
      - name: "Options"
        tests: 4
      - name: "Performance Benchmarks"
        tests: 3
      - name: "Mycelial Evolution Options"
        tests: 6
      - name: "Focus Mode"
        tests: 6
      - name: "Manifest v2.0"
        tests: 4
      - name: "Integration"
        tests: 2
      - name: "Help Documentation"
        tests: 6
      - name: "Edge Cases"
        tests: 20
      - name: "Performance Regression"
        tests: 2

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Usage

```bash
# Standard pack for ChatGPT (recommended)
/pack-sources

# Quick pack for rapid iteration
/pack-sources --fast

# Full context with all history
/pack-sources --full
```

### Mycelial Evolution Modes

```bash
# Include Garden legacy repositories
/pack-sources --garden

# Full mycelial intelligence pack
/pack-sources --garden --mycelial --osint

# OSINT-focused pack for intelligence work
/pack-sources --focus osint

# Agent ecosystem pack
/pack-sources --focus agents --manifest

# Architecture documentation pack
/pack-sources --focus architecture
```

### Advanced Options

```bash
# Custom output directory with manifest
/pack-sources --fast --output-dir ./archives --manifest

# Split large archive for upload limits
/pack-sources --full --split --split-size 400

# Upload directly to ChatGPT
/pack-sources --upload

# Estimate size before creating
/pack-sources --estimate
```

## Manifest v2.0 Structure

```json
{
  "name": "prismatic-platform-fast-20251220-2331.zip",
  "version": "2.0.0",
  "generator": "pack-sources.sh (mycelial-evolved)",
  "stats": {
    "file_count": 15746,
    "size_bytes": 146995868,
    "checksum_sha256": "..."
  },
  "git": {
    "branch": "main",
    "commit": "629b91400",
    "author": "..."
  },
  "mycelial_evolution": {
    "garden": false,
    "session_context": true,
    "mycelial_patterns": true,
    "osint_sources": true,
    "focus_mode": null
  },
  "ai_compatibility": {
    "chatgpt": true,
    "claude": true,
    "gemini": true,
    "target_size_mb": 512
  }
}
```

## Integration Points

### CI/CD Pipeline

```yaml
# .gitlab-ci.yml
pack-sources:
  stage: build
  script:
    - ./scripts/pack-sources.sh --fast --manifest --output-dir ./artifacts
  artifacts:
    paths:
      - artifacts/*.zip
      - artifacts/*.manifest.json
```

### Pre-commit Hook

```bash
# Create archive before major commits
./scripts/pack-sources.sh --fast --manifest
```

## Related Commands

- `/chatgpt-pack` - ChatGPT-specific archive creation
- `/battle-pack` - Enterprise archiver with encryption
- `/garden-extract` - Extract components from Garden repos

## Test Execution

```bash
# Run full test suite (74 tests)
./scripts/test-pack-sources.sh

# Expected output:
# Total:   74
# Passed:  74
# Failed:  0
```

---

**Authority**: ARCHER SUPREME - Mycelial Evolution
**Classification**: UTILITY | ARCHIVE MANAGEMENT | AI INTEGRATION
**Evolution Status**: v2.0.0 (Mycelial-Enhanced)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
