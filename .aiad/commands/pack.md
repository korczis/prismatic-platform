# /pack - Unified Source Archive Command

**Command Type**: Utility
**Domain**: Archive Management
**Authority**: Tactical Execution
**Created**: 2025-12-28
**AIAD Compliance**: v1.0
**Evolution**: Mix Task Integration

## Command Specification

```yaml
command-spec:
  name: pack
  version: "1.0.0"
  type: tactical-execution
  domain: archive-management

  aliases:
    - "/pack"
    - "/archive"
    - "/source-pack"

  description: |
    Unified source archive command for AI/LLM context sharing.
    Creates optimized archives for ChatGPT, Claude, and other LLM services.

    Features:
    - Multiple pack modes (fast, full, balanced)
    - Quality score integration
    - Manifest generation with checksums
    - Session context inclusion
    - MCP tool integration
    - Size estimation
    - Archive status listing

  subcommands:
    - name: "pack.fast"
      description: "Quick pack for rapid iteration — shorthand for `mix pack --profile core`"
      command: "mix pack.fast"

    - name: "pack.full"
      description: "Complete pack with everything — shorthand for `mix pack --profile full`"
      command: "mix pack.full"

    - name: "pack.chatgpt"
      description: "ChatGPT-optimized zip — shorthand for `mix pack --profile chatgpt`"
      command: "mix pack.chatgpt"

    - name: "pack.estimate"
      description: "Size and token estimate without building — shorthand for `mix pack --estimate`"
      command: "mix pack.estimate"


  parameters:
    - name: "--profile PROFILE"
      type: enum
      options: ["default", "balanced", "core", "claude", "chatgpt", "bugfix", "infra", "product", "dd", "promo", "analyst", "full", "llm-max", "forensic"]
      description: "Profile: balanced (default), core (minimal), llm-max (largest), etc."

    - name: "--focus"
      type: enum
      options: ["source", "docs", "agents", "osint", "architecture"]
      description: "Focus mode for specialized archives"


    - name: "--output-dir"
      aliases: ["-o"]
      type: path
      description: "Output directory (default: current directory)"

    - name: "--dry-run"
      type: flag
      description: "Preview without creating archive"

    - name: "--verbose"
      aliases: ["-v"]
      type: flag
      description: "Show detailed progress"

  execution:
    primary: "mix pack"
    fallback: "./scripts/pack-sources.sh"

  outputs:
    - type: archive
      format: zip
      pattern: "prismatic-platform-{mode}-{timestamp}.zip"

    - type: manifest
      format: json
      pattern: "prismatic-platform-{mode}-{timestamp}.manifest.json"

  quality_gates:
    - "archive_size <= 512MB for ChatGPT"
    - "manifest_valid when --manifest used"
    - "quality_score included when --quality used"

  mcp_integration:
    tools:
      - "pack.create"
      - "pack.fast"
      - "pack.full"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Usage

```bash
# Standard pack (balanced mode)
/pack

# Quick pack for rapid iteration
/pack --fast

# Full pack with everything
/pack --full

# With quality score and manifest
/pack --quality --manifest
```

### Subcommands

```bash
# Fast pack via subcommand
/pack fast

# Full pack via subcommand
/pack full

# ChatGPT-optimized pack
/pack chatgpt
```

### Advanced Usage

```bash
# Custom output directory
/pack --output-dir ./archives

# Dry run to preview
/pack --profile full --dry-run

# Profile-specific usage
/pack --profile core --allow-dirty
/pack --profile llm-max --snapshot --name handoff
```

### Mix Task Integration

```bash
# All pack commands pass through to scripts/pack-sources.sh verbatim
mix pack --profile core                     # Core profile
mix pack.fast                               # Shorthand: mix pack --profile core
mix pack.full                               # Shorthand: mix pack --profile full
mix pack.chatgpt                            # Shorthand: mix pack --profile chatgpt
mix pack --profile llm-max --allow-dirty    # LLM max with uncommitted work
mix pack --help                             # See full flag surface
```

### MCP Tool Usage

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "pack.fast",
    "arguments": {
      "manifest": true,
      "quality": true
    }
  }
}
```

## Output Examples

### Pack Output

```
╔══════════════════════════════════════════════╗
║  Prismatic Pack - Unified Source Archiver   ║
╚══════════════════════════════════════════════╝

Configuration
────────────────────────────────────────
  Mode:     fast (~50MB)
  Options:  manifest, quality
  Quality:  100/100 [LEGENDARY]

▸ Executing pack-sources.sh...

▸ Created: prismatic-platform-fast-20251228-1234.zip
  Size: 48.3 MB

✓ Pack complete! (12.5s)
```

### Status Output

```
Recent Source Archives
──────────────────────────────────────────────────────────────────────
● prismatic-platform-fast-20251228-1234.zip [100/100]
  48.3 MB | fast | 5 minutes ago

● prismatic-platform-full-20251227-2100.zip [100/100]
  387.2 MB | full | 1 day ago

○ prismatic-platform-balanced-20251226-1500.zip
  142.8 MB | standard | 2 days ago

──────────────────────────────────────────────────────────────────────
Total: 3 archives, 578.3 MB
```

### Estimate Output

```
Prismatic Pack Size Estimator
──────────────────────────────────────────────────────
Mode: fast (~50MB)

Size Breakdown
────────────────────────────────────────
  Uncompressed:     186.4 MB
  Est. Compressed:  47.2 MB
  Total Files:      4,370

By Category
────────────────────────────────────────
  elixir            98.3 MB  (3,450 files)
  templates          8.2 MB  (420 files)
  markdown          42.1 MB  (500 files)

LLM Compatibility
────────────────────────────────────────
  ✓ ChatGPT (512MB limit)
  ✓ Claude (200MB recommended)
```

## Related Commands

- `/pack-sources` - Original pack-sources command
- `/chatgpt-pack` - ChatGPT-specific archive
- `/battle-pack` - Enterprise archiver with encryption

## Integration Points

- **Mix Tasks**: `mix pack`, `mix pack.fast`, `mix pack.full`, etc.
- **MCP Tools**: `pack.create`, `pack.fast`, `pack.full`, `pack.estimate`
- **Quality Gates**: Auto-includes quality score when available
- **Session Context**: Auto-includes latest session file

---

**Authority**: ARCHER SUPREME - Unified Pack Integration
**Classification**: UTILITY | ARCHIVE MANAGEMENT | AI INTEGRATION
**Evolution Status**: v1.0.0 (Mix Task + MCP Integration)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
