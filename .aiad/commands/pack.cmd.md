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
    - name: "fast"
      description: "Quick pack for rapid iteration (~50MB)"
      command: "mix pack.fast"

    - name: "full"
      description: "Complete pack with everything (~400MB)"
      command: "mix pack.full"

    - name: "chatgpt"
      description: "ChatGPT-optimized with upload support"
      command: "mix pack.chatgpt"

    - name: "status"
      description: "List recent archives"
      command: "mix pack.status"

    - name: "estimate"
      description: "Estimate archive size"
      command: "mix pack.estimate"

  parameters:
    - name: "--fast"
      aliases: ["-f"]
      type: flag
      description: "Quick pack: no git, essential files only (~50MB)"

    - name: "--full"
      type: flag
      description: "Everything: git + archives + all docs (~400MB)"

    - name: "--quality"
      aliases: ["-q"]
      type: flag
      description: "Include quality score in manifest"

    - name: "--manifest"
      aliases: ["-m"]
      type: flag
      description: "Generate JSON manifest with checksums"

    - name: "--focus"
      type: enum
      options: ["source", "docs", "agents", "osint", "architecture"]
      description: "Focus mode for specialized archives"

    - name: "--garden"
      aliases: ["-g"]
      type: flag
      description: "Include Garden legacy repositories"

    - name: "--mycelial"
      type: flag
      description: "Include mycelial network patterns"

    - name: "--osint"
      type: flag
      description: "Include OSINT sources metadata"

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
      - "pack.status"
      - "pack.estimate"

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

# List recent archives
/pack status

# Estimate size before creating
/pack estimate
```

### Advanced Usage

```bash
# Focus on specific area
/pack --focus agents --quality --manifest

# Include Garden repositories
/pack --garden --mycelial

# Custom output directory
/pack --fast --output-dir ./archives

# Dry run to preview
/pack --full --dry-run
```

### Mix Task Integration

```bash
# All pack commands are available as mix tasks
mix pack                    # Standard pack
mix pack --fast             # Fast pack
mix pack.fast               # Fast pack (subcommand)
mix pack.full               # Full pack
mix pack.chatgpt            # ChatGPT pack
mix pack.status             # List archives
mix pack.estimate           # Size estimation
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
- **MCP Tools**: `pack.create`, `pack.fast`, `pack.status`, etc.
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
