# ShellCheck Integration - Prismatic Platform

**Version**: 1.0.0
**Authority**: ARCHER SUPREME Quality Enforcement
**Doctrine**: NO MERCY, NO DOUBTS

## Overview

ShellCheck is integrated as a mandatory quality gate for all shell scripts in the platform. This ensures consistent, secure, and portable shell scripting practices across the codebase.

## Quick Start

### Installation

```bash
# macOS
brew install shellcheck

# Ubuntu/Debian
apt-get install shellcheck

# Fedora
dnf install ShellCheck

# Docker (no installation needed)
docker run --rm -v "$PWD:/mnt" koalaman/shellcheck:stable scripts/*.sh
```

### Running Locally

```bash
# Lint all scripts
./scripts/shellcheck-lint.sh

# Lint only changed scripts (fast)
./scripts/shellcheck-lint.sh --quick

# Get detailed fix suggestions
./scripts/shellcheck-lint.sh --fix

# CI mode (machine-readable output)
./scripts/shellcheck-lint.sh --ci

# Lint specific file
./scripts/shellcheck-lint.sh scripts/deploy.sh
```

## Configuration

Configuration is in `.shellcheckrc` at the project root.

### Enabled Checks

All ShellCheck rules are enabled by default. The following are explicitly disabled with justification:

| Code | Description | Reason for Disabling |
|------|-------------|---------------------|
| SC1090 | Can't follow non-constant source | Dynamic sourcing used for flexibility |
| SC1091 | Not following sourced files | Sourced files may not exist at lint time |
| SC2034 | Variable appears unused | Variables used by sourced scripts |
| SC2155 | Declare and assign separately | Existing codebase pattern, safe in context |

### Severity Levels

| Level | Description | CI Behavior |
|-------|-------------|-------------|
| error | Definite bugs | Blocks CI |
| warning | Likely bugs or bad practices | Blocks CI |
| info | Suggestions | Warns only |
| style | Stylistic issues | Shows only |

## Integration Points

### 1. Pre-commit Hook

The pre-commit hook automatically runs shellcheck on staged shell scripts:

```bash
# Located at .githooks/pre-commit-shellcheck
# Called from main pre-commit hook

# Runs on:
# - *.sh files
# - pre-* hooks
# - post-* hooks
# - commit-msg hook
```

### 2. Quality.sh

ShellCheck is integrated into the unified quality control:

```bash
./scripts/quality.sh              # Includes shellcheck in smart mode
./scripts/quality.sh full         # Full shellcheck scan
./scripts/quality.sh pre-commit   # Quick shellcheck on changed files
./scripts/quality.sh ci           # CI mode with shellcheck
```

### 3. GitLab CI

ShellCheck runs automatically in the CI pipeline:

| Job | Trigger | Behavior |
|-----|---------|----------|
| `quality:shellcheck` | MR + main branch | Blocks on warning+ |
| `quality:shellcheck:full` | Scheduled | Full scan, reports only |
| `quality:shellcheck:quick` | Manual | Changed files only |

## Common Issues and Fixes

### SC2086: Double Quote Variables

**Issue:**
```bash
# Bad
rm $file
echo $message
```

**Fix:**
```bash
# Good
rm "$file"
echo "$message"
```

### SC2046: Quote Command Substitution

**Issue:**
```bash
# Bad
files=$(ls *.txt)
for f in $files; do
```

**Fix:**
```bash
# Good - use while read or mapfile
while IFS= read -r -d '' file; do
  process "$file"
done < <(find . -name "*.txt" -print0)
```

### SC2015: A && B || C is not if-then-else

**Issue:**
```bash
# Bad - C runs if B fails, not just if A fails
command && success || failure
```

**Fix:**
```bash
# Good
if command; then
  success
else
  failure
fi
```

### SC2164: cd Without Error Handling

**Issue:**
```bash
# Bad
cd /some/directory
do_something
```

**Fix:**
```bash
# Good
cd /some/directory || exit 1
do_something
```

## Exclusions

### Per-File Exclusions

For scripts that need specific exclusions, add at the top:

```bash
#!/bin/bash
# shellcheck disable=SC2154  # Variables set by sourced script
```

### Per-Line Exclusions

For specific lines:

```bash
# shellcheck disable=SC2086
echo $unquoted_intentionally
```

### Generated Scripts

For generated or template scripts, document the exclusion:

```bash
#!/bin/bash
# This script is generated - shellcheck exclusions are intentional
# shellcheck disable=SC2154,SC2034
```

## Reporting

### Local Report

```bash
./scripts/shellcheck-lint.sh --verbose 2>&1 | tee shellcheck-report.txt
```

### CI Report

Reports are stored as artifacts:
- `.aiad/reports/shellcheck/summary.json` - JSON summary
- `.aiad/reports/shellcheck/report.json` - Full report

## Troubleshooting

### ShellCheck Not Finding Config

Ensure `.shellcheckrc` is in the project root and shellcheck is run from there.

### False Positives

1. Verify the issue is actually a false positive
2. Add inline exclusion with comment explaining why
3. If pattern is common, consider adding to `.shellcheckrc`

### Performance

For large codebases:
- Use `--quick` mode for changed files only
- CI parallelizes across multiple scripts
- Docker image is pre-cached in CI

## Best Practices

1. **Run locally before commit**: Use `./scripts/shellcheck-lint.sh --quick`
2. **Fix warnings, don't suppress**: Suppressions require justification
3. **Use strict mode**: All new scripts should use `set -Eeuo pipefail`
4. **Quote variables**: Always quote unless intentionally splitting
5. **Test portability**: Use `#!/usr/bin/env bash` for portability

## See Also

- [ShellCheck Wiki](https://github.com/koalaman/shellcheck/wiki)
- [Common Library](../scripts/lib/common.sh) - Shared functions
- [Quality Gates](./QUALITY_GATES.md) - Full quality documentation
- [Pre-commit Hooks](../.githooks/README.md) - Hook documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
