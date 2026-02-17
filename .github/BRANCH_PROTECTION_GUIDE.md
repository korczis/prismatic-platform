# GitHub Branch Protection & CI/CD Configuration Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-16
**Status**: Production Ready

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Automated CI/CD Workflows](#automated-cicd-workflows)
3. [Branch Protection Rules](#branch-protection-rules)
4. [Required Status Checks](#required-status-checks)
5. [PR Automation Features](#pr-automation-features)
6. [Setup Instructions](#setup-instructions)
7. [Troubleshooting](#troubleshooting)

---

## Overview

The Prismatic Platform uses comprehensive GitHub Actions workflows to ensure code quality, automate testing, and enforce platform standards. This guide covers:

- ✅ Automatic CI/CD on all commits and pull requests
- ✅ Comprehensive quality gates (zero warnings, Credo, static analysis)
- ✅ Automated PR labeling and status reporting
- ✅ Branch protection rules for main/develop branches
- ✅ Required status checks before merging

---

## Automated CI/CD Workflows

### 1. Main CI/CD Pipeline (`.github/workflows/ci.yml`)

**Trigger**: Runs on **ALL** branch commits and **ALL** pull requests

**Jobs**:
- **Setup** - Dependency caching and installation
- **Quality Gates** (9 jobs):
  - Compilation (dev/test/prod) with zero warnings
  - Credo strict mode
  - Code formatting
  - Memory safety (String.to_atom violations)
  - Timing patterns (Process.sleep violations)
  - TODO triage (ticket reference enforcement)
- **Tests** (2 jobs):
  - Unit tests with TimescaleDB + Meilisearch
  - Integration tests
- **Build** (2 jobs, main/develop only):
  - Production build
  - Docker image build
- **Security** (2 jobs, scheduled/main):
  - Dependency audit
  - Outdated packages check
- **Documentation** (1 job):
  - Knowledge index update

**Duration**: ~8-12 minutes for full pipeline

### 2. Quality Gates Workflow (`.github/workflows/quality-gates.yml`)

**Trigger**: Runs on **ALL** branch commits and **ALL** pull requests

**Jobs**:
- Zero warning enforcement (dev/test/prod)
- Credo strict mode
- Static analysis (memory safety, timing patterns, guard functions)
- TODO format validation
- Hygiene scan
- Test execution
- Server startup verification

**Duration**: ~6-10 minutes

### 3. PR Automation Workflow (`.github/workflows/pr-automation.yml`)

**Trigger**: Runs on **ALL** pull request events (opened, synchronized, reopened)

**Features**:
- **Auto-labeling**:
  - Size labels (XS/S/M/L/XL based on lines changed)
  - Type labels (elixir, frontend, liveview, documentation, ci-cd, database, tests, configuration)
- **Status comments**:
  - Change summary table
  - Automated checks status
  - Reviewer checklist
- **Required files check**:
  - Test coverage validation
  - Session context recommendation
- **Quality metrics summary**:
  - PR quality dashboard
  - Quick links to actions and files

**Duration**: ~1-2 minutes

### 4. Scheduled Maintenance (`.github/workflows/scheduled.yml`)

**Trigger**: Weekly (Sundays at midnight UTC) + manual dispatch

**Jobs**:
- Security audit with automatic issue creation
- Outdated dependencies check
- Documentation archival

---

## Branch Protection Rules

### Recommended Settings for `main` Branch

Navigate to: **Settings → Branches → Add branch protection rule**

```yaml
Branch name pattern: main

✅ Require a pull request before merging
  ✅ Require approvals: 1
  ✅ Dismiss stale pull request approvals when new commits are pushed
  ✅ Require review from Code Owners (optional)

✅ Require status checks to pass before merging
  ✅ Require branches to be up to date before merging

  Required status checks (select all):
    - Setup Dependencies
    - Quality - Compile (dev)
    - Quality - Compile (test)
    - Quality - Compile (prod)
    - Quality - Credo
    - Quality - Format Check
    - Quality - Memory Safety
    - Quality - Timing Patterns
    - Quality - TODO Triage
    - Tests - Unit
    - Zero Warning + Credo Enforcement
    - Auto-Label PR
    - PR Status Comment

✅ Require conversation resolution before merging

✅ Require signed commits (optional but recommended)

✅ Require linear history (optional)

✅ Include administrators (recommended)

✅ Restrict who can push to matching branches (optional)
  - Add teams/users who can push directly
```

### Recommended Settings for `develop` Branch

Same as `main` but optionally:
- Reduce required approvals to 0 or 1
- Keep all status checks required
- Allow force pushes for maintainers (use with caution)

### Settings for Feature Branches (`claude/**`, `feature/**`)

```yaml
Branch name pattern: claude/** OR feature/**

✅ Require status checks to pass before merging
  Required status checks:
    - Quality - Compile (dev)
    - Quality - Compile (test)
    - Quality - Credo
    - Quality - Format Check
    - Tests - Unit

⚠️  No approval requirements (for faster iteration)
⚠️  Allow force pushes (for rebasing)
```

---

## Required Status Checks

### Critical (Must Pass) ✅

These checks **MUST** pass before any merge to main/develop:

| Check Name | Description | Failure Impact |
|------------|-------------|----------------|
| **Setup Dependencies** | Dependency installation | Blocks all downstream jobs |
| **Quality - Compile (dev)** | Zero warnings in dev mode | Code quality violation |
| **Quality - Compile (test)** | Zero warnings in test mode | Test environment broken |
| **Quality - Compile (prod)** | Zero warnings in prod mode | Production build broken |
| **Quality - Credo** | Credo strict mode | Code style violation |
| **Quality - Format Check** | Code formatting | Style inconsistency |
| **Quality - Memory Safety** | String.to_atom violations | Memory leak risk |
| **Quality - Timing Patterns** | Process.sleep violations | Performance issue |
| **Quality - TODO Triage** | TODO format validation | Ticket tracking broken |
| **Tests - Unit** | Unit test suite | Functionality broken |

### Important (Should Pass) ⚠️

These checks should pass but can be bypassed with admin override:

| Check Name | Description | Bypass Conditions |
|------------|-------------|-------------------|
| **Tests - Integration** | Integration tests | Known flaky tests |
| **Build - Production** | Production build | Build config changes |
| **Zero Warning Enforcement** | Comprehensive quality check | Emergency hotfix |

### Informational (Non-blocking) ℹ️

These checks provide information but don't block merges:

| Check Name | Description |
|------------|-------------|
| **Auto-Label PR** | Automatic PR labeling |
| **PR Status Comment** | PR metrics dashboard |
| **Documentation - Knowledge Index** | Docs update |
| **Security - Audit** | Dependency security scan |

---

## PR Automation Features

### Auto-Labeling

Labels are automatically applied based on:

1. **Size** (lines changed):
   - `size/XS`: < 10 lines
   - `size/S`: 10-50 lines
   - `size/M`: 50-200 lines
   - `size/L`: 200-500 lines
   - `size/XL`: > 500 lines

2. **Type** (files changed):
   - `elixir`: `.ex`, `.exs` files
   - `frontend`: `.js`, `.jsx`, `.ts`, `.tsx`, `.css` files
   - `liveview`: `_live.ex`, `.heex` files
   - `documentation`: `.md` files
   - `ci-cd`: `.github/workflows/` files
   - `database`: `priv/repo/migrations/` files
   - `tests`: `_test.exs` files
   - `configuration`: `config/` files

### Status Comments

Automatically posted on PRs with:
- Change summary table (files changed by category)
- Automated checks status
- Reviewer checklist
- Quick links to CI/CD results

### Required Files Check

Validates:
- ✅ Tests included when Elixir code changes
- ✅ Session context for large changes (>100 lines)
- ⚠️ Warnings (non-blocking) for missing items

---

## Setup Instructions

### Initial Setup

1. **Navigate to Repository Settings**
   ```
   https://github.com/YOUR_ORG/prismatic-platform/settings
   ```

2. **Enable Actions**
   - Go to **Settings → Actions → General**
   - Select "Allow all actions and reusable workflows"
   - Enable "Allow GitHub Actions to create and approve pull requests"

3. **Configure Secrets** (if needed)
   - Go to **Settings → Secrets and variables → Actions**
   - Add any required secrets (API keys, tokens, etc.)

4. **Set Up Branch Protection**
   - Go to **Settings → Branches**
   - Add protection rules for `main` and `develop` (see above)

5. **Configure Required Status Checks**
   - Edit branch protection rule
   - Select all critical status checks from the list
   - Enable "Require branches to be up to date before merging"

### Verify Setup

1. **Create a test PR**:
   ```bash
   git checkout -b test/ci-verification
   echo "# Test" > TEST.md
   git add TEST.md
   git commit -m "test: Verify CI/CD setup"
   git push -u origin test/ci-verification
   ```

2. **Open PR on GitHub**
   - Create PR to `develop` branch
   - Wait for all checks to run (~10 minutes)

3. **Verify**:
   - ✅ All quality gates should pass
   - ✅ PR should be auto-labeled
   - ✅ Status comment should appear
   - ✅ Required checks should show in PR

### Maintenance

**Weekly**:
- Review scheduled maintenance workflow results
- Check for security audit issues
- Review outdated dependencies

**Monthly**:
- Review and update required status checks
- Audit branch protection rules
- Review PR automation effectiveness

---

## Troubleshooting

### Common Issues

#### 1. Status Checks Not Appearing

**Problem**: Required status checks don't show up in PR

**Solutions**:
- Ensure workflows have run at least once on the base branch
- Check workflow syntax with `gh workflow view`
- Verify workflow is enabled in Actions settings
- Check branch protection rule configuration

#### 2. Auto-Labeling Not Working

**Problem**: PRs not getting automatic labels

**Solutions**:
- Verify PR automation workflow is enabled
- Check GitHub Actions permissions (need `pull-requests: write`)
- Review workflow logs for errors
- Ensure labels exist in repository settings

#### 3. Required Checks Blocking PR

**Problem**: PR blocked by failing required check

**Solutions**:
- Review workflow logs to identify failure
- Fix the underlying issue (compilation, tests, etc.)
- If emergency: Admin can override with "Bypass branch protections"
- For false positives: Remove check from required list temporarily

#### 4. Workflow Taking Too Long

**Problem**: CI/CD pipeline runs for >15 minutes

**Solutions**:
- Check cache hit rate for dependencies
- Review parallel job execution
- Consider splitting large test suites
- Optimize database setup steps

#### 5. Permission Denied Errors

**Problem**: Workflow fails with permission errors

**Solutions**:
- Check workflow permissions block
- Verify GITHUB_TOKEN has required scopes
- For repo secrets: Ensure secrets are configured
- For organization: Check organization security settings

---

## CI/CD Workflow Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                     GitHub Actions CI/CD                     │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
        ┌─────────────────────────────────────────┐
        │  Trigger: Push or Pull Request (ANY)     │
        └─────────────────────────────────────────┘
                              │
        ┌─────────────────────┴─────────────────────┐
        │                                           │
        ▼                                           ▼
┌────────────────┐                         ┌────────────────┐
│  Main CI/CD    │                         │  Quality Gates │
│   Pipeline     │                         │    Workflow    │
└────────────────┘                         └────────────────┘
        │                                           │
        ├──► Setup Dependencies                     ├──► Zero Warning Check
        ├──► Quality - Compile (dev/test/prod)      ├──► Credo Strict
        ├──► Quality - Credo                        ├──► Static Analysis
        ├──► Quality - Format                       ├──► Memory Safety
        ├──► Quality - Memory Safety                ├──► Timing Patterns
        ├──► Quality - Timing Patterns              ├──► TODO Format
        ├──► Quality - TODO Triage                  ├──► Hygiene Scan
        ├──► Tests - Unit ────────────┐             ├──► Tests
        ├──► Tests - Integration      │             └──► Server Startup
        ├──► Build - Production       │
        └──► Build - Docker           │
                                      │
                                      ▼
                            ┌─────────────────┐
                            │  PR Automation  │
                            │    Workflow     │
                            └─────────────────┘
                                      │
                                      ├──► Auto-Label (size/type)
                                      ├──► Status Comment
                                      ├──► Required Files Check
                                      └──► Quality Summary
                                              │
                                              ▼
                                    ┌──────────────────┐
                                    │  All Checks Pass │
                                    │   ✅ Ready to    │
                                    │      Merge       │
                                    └──────────────────┘
```

---

## Status Check Matrix

| Workflow | Job | Runtime | Blocking | On Push | On PR |
|----------|-----|---------|----------|---------|-------|
| **ci.yml** | Setup | 2-3 min | ✅ Yes | ✅ | ✅ |
| | Quality - Compile (dev) | 1-2 min | ✅ Yes | ✅ | ✅ |
| | Quality - Compile (test) | 1-2 min | ✅ Yes | ✅ | ✅ |
| | Quality - Compile (prod) | 1-2 min | ✅ Yes | main/dev | main/dev |
| | Quality - Credo | 1 min | ✅ Yes | ✅ | ✅ |
| | Quality - Format | <1 min | ✅ Yes | ✅ | ✅ |
| | Quality - Memory Safety | <1 min | ✅ Yes | ✅ | ✅ |
| | Quality - Timing Patterns | <1 min | ✅ Yes | ✅ | ✅ |
| | Quality - TODO Triage | <1 min | ✅ Yes | ✅ | ✅ |
| | Tests - Unit | 3-5 min | ✅ Yes | ✅ | ✅ |
| | Tests - Integration | 2-4 min | ⚠️ Optional | ✅ | ✅ |
| | Build - Production | 2-3 min | ⚠️ Optional | main/dev | main/dev |
| | Build - Docker | 3-5 min | ❌ No | main | main |
| **quality-gates.yml** | Zero Warning Check | 6-10 min | ✅ Yes | ✅ | ✅ |
| **pr-automation.yml** | Auto-Label | <1 min | ❌ No | ❌ | ✅ |
| | Status Comment | <1 min | ❌ No | ❌ | ✅ |
| | Required Files | <1 min | ❌ No | ❌ | ✅ |
| **scheduled.yml** | Security Audit | 2-3 min | ❌ No | weekly | ❌ |

**Legend**:
- ✅ Required/Always runs
- ⚠️ Conditional/Optional
- ❌ Not applicable/Non-blocking

---

## Quick Reference

### Enable All Workflows

```bash
# List all workflows
gh workflow list

# Enable a specific workflow
gh workflow enable "CI/CD Pipeline"
gh workflow enable "Quality Gates - Zero Warning Enforcement"
gh workflow enable "PR Automation"

# View workflow runs
gh run list --workflow="CI/CD Pipeline"
```

### Test Workflow Locally (with act)

```bash
# Install act
brew install act  # macOS
# or
curl https://raw.githubusercontent.com/nektos/act/master/install.sh | sudo bash

# Run a specific workflow
act push --workflows .github/workflows/ci.yml

# Run with secrets
act push --secret-file .secrets --workflows .github/workflows/ci.yml
```

### Monitor Workflow Status

```bash
# Watch workflow run in real-time
gh run watch

# View workflow run logs
gh run view --log

# Re-run failed jobs
gh run rerun <run-id> --failed
```

---

## Best Practices

### For Developers

1. **Always run quality checks locally before pushing**:
   ```bash
   mix compile --warnings-as-errors --force
   mix credo --strict
   mix format --check-formatted
   mix test
   ```

2. **Keep PRs small** (<200 lines when possible)

3. **Add tests** for all code changes

4. **Update documentation** when changing behavior

5. **Respond to PR automation comments** and checklist items

### For Reviewers

1. **Check all automated status checks** before approving

2. **Review PR automation summary** for change context

3. **Ensure tests are comprehensive** (not just passing)

4. **Verify session context** for large changes

5. **Use "Request changes"** if quality gates fail

### For Maintainers

1. **Monitor workflow success rates** weekly

2. **Update required checks** as platform evolves

3. **Review and merge Dependabot PRs** promptly

4. **Audit branch protection rules** monthly

5. **Keep workflows optimized** (caching, parallelization)

---

## Support

**Documentation**:
- [GitHub Actions Docs](https://docs.github.com/actions)
- [Workflow Syntax](https://docs.github.com/actions/reference/workflow-syntax-for-github-actions)
- [CLAUDE.md](../CLAUDE.md) - Platform requirements

**Internal Resources**:
- `.claude/docs/QUALITY_GATES.md` - Quality gates documentation
- `.claude/workflows/` - Standard workflows
- `.claude/protocols/` - Development protocols

**Issues**:
- Report CI/CD issues with label `ci-cd`
- Tag with `priority:high` for blocking issues
- Include workflow run URL in issue description

---

**Version**: 1.0.0
**Last Updated**: 2025-11-16
**Maintained by**: Prismatic Platform Team
**Status**: ✅ Production Ready

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
