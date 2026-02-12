+++
title = "Git Trees"
weight = 67
[extra]
category = "architecture"
description = "Optimized codebase exploration using git ls-tree (~100x faster than find)"
related_terms = ["mix-task", "quality-gates", "session-discipline", "aiad", "gitlab-ci", "agent-registry"]
+++

## Definition

Git Trees is an optimized codebase exploration tool that uses `git ls-tree` to enumerate and search repository files approximately 100 times faster than traditional `find` or `ls -R` commands. Available as both a Mix task (`mix git_trees`) and a shell script (`scripts/git-trees.sh`), it provides operations for listing, searching, filtering, counting, and analyzing the repository structure. The tool leverages git's internal tree data structure which is already indexed, avoiding the filesystem traversal overhead that makes traditional tools slow on large repositories.

## Context in Prismatic

Within the Prismatic Platform, Git Trees is mandatory for all codebase exploration by agents and developers. With 37,486 total files across 89 umbrella applications, the performance difference is significant: `git ls-tree` completes in approximately 80ms versus 500ms+ for `find`. Git Trees supports filtering by file type (`--type=ex,test,lean,md,yaml,json`), JSON output for programmatic consumption (`--format=json`), recently-modified file listing, duplicate filename detection, and per-application file counts. All 434 AIAD agents are required to use Git Trees rather than filesystem traversal, enforced by the AIAD standard.

## Key Characteristics

- **100x Performance**: Completes in ~80ms versus 500ms+ for `find`, critical for a 37,486-file repository
- **Dual Interface**: Available as `mix git_trees` (requires compilation) and `scripts/git-trees.sh` (instant, no compilation)
- **Type Filtering**: Supports filtering by file type: ex, exs, elixir, ts, js, md, yaml, json, test, lean
- **Agent Mandatory**: All 434 AIAD agents must use Git Trees for codebase exploration per platform policy

## Related Terms

- [Mix Task](@/glossary/mix-task.md) - Build tool providing the `mix git_trees` command interface
- [AIAD](@/glossary/aiad.md) - Agent standard mandating Git Trees usage for all codebase exploration
- [Session Discipline](@/glossary/session-discipline.md) - Workflow protocol requiring efficient exploration tools
- [Quality Gates](@/glossary/quality-gates.md) - Pipeline consuming Git Trees data for file analysis
- [Agent Registry](@/glossary/agent-registry.md) - Registry of 434 agents all required to use Git Trees
- [GitLab CI/CD](@/glossary/gitlab-ci.md) - CI pipeline leveraging Git Trees for fast file enumeration

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
