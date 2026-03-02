# /git-trees - High-Performance Codebase Exploration Command

## Command Specification

`command-spec yaml id: "git-trees.v1" version: "1.0.0" name: "git-trees" description: "O(1) indexed codebase exploration using Git's internal tree structures" category: "development" priority: "high" authority_level: "core" parameters: - name: "subcommand" type: "string" required: false default: "stats" enum: ["stats", "list", "find", "count", "size", "recent", "apps", "elixir", "docs", "tree", "help"] description: "Operation to perform" - name: "path" type: "string" required: false default: "." description: "Path to explore" - name: "pattern" type: "string" required: false description: "Regex pattern for find command" - name: "json" type: "boolean" required: false default: false description: "Output in JSON format" - name: "quiet" type: "boolean" required: false default: false description: "Minimal output" - name: "limit" type: "integer" required: false default: 30 description: "Maximum number of results" - name: "depth" type: "integer" required: false default: 3 description: "Tree display depth" execution: type: "mix_task" command: "git_trees" timeout_ms: 10000 output: format: "text" json_capable: true streaming: false`

## Overview

The `/git-trees` command provides high-performance codebase exploration using Git's internal tree
structures. Using `git ls-tree` is **100x faster** than filesystem traversal for large codebases.

## Performance

| Method | Time (10K files) | Memory | Accuracy | |--------|------------------|--------|----------|
| `git ls-tree` | ~5ms | O(1) | Tracked files only | | `find / ls -R` | ~500ms+ | O(n) | All files
(noisy) |

## Usage

### Basic Commands

```bash
# Show repository statistics (default)
/git-trees
/git-trees stats

# List files in a path
/git-trees list apps/prismatic_web/

# Find files by regex pattern
/git-trees find "controller.*\.ex$"

# Count files by extension
/git-trees count apps/prismatic_agents/

# Show file sizes
/git-trees size apps/prismatic/

# Recently modified files
/git-trees recent --limit 20

# List umbrella applications
/git-trees apps

# Elixir files only
/git-trees elixir apps/prismatic_storage_core/

# Documentation files only
/git-trees docs

# Tree structure
/git-trees tree apps/ --depth 2

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Output Formats

```bash
# JSON output for automation
/git-trees stats --json
/git-trees elixir --json --limit 100

# Quiet output (minimal)
/git-trees list --quiet
```

### Justfile Integration

```bash
# Use just recipes
just git-trees              # Statistics
just git-list apps/         # List files
just git-find "\.ex$"       # Find Elixir
just git-elixir             # All Elixir files
just git-apps               # Umbrella apps
just git-count              # Count by extension
just git-tree               # Tree view
just git-recent             # Recent files
just git-json stats         # JSON output
```

### Bash Script

```bash
# Shell integration
./scripts/git-trees.sh stats
./scripts/git-trees.sh find "controller.*\.ex$"
./scripts/git-trees.sh elixir apps/prismatic_web/
./scripts/git-trees.sh count
./scripts/git-trees.sh apps
```

## Why Git Trees?

### Technical Advantages

1. **O(1) Indexed Lookup** - Git maintains indexed data structures (tree objects) 2. **Memory
Efficient** - No full directory tree loaded into memory 3. **Filtered by Default** - Only tracked
files, ignores .gitignore patterns 4. **Commit-Aware** - Can query any branch, tag, or commit 5.
**Production Tested** - Git's tree traversal is battle-hardened

### Use Cases

- **AI Codebase Exploration** - Claude Code agents MUST use git-trees - **Large Codebases** -
Essential for 10K+ file repositories - **CI/CD Integration** - JSON output for automation -
**Performance Profiling** - Identify file distribution patterns

## Examples

### Find All Controllers

```bash
/git-trees find "controller.*\.ex$"
# Output:
# apps/prismatic_web/lib/prismatic_web/controllers/page_controller.ex
# apps/prismatic_web/lib/prismatic_web/controllers/api/v1/users_controller.ex
# ...
```

### Count Files by Type

```bash
/git-trees count apps/prismatic/
# Output:
#      156  .ex
#       42  .exs
#       18  .md
#        3  .json
```

### List Umbrella Apps

```bash
/git-trees apps
# Output:
# Umbrella Applications
# =====================
#   prismatic
#   prismatic_agents
#   prismatic_web
#   prismatic_storage_core
#   ...
# Total: 55 apps
```

### JSON for Automation

```bash
/git-trees elixir --json | jq '.count'
# Output: 7343
```

## Enforcement

**MANDATORY**: All Claude Code agents MUST use `/git-trees` or `mix git_trees` instead of: -
`Path.wildcard/1` for large directory scans - Recursive `ls` or `find` commands - `File.ls!/1` in
loops

**Rationale**: O(1) vs O(n) performance difference is critical for platform efficiency.

## Related

- **Mix Task**: `mix git_trees` - **Bash Script**: `./scripts/git-trees.sh` - **Justfile Recipes**:
`just git-*` - **Documentation**: `CLAUDE.md` section 3.5

## Changelog

### v1.0.0 (2025-12-20) - Initial release - Full command suite (stats, list, find, count, size,
recent, apps, elixir, docs, tree) - JSON output support - Justfile integration - Bash script for
shell users - AIAD command specification - Claude protocol enforcement

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
