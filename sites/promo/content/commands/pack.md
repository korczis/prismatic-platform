+++
title = "/pack"
weight = 2010
[extra]
category = "Framework"
description = "Unified source archive command for AI/LLM context sharing across providers"
syntax = "/pack [options]"
authority = "L2+"
agent = "source-archive-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/pack** is a production command in the **Framework** category of the Prismatic Platform that creates unified source archives optimized for AI and LLM context sharing across multiple providers. The command aggregates source code, documentation, configuration files, and structural metadata from the platform's umbrella architecture into a single, context-rich archive that can be consumed by language models including Claude, GPT, Gemini, and locally-hosted models via Ollama.

The fundamental challenge that `/pack` addresses is the impedance mismatch between large codebases and LLM context windows. A platform with over 6,600 Elixir source files, 11,300 documentation files, and 89 umbrella applications cannot be naively loaded into a language model's context. The pack command applies intelligent selection, prioritization, and compression strategies to produce an archive that maximizes the useful information density within a given token budget. It understands the platform's dependency graph, module relationships, and file importance rankings to select the most relevant subset of files for a given task context.

This command operates under the **L2+** authority level and is executed by the `source-archive-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The source archive specialist agent is optimized for understanding codebase topology and producing archives that preserve structural context while respecting token constraints.

## Syntax and Usage

```bash
# Basic pack - full codebase archive
/pack

# Pack specific application
/pack --app=prismatic_perimeter

# Pack with token budget for Claude
/pack --provider=claude --budget=200000

# Pack for specific task context
/pack --context="security audit of perimeter module"

# Pack with file type filtering
/pack --include="*.ex,*.exs" --exclude="*_test.exs"

# Pack recent changes only
/pack --changed-since=HEAD~5

# Pack with dependency resolution
/pack --app=prismatic_web --with-deps

# Pack to specific output format
/pack --format=markdown --output=/tmp/context.md

# Pack for Ollama local model
/pack --provider=ollama --model=qwen3-coder --budget=8192
```

## Parameters and Options

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `--app` | string | all | Target specific umbrella application |
| `--provider` | enum | auto | Target LLM provider: `claude`, `gpt`, `gemini`, `ollama`, `auto` |
| `--budget` | integer | provider-default | Token budget for the archive |
| `--model` | string | provider-default | Specific model within provider |
| `--context` | string | none | Task context for intelligent file selection |
| `--include` | string | `*` | Glob patterns for file inclusion |
| `--exclude` | string | test,deps | Glob patterns for file exclusion |
| `--changed-since` | string | none | Only include files changed since reference |
| `--with-deps` | boolean | false | Include dependency applications |
| `--format` | enum | archive | Output format: `archive`, `markdown`, `json`, `xml` |
| `--output` | path | stdout | Output destination |
| `--compress` | boolean | true | Enable token-aware compression |
| `--include-docs` | boolean | true | Include documentation files |
| `--include-tests` | boolean | false | Include test files |
| `--include-config` | boolean | true | Include configuration files |
| `--priority` | enum | auto | File priority strategy: `auto`, `recent`, `central`, `custom` |
| `--max-files` | integer | unlimited | Maximum number of files to include |
| `--strip-comments` | boolean | false | Remove comments to save tokens |

## Implementation Architecture

The pack command implements a multi-stage pipeline architecture that transforms a raw codebase into an optimized context archive.

```
Codebase (37,000+ files)
    |
    v
[Scope Resolution]
    +---> App filtering (--app)
    +---> File type filtering (--include/--exclude)
    +---> Change filtering (--changed-since)
    +---> Dependency resolution (--with-deps)
    |
    v
[Importance Ranking]
    +---> Centrality analysis (dependency graph)
    +---> Recency weighting (git history)
    +---> Context relevance (--context NLP matching)
    +---> File type priority (source > config > docs)
    |
    v
[Token Budget Allocation]
    +---> Provider tokenizer (Claude, GPT, etc.)
    +---> File-level token counting
    +---> Greedy knapsack allocation
    +---> Structural metadata reservation
    |
    v
[Archive Assembly]
    +---> File ordering (dependency-aware)
    +---> Structural annotations
    +---> Cross-reference preservation
    +---> Provider-specific formatting
    |
    v
Optimized Context Archive
```

The **Scope Resolution** phase narrows the 37,000+ file codebase to the relevant subset based on application boundaries, file types, and recency. This typically reduces the candidate set by 80-95% before any token-based selection occurs.

The **Importance Ranking** phase assigns a priority score to each candidate file using multiple signals. Centrality analysis uses the module dependency graph to identify hub modules that are imported or aliased by many other modules. Recency weighting prioritizes recently modified files that are likely relevant to current work. Context relevance uses NLP matching against the `--context` string to identify files semantically related to the task.

The **Token Budget Allocation** phase solves a variant of the knapsack problem: select the highest-priority subset of files that fits within the token budget. The algorithm reserves tokens for structural metadata (directory tree, module relationships) and then greedily allocates remaining tokens to files in priority order.

## Examples

### Pack for Code Review

```bash
# Pack changes from a feature branch for AI-assisted review
/pack --changed-since=main --include-tests --format=markdown \
  --context="code review of perimeter security rating feature" \
  --output=/tmp/review-context.md
```

### Pack for Architecture Analysis

```bash
# Pack core architecture files across all apps
/pack --priority=central --budget=150000 \
  --context="architecture analysis and dependency mapping" \
  --include="**/lib/**/*.ex" --exclude="**/test/**"
```

### Pack for Local AI

```bash
# Pack minimal context for fast local model
/pack --app=prismatic_perimeter --provider=ollama \
  --model=qwen3-coder --budget=8192 --strip-comments
```

### Pack for Bug Investigation

```bash
# Pack files related to a specific module and its dependencies
/pack --app=prismatic_web --with-deps \
  --context="LiveView dashboard rendering bug in perimeter assets" \
  --include-tests --format=markdown
```

## Integration with Platform

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `source-archive-specialist` | Codebase topology expertise |
| [Git Trees](@/glossary/git-trees.md) | File discovery | Optimized file enumeration (~100x faster) |
| AIAD Registry | Command specification | Registered in command catalog |
| [Telemetry](@/glossary/telemetry.md) | Execution metrics | Pack size, token counts, compression ratios |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post validation | Archive integrity verification |
| Ollama Integration | Local AI support | Token budget calibration for local models |
| Module Dependency Graph | Centrality analysis | File importance ranking |

## Workflow Integration

The `/pack` command integrates into several platform workflows. In the AI-assisted development workflow, developers invoke `/pack` before engaging an LLM with a complex task, ensuring the model receives optimally selected context. In the code review workflow, `/pack --changed-since=main` creates a reviewable context that includes both the changed files and their most important dependencies. In the architecture exploration workflow, `/pack --priority=central` produces a high-level overview of the platform's structural backbone.

The command also integrates with the session context system. When a Claude Code session begins, the session lifecycle hooks can automatically invoke `/pack` to prepare an initial context archive, reducing the manual effort required to orient the model within the codebase.

## NABLA Compliance

The `/pack` command adheres to [NABLA](@/glossary/nabla-infinity.md) epistemic axioms in its archive construction. The **Provenance Mandatory** axiom is satisfied by including file paths, git commit hashes, and modification timestamps in the archive metadata. The **Source Independence** axiom influences the importance ranking: files that are referenced by multiple independent modules receive higher priority than files with a single consumer. The **Time Decay** axiom is reflected in the recency weighting, where recently modified files are preferred over stale files when token budget is constrained.

The archive assembly phase preserves **Signal Plurality** by including both source code and documentation for selected modules, ensuring the consuming LLM has access to multiple representations of the same concept. **Contradiction Preservation** is maintained by not suppressing TODO comments, FIXME markers, or deprecation warnings that represent unresolved tensions in the codebase.

## Performance

| Metric | Target | Typical |
|--------|--------|---------|
| Scope resolution | < 500ms | ~200ms (Git Trees) |
| Importance ranking | < 2s | ~800ms |
| Token counting | < 5s | ~2s (cached tokenizer) |
| Archive assembly | < 3s | ~1.5s |
| Total execution | < 10s | ~5s |
| Output size | Provider budget | 100K-200K tokens |
| Compression ratio | 3-5x | ~4x average |

The command leverages Git Trees for file discovery, achieving approximately 100x faster enumeration compared to filesystem scanning. Token counting uses cached tokenizer instances specific to each provider, avoiding repeated tokenizer initialization overhead.

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/registry-sync](@/commands/registry-sync.md) - AIAD registry synchronization and indexing
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/pattern](@/commands/pattern.md) - AI pattern lookup and pattern library access
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
