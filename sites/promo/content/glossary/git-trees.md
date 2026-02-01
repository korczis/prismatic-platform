+++
title = "Git Trees"
weight = 67
[extra]
description = "Optimized codebase exploration using git ls-tree (~100x faster than find)"
category = "architecture"
related_terms = ["mix-task", "quality-gates", "session-discipline"]
+++

## Definition

Git Trees is an optimized codebase exploration tool that uses `git ls-tree` to enumerate and search repository files approximately 100 times faster than traditional `find` or `ls -R` commands. Available as both a Mix task (`mix git_trees`) and a shell script (`scripts/git-trees.sh`), it provides operations for listing, searching, filtering, counting, and analyzing the repository structure.

## Context

Within the Prismatic Platform, Git Trees is mandatory for all codebase exploration by agents and developers. With 37,486 total files, the performance difference is significant: `git ls-tree` completes in approximately 80ms versus 500ms+ for `find`. Git Trees supports filtering by file type (`--type=ex,test,lean`), JSON output for programmatic consumption, recently-modified file listing, duplicate detection, and per-application file counts. All 404+ AIAD agents are required to use Git Trees rather than filesystem traversal.

## See Also

- [Mix Task](/glossary/mix-task/) - Build tool providing Git Trees command
- [Session Discipline](/glossary/session-discipline/) - Workflow requiring efficient exploration
- [Quality Gates](/glossary/quality-gates/) - Pipeline consuming Git Trees data
- [AIAD](/glossary/aiad/) - Agent standard mandating Git Trees usage
