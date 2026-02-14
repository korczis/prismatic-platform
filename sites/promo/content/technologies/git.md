+++
title = "Git"
weight = 91
[extra]
category = "tools"
description = "Distributed version control system for tracking source code changes and team collaboration"
url = "https://git-scm.com"
version = "2.43+"
icon = "git"
color = "orange"
+++

## Overview

Git is the version control system managing the entire Prismatic Platform codebase -- over 37,000 files, 2.8 million lines of code, and 90 [umbrella application](@/glossary/umbrella-application.md)s. Git's distributed architecture enables multiple developers and AI agents to work on different branches simultaneously while maintaining a clean, auditable history of every change.

The Prismatic Platform extends Git with custom hooks that enforce quality standards before every commit and push. The pre-commit hook runs formatting checks, [Credo](@/glossary/credo.md) analysis, and targeted tests; the commit-msg hook validates conventional commit format; and the pre-push hook runs the full quality gate suite. These hooks are mandatory -- `--no-verify` bypasses are forbidden by platform policy.

The platform's `git-trees.sh` script provides optimized codebase exploration using `git ls-tree`, which is approximately 100x faster than `find` or `ls -R` for the platform's 37,000+ file repository, executing in ~80ms versus 500ms+.

## Key Features

- **Distributed**: Full repository history on every developer machine
- **Branching**: Lightweight branches for feature development and experimentation
- **Hooks**: Pre-commit, commit-msg, and pre-push automation
- **Bisect**: Binary search for regression-introducing commits
- **Worktrees**: Multiple working trees from a single repository
- **Submodules**: Cross-repository dependency management

## Platform Integration

Git with custom hooks enforces quality standards on every change.

```bash
# Platform git hooks enforcement
# .githooks/pre-commit
#!/bin/bash
set -e
mix format --check-formatted
mix credo --strict --format flycheck
mix compile --warnings-as-errors

# Git trees for fast codebase exploration
./scripts/git-trees.sh stats     # ~80ms repository statistics
./scripts/git-trees.sh apps      # List applications with file counts
./scripts/git-trees.sh find "\.ex$" # Find Elixir files
```

## Configuration

```bash
# Git configuration for Prismatic
git config core.hooksPath .githooks
git config commit.gpgSign true
git config pull.rebase true
git config branch.autoSetupRebase always
```

## Related Technologies

- [GitLab CI/CD](@/technologies/gitlab-ci.md) - CI/CD pipeline integration
- [asdf](@/technologies/asdf.md) - Version manager for Git dependencies
- [Docker](@/technologies/docker.md) - Containerized builds from Git

## Related Apps

- All 90 Prismatic Platform applications are Git-managed
