+++
title = "Pre-Commit Hooks"
weight = 70
[extra]
description = "Automated quality enforcement executed before each git commit"
category = "architecture"
related_terms = ["quality-gates", "session-discipline", "gitlab-ci", "nm-nd", "violation-protocol", "zero-warning-policy"]
+++

## Definition

Pre-commit hooks are Git hook scripts that execute automatically before each commit is finalized, serving as the first line of defense in a quality enforcement pipeline. They run programmatic checks against staged changes -- including compilation verification, static analysis, test execution, pattern detection, and security scanning -- and block the commit if any check fails. Pre-commit hooks transform quality standards from documentation-level aspirations into mechanically enforced constraints that cannot be circumvented without explicit, auditable bypass actions.

In the broader software engineering context, Git hooks are scripts triggered by Git lifecycle events (pre-commit, commit-msg, pre-push, post-merge). Pre-commit hooks specifically intercept the commit operation, executing between `git commit` invocation and the actual commit object creation. If the hook script exits with a non-zero status, Git aborts the commit, forcing the developer to address the identified issues before the code enters the repository history.

## Overview

The fundamental challenge in maintaining code quality at scale is enforcement consistency. Code review catches many issues but is inherently manual, asynchronous, and subject to reviewer fatigue. CI/CD pipelines catch issues but only after code has been committed and pushed. Pre-commit hooks fill the gap by catching issues at the earliest possible point -- before code enters the repository -- providing immediate feedback to the developer while the context of the change is fresh.

Effective pre-commit hooks balance thoroughness with speed. Running the full test suite on every commit would ensure quality but would also make commits take minutes, destroying developer flow. The optimal strategy runs fast, high-value checks locally (compilation, linting, pattern detection on changed files) and defers slower checks (full test suite, integration tests, Dialyzer) to CI/CD pipelines. This tiered approach ensures that the most common and dangerous issues are caught immediately while comprehensive verification happens asynchronously.

Pre-commit hooks are particularly powerful in large codebases with many contributors, where maintaining consistent quality standards across diverse development styles is critical. By encoding standards as executable checks rather than written guidelines, hooks eliminate the interpretation gap between "what the standard says" and "what developers actually do."

## Technical Details

### Git Hook Architecture

```
Developer runs: git commit -m "message"
    |
    v
Git reads .git/hooks/pre-commit (or configured hookPath)
    |
    v
Hook script executes sequentially:
    |-- Phase 1: File validation (no secrets, valid encoding)
    |-- Phase 2: Compilation (mix compile --warnings-as-errors)
    |-- Phase 3: Static analysis (mix credo --strict)
    |-- Phase 4: Pattern detection (anti-pattern scanning)
    |-- Phase 5: Changed file tests (mix test <changed_files>)
    |-- Phase 6: QDP scan (quality debt point detection)
    |
    v
Exit code 0? --> Commit proceeds
Exit code != 0? --> Commit BLOCKED, error displayed
```

### Hook Configuration

Git hooks are configured via the `core.hooksPath` configuration or symlinks from `.git/hooks/`:

```bash
# Set hooks path to the project's hooks directory
git config core.hooksPath .githooks

# Or create symlinks
ln -sf ../../.githooks/pre-commit .git/hooks/pre-commit
```

### Multi-Phase Pre-Commit Script

```bash
#!/usr/bin/env bash
set -euo pipefail

# Phase 1: Secret detection
echo "Phase 1: Checking for secrets..."
if git diff --cached --diff-filter=ACM | grep -iE \
  '(api_key|secret_key|password|token|private_key)[\s]*[:=][\s]*["\x27][^"\x27]+["\x27]'; then
  echo "ERROR: Potential secret detected in staged changes"
  exit 1
fi

# Phase 2: Compilation check
echo "Phase 2: Compilation verification..."
if ! mix compile --warnings-as-errors 2>&1; then
  echo "ERROR: Compilation failed or warnings detected"
  exit 1
fi

# Phase 3: Static analysis on changed files
echo "Phase 3: Static analysis..."
CHANGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep '\.ex$' || true)
if [ -n "$CHANGED_FILES" ]; then
  if ! mix credo --strict $CHANGED_FILES 2>&1; then
    echo "ERROR: Credo violations detected"
    exit 1
  fi
fi

# Phase 4: Anti-pattern detection
echo "Phase 4: Pattern detection..."
if git diff --cached | grep -n 'length(.*) > 0'; then
  echo "ERROR: length() > 0 anti-pattern detected. Use Enum.any?/1 or pattern matching"
  exit 1
fi

if git diff --cached | grep -n 'Process\.sleep'; then
  echo "ERROR: Process.sleep detected. Use Process.send_after or :timer"
  exit 1
fi

# Phase 5: Run tests for changed modules
echo "Phase 5: Running tests for changed modules..."
TEST_FILES=$(echo "$CHANGED_FILES" | sed 's|lib/|test/|;s|\.ex$|_test.exs|' | xargs -I{} sh -c 'test -f {} && echo {}' || true)
if [ -n "$TEST_FILES" ]; then
  if ! mix test $TEST_FILES 2>&1; then
    echo "ERROR: Tests failed for changed modules"
    exit 1
  fi
fi

echo "All pre-commit checks passed"
exit 0
```

## Implementation in Prismatic Platform

Within the Prismatic Platform, pre-commit hooks are defined in `.githooks/` and include the Predictive Pre-Commit quality protection system -- an advanced hook that goes beyond static checks to predict quality regressions based on change patterns:

```elixir
defmodule PrismaticSafety.PredictivePreCommit do
  @moduledoc """
  Predictive pre-commit quality protection system.
  Analyzes staged changes for risk patterns that historically
  correlate with quality regressions.
  """

  @risk_patterns [
    {:process_sleep, ~r/Process\.sleep/, :high,
     "Process.sleep blocks the calling process. Use Process.send_after or :timer.send_interval"},
    {:length_check, ~r/length\(.*\)\s*>\s*0/, :medium,
     "length() > 0 traverses the entire list. Use Enum.any?/1 or match?([_ | _], list)"},
    {:unsafe_map_access, ~r/\w+\.\w+(?!\()/, :high,
     "Unsafe map access (map.key) raises on missing key. Use Map.get/3 or pattern matching"},
    {:missing_spec, ~r/def\s+\w+\(/, :medium,
     "Public function without @spec. Add typespec for Dialyzer analysis"},
    {:todo_fixme, ~r/(TODO|FIXME|HACK|XXX)/, :low,
     "TODO/FIXME comment detected. Resolve or create a tracked issue"}
  ]

  @spec analyze_staged_changes() :: {:ok, []} | {:error, [risk_finding()]}
  def analyze_staged_changes do
    findings =
      staged_files()
      |> Enum.flat_map(&analyze_file/1)
      |> Enum.sort_by(& &1.severity, :desc)

    case findings do
      [] -> {:ok, []}
      findings -> {:error, findings}
    end
  end

  defp analyze_file(file_path) do
    diff = get_staged_diff(file_path)

    @risk_patterns
    |> Enum.flat_map(fn {name, pattern, severity, message} ->
      case Regex.scan(pattern, diff) do
        [] -> []
        matches ->
          [%{
            file: file_path,
            pattern: name,
            severity: severity,
            message: message,
            match_count: length(matches)
          }]
      end
    end)
  end
end
```

### Platform Hook Phases

The Prismatic Platform's pre-commit hook runs 10 phases sequentially:

| Phase | Check | Blocking | Duration |
|-------|-------|----------|----------|
| 1 | Secret detection | Yes | ~1s |
| 2 | File encoding validation | Yes | ~0.5s |
| 3 | Compilation (`--warnings-as-errors`) | Yes | ~5-15s |
| 4 | Credo strict (changed files) | Yes | ~2-5s |
| 5 | Anti-pattern detection | Yes | ~1s |
| 6 | Changed file tests | Yes | ~5-30s |
| 7 | QDP scan | Yes | ~2s |
| 8 | Template validation | Yes (promo) | ~1s |
| 9 | Predictive regression analysis | Warning | ~2s |
| 10 | Design consistency | Yes (promo) | ~1s |

### No-Verify Prohibition

The `--no-verify` flag is **absolutely forbidden** by the Session Discipline protocol:

| Action | Status | Consequence |
|--------|--------|-------------|
| `git commit --no-verify` | FORBIDDEN | L4 Supreme Review escalation |
| `git push --no-verify` | FORBIDDEN | L4 Supreme Review escalation |
| Modifying hook scripts to bypass | FORBIDDEN | L4 Supreme Review escalation |
| Removing hooks directory | FORBIDDEN | L4 Supreme Review escalation |

This prohibition is enforced at the doctrine level by the NO MERCY, NO DOUBTS framework. The rationale is that bypassing hooks means bypassing quality standards, which means accepting quality debt -- a direct violation of the platform's zero-QDP mandate.

## Comparison with Alternatives

| Approach | Execution Point | Speed | Enforcement | Scope |
|----------|----------------|-------|-------------|-------|
| **Pre-Commit Hooks** | Before commit | Fast (seconds) | Local, bypassable (normally) | Changed files |
| **CI/CD Pipeline** | After push | Slow (minutes) | Remote, mandatory | Full codebase |
| **IDE Linting** | During editing | Instant | Advisory only | Open file |
| **Code Review** | After push | Hours/days | Manual gate | Changed files |
| **Pre-Push Hooks** | Before push | Moderate | Local, bypassable | Committed changes |
| **Post-Commit Hooks** | After commit | N/A | Notification only | Committed changes |

The optimal strategy combines pre-commit hooks (fast local checks), CI/CD (comprehensive remote checks), and code review (human judgment) -- each layer catching what the previous layer misses.

## Best Practices

**Keep Hooks Fast**: Pre-commit hooks should complete in under 30 seconds for most changes. Developers who wait minutes for hooks will find ways to bypass them, undermining the entire quality infrastructure.

**Check Changed Files Only**: Run static analysis and tests only on files included in the current commit, not the entire codebase. Full-codebase checks belong in CI/CD pipelines.

**Provide Clear Error Messages**: When a hook blocks a commit, explain exactly what failed, where, and how to fix it. Cryptic error messages lead to frustration and bypass attempts.

**Version Control Hooks**: Store hook scripts in the repository (e.g., `.githooks/`) rather than relying on developer-local configuration. Use `core.hooksPath` or project setup scripts to ensure all developers use the same hooks.

**Phase Ordering**: Run fastest checks first. If secret detection takes 1 second and compilation takes 15 seconds, run secret detection first to provide fast feedback for the most critical issue.

**Graceful Degradation**: If a hook depends on an external tool that might not be installed, check for its presence and provide a helpful error message rather than a cryptic failure.

## Use Cases

**Quality Standard Enforcement**: Ensuring that code quality standards (zero warnings, complete typespecs, no anti-patterns) are mechanically enforced rather than relying on developer discipline or review thoroughness.

**Secret Prevention**: Detecting accidentally staged credentials, API keys, and private keys before they enter repository history, where they persist even after deletion from the working tree.

**Regression Prevention**: Running tests for changed modules before commit, catching regressions at the earliest possible point in the development cycle.

**Standard Compliance**: Enforcing coding standards (formatting, naming conventions, documentation requirements) consistently across all contributors regardless of IDE configuration.

**Security Scanning**: Running lightweight security checks (dependency vulnerability scanning, unsafe function detection) before code enters the repository.

## Related Concepts

- [Quality Gates](@/glossary/quality-gates.md) - Full enforcement pipeline that hooks invoke
- [Session Discipline](@/glossary/session-discipline.md) - Protocol forbidding hook bypass
- [Violation Protocol](@/glossary/violation-protocol.md) - Escalation for hook bypass attempts
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Compilation standard enforced by hooks
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Governing framework mandating hook compliance
- [Quality Debt](@/glossary/quality-debt.md) - QDP scanning performed by pre-commit hooks
- [Regression Test](@/glossary/regression-test.md) - Test execution triggered by hooks

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)