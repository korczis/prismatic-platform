# AIAD Indexer Usage Guide

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-11-11

---

## Overview

The AIAD indexer parses markdown files containing machine-readable specifications and generates `registry.jsonl` files for fast lookup.

**What it does**:
1. Scans `.aiad/agents/`, `.aiad/commands/`, `.aiad/pipelines/`
2. Extracts machine-readable specs from code blocks
3. Validates spec structure
4. Generates `registry.jsonl` files with stable sorting
5. Creates deterministic cache keys

---

## Quick Start

### Basic Usage

```bash
# Index everything
./.aiad/bin/aiad index

# Index specific types
./.aiad/bin/aiad index agents
./.aiad/bin/aiad index commands
./.aiad/bin/aiad index pipelines
```

### Output Example

```
Indexing .aiad/...

✓ Indexed 2 agent(s)
✓ Indexed 2 command(s)
✓ Indexed 1 pipeline(s)

Duration: 32ms
```

---

## Command Reference

### `aiad index`

Index all entities (agents, commands, pipelines).

**Usage**:
```bash
./.aiad/bin/aiad index
```

**Output**:
- `.aiad/agents/registry.jsonl`
- `.aiad/commands/registry.jsonl`
- `.aiad/pipelines/registry.jsonl`

**Exit codes**:
- `0` - Success
- `1` - Error occurred

### `aiad index agents`

Index agents only.

**Usage**:
```bash
./.aiad/bin/aiad index agents
```

**Scans**: `.aiad/agents/*.agent.md`
**Output**: `.aiad/agents/registry.jsonl`

### `aiad index commands`

Index commands only.

**Usage**:
```bash
./.aiad/bin/aiad index commands
```

**Scans**: `.aiad/commands/*.cmd.md`
**Output**: `.aiad/commands/registry.jsonl`

### `aiad index pipelines`

Index pipelines only.

**Usage**:
```bash
./.aiad/bin/aiad index pipelines
```

**Scans**: `.aiad/pipelines/*.pipe.md`
**Output**: `.aiad/pipelines/registry.jsonl`

### `aiad --help`

Show help message.

**Usage**:
```bash
./.aiad/bin/aiad --help
```

---

## Registry Format

### JSONL Structure

Each registry file contains one JSON object per line:

```jsonl
{"id":"agent-1","version":"1.0.0",...}
{"id":"agent-2","version":"2.0.0",...}
```

**Benefits**:
- Streamable (process line-by-line)
- Appendable (add new entries without rewriting entire file)
- Simple (easy to parse)

### Entry Structure

**Agent Registry Entry**:
```json
{
  "id": "estimator.v1",
  "version": "1.0.0",
  "roles": ["estimation", "planning"],
  "entrypoint": "pipelines/estimation.pipe.md#main",
  "inputs": ["backlog/**/*.md", "metrics/velocity.json"],
  "outputs": ["reports/estimate/**/*.md"],
  "policies": ["policies/quality.md"],
  "capabilities": ["statistical_analysis"],
  "author": "AIAD Core Team",
  "tags": ["estimation", "project-management"],
  "source": ".aiad/agents/estimator.agent.md",
  "cache_key": "c0b4b760a64a92d7"
}
```

**Command Registry Entry**:
```json
{
  "id": "estimate",
  "version": "1.0.0",
  "name": "/estimate",
  "description": "Generate project estimates",
  "usage": "/estimate <backlog_path> [options]",
  "parameters": [...],
  "agent": "estimator.v1",
  "pipeline": "pipelines/estimation.pipe.md",
  "source": ".aiad/commands/estimate.cmd.md",
  "cache_key": "abc123..."
}
```

**Pipeline Registry Entry**:
```json
{
  "id": "estimation",
  "version": "1.0.0",
  "name": "Estimation Pipeline",
  "description": "...",
  "steps": [...],
  "policies": ["policies/quality.md"],
  "source": ".aiad/pipelines/estimation.pipe.md",
  "cache_key": "def456..."
}
```

---

## Sorting Order

**Registry entries are sorted by**:
1. **ID** (ascending, lexicographic)
2. **Version** (descending, semver)

**Example**:
```
agent-a v2.0.0  (first)
agent-a v1.0.0  (second)
agent-b v1.0.0  (third)
```

**Rationale**: Latest versions appear first for each ID.

---

## Determinism

The indexer produces **deterministic output**:
- Same input files → same registry.jsonl
- No timestamps (removed for determinism)
- Stable sorting algorithm
- Deterministic cache keys (SHA256 of content)

**Verification**:
```bash
# Run indexer twice
./.aiad/bin/aiad index
shasum .aiad/agents/registry.jsonl  # Hash 1

./.aiad/bin/aiad index
shasum .aiad/agents/registry.jsonl  # Hash 2

# Hash 1 == Hash 2 ✓
```

---

## Performance

**Typical performance** (on modern hardware):

| Files | Duration | Throughput |
|-------|----------|------------|
| 5 | ~15-30ms | ~166 files/sec |
| 50 | ~150ms | ~333 files/sec |
| 500 | ~1.5s | ~333 files/sec |

**Scalability**: Linear with file count (no caching yet).

---

## Troubleshooting

### "No agents found"

**Problem**: Indexer reports 0 agents indexed.

**Causes**:
1. No `.agent.md` files in `.aiad/agents/`
2. Agent files missing `agent-spec` code block
3. Malformed YAML in spec block

**Solution**:
```bash
# Check files exist
ls .aiad/agents/*.agent.md

# Check for agent-spec block
grep -A 5 'agent-spec' .aiad/agents/*.agent.md
```

### "Permission denied"

**Problem**: Cannot write registry.jsonl.

**Causes**:
1. No write permissions on `.aiad/` directory
2. Existing registry.jsonl is read-only

**Solution**:
```bash
# Check permissions
ls -la .aiad/agents/

# Fix permissions
chmod +w .aiad/agents/registry.jsonl
```

### "Invalid YAML"

**Problem**: Parser fails on spec block.

**Causes**:
1. YAML syntax error
2. Unsupported YAML feature (nested objects, etc.)

**Solution**:
```bash
# Validate YAML manually
cat .aiad/agents/problem.agent.md | grep -A 20 'agent-spec' | python3 -c "import yaml, sys; yaml.safe_load(sys.stdin)"
```

**Supported YAML**:
- ✅ Simple key-value pairs
- ✅ Arrays with `- item` syntax
- ✅ Quoted strings
- ✅ Numbers and booleans
- ❌ Nested objects (limited support)
- ❌ Multi-line strings (not yet)

### "Different hashes on each run"

**Problem**: Registry hash changes even with identical input.

**Causes**:
1. Modified source files (mtime changed)
2. Modified spec content

**Solution**: This is expected if source files changed. If files are identical and hashes still differ, file a bug report.

---

## Advanced Usage

### Programmatic Access (Elixir)

```elixir
# Add to Elixir project
Code.require_file(".aiad/lib/indexer.ex")

# Index all
{:ok, summary} = AIAD.Indexer.index_all()
IO.inspect(summary)
# => %{agents: 2, commands: 2, pipelines: 1, errors: 0, duration_ms: 32}

# Index agents only
{:ok, specs} = AIAD.Indexer.index_agents()

# Load existing registry
{:ok, entries} = AIAD.Builder.load_registry(".aiad/agents/registry.jsonl")
```

### Custom Parsing

```elixir
# Parse a single file
{:ok, parsed} = AIAD.Parser.parse_file(".aiad/agents/custom.agent.md")

# Extract specs
specs = AIAD.Extractor.extract_specs(parsed)

# Build registry
AIAD.Builder.build_registry(specs, "custom-registry.jsonl")
```

---

## Integration

### Git Hooks

**Pre-commit hook** to ensure registries are up to date:

```bash
#!/bin/bash
# .git/hooks/pre-commit

echo "Regenerating AIAD registries..."
./.aiad/bin/aiad index > /dev/null 2>&1

# Add registries to commit if changed
git add .aiad/*/registry.jsonl

echo "✓ Registries updated"
```

### CI/CD Pipeline

```yaml
# .gitlab-ci.yml or GitHub Actions
aiad-index:
  stage: build
  script:
    - ./.aiad/bin/aiad index
    - shasum .aiad/*/registry.jsonl > registry-checksums.txt
  artifacts:
    paths:
      - .aiad/*/registry.jsonl
      - registry-checksums.txt
```

### Makefile

```makefile
# Makefile

.PHONY: aiad-index aiad-verify

aiad-index:
	./.aiad/bin/aiad index

aiad-verify:
	@echo "Verifying AIAD registries..."
	@./.aiad/bin/aiad index
	@shasum -c registry-checksums.txt || (echo "❌ Registries out of date. Run 'make aiad-index'"; exit 1)
```

---

## FAQ

### Q: How often should I run the indexer?

**A**: After any change to `.aiad/agents/`, `.aiad/commands/`, or `.aiad/pipelines/` files.

### Q: Can I edit registry.jsonl manually?

**A**: Not recommended. Registry files are auto-generated. Edit source `.md` files instead.

### Q: What if I delete a registry.jsonl file?

**A**: Run `./.aiad/bin/aiad index` to regenerate it.

### Q: Can I use the indexer in production?

**A**: Yes! The indexer is production-ready as of v1.0.0.

### Q: Does the indexer support nested directories?

**A**: Not yet. All files must be directly in `.aiad/agents/`, `.aiad/commands/`, or `.aiad/pipelines/`.

### Q: Can I add custom metadata to entries?

**A**: Yes, add fields to the spec block in your `.md` files. The indexer passes through all fields.

---

## See Also

- [SPEC.md](../SPEC.md) - Complete technical specification
- [INDEXER_ARCHITECTURE.md](INDEXER_ARCHITECTURE.md) - Architecture design
- [TESTING.md](TESTING.md) - Testing guide

---

**Need help?** Open an issue at https://github.com/aiad-dev/aiad/issues

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
