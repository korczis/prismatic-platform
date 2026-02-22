---
name: commit
description: Coordinates atomic, granular git commits with comprehensive commit messages following project best practices. Creates file-by-file or smallest-bulk commits with detailed bodies explaining changes, con
---

# /commit - Atomic Commit Coordinator

**Command**: `/commit [description]`
**Agent**: `commit_coordinator`
**Category**: Development Operations
**Priority**: HIGH

## Purpose

Coordinates atomic, granular git commits with comprehensive commit messages following project best practices. Creates file-by-file or smallest-bulk commits with detailed bodies explaining changes, context, and impact.

## Usage

### Basic Usage

```
/commit "Add OSINT Czech legal integration"
```

Agent will:
1. Analyze all modified files
2. Group related changes logically
3. Create atomic commits for each group
4. Generate detailed commit messages
5. Verify all commits successful

### Advanced Usage

```
/commit "Fix broken documentation links" --granular
```

Options:
- `--granular`: Create individual commits for each file
- `--bulk`: Group related files together (default)
- `--dry-run`: Show planned commits without creating them
- `--interactive`: Prompt for commit message details

## What This Agent Does

### 1. Change Analysis
- Scans all modified files in working tree
- Identifies logical groupings (feature, fix, docs, test)
- Separates unrelated concerns
- Validates compilation and tests

### 2. Atomic Commit Creation
- Creates smallest logical commits
- File-by-file when changes are independent
- Smallest bulks when changes are coupled
- Maintains rollback safety

### 3. Detailed Commit Messages
- Conventional commit format (type, scope, description)
- Comprehensive body explaining:
  - What changes were made
  - Why changes were necessary
  - How changes were implemented
  - What components are affected
- Proper co-authorship attribution
- Link references to related work

### 4. Pre-Commit Validation
- Ensures code compiles successfully
- Runs relevant test suites
- Verifies correct branch
- Checks for merge conflicts

## Examples

### Example 1: Single Feature

```
/commit "Add rate limiting to OSINT clients"
```

**Result**:
```
feat(osint): Add rate limiting to OSINT API clients

Implemented comprehensive rate limiting for all Czech legal OSINT clients:

Changes:
- Added RateLimiter GenServer with configurable limits
- Implemented token bucket algorithm (5 req/sec, 100 req/min)
- Added exponential backoff for retries (100ms → 6.4s)
- Circuit breaker pattern for resilience

Technical Details:
- State machine tracks request timestamps
- Sliding window for rate calculation
- Telemetry events for monitoring
- Graceful degradation on limit exceeded

Testing:
- Unit tests for rate limiter logic
- Property-based tests for edge cases
- Integration tests with real API calls

Impact:
- Prevents API throttling errors
- Ensures compliance with API terms
- Improves reliability under load

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>
```

### Example 2: Multiple Atomic Commits

```
/commit "Complete OSINT system updates"
```

**Result**: 5 atomic commits created
1. `feat(osint): Add ARES API client` (ares_client.ex)
2. `feat(osint): Add Commercial Register client` (or_client.ex)
3. `feat(osint): Add investigation orchestrator` (investigation_orchestrator.ex)
4. `test(osint): Add comprehensive client tests` (*_test.exs files)
5. `docs(osint): Document Czech legal integration` (docs/)

### Example 3: Bug Fix

```
/commit "Fix memory leak in telemetry collector"
```

**Result**:
```
fix(telemetry): Fix memory leak in system collector

Fixed memory leak caused by accumulating telemetry events:

Problem:
- TelemetryCollector accumulated events without cleanup
- Memory usage grew unbounded under high load
- Eventually caused OOM crashes in production

Solution:
- Added event buffer with max size (1000 events)
- Implemented circular buffer for event storage
- Added periodic cleanup of old events (>5min)
- Memory usage now bounded at ~10MB

Root Cause:
- Events were stored in ETS without expiry
- No cleanup mechanism for old events
- Process mailbox grew unbounded

Testing:
- Added memory leak test with 10K events
- Verified buffer size stays constant
- Load tested with 1M events over 1 hour

Impact:
- Fixes production crashes
- Reduces memory footprint by 90%
- Improves system stability

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>
```

## Commit Message Format

### Structure

```
<type>(<scope>): <short summary>

<detailed body explaining changes>

<footer with references>
```

### Types
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation only
- `style`: Code style (formatting)
- `refactor`: Code restructuring
- `test`: Adding/updating tests
- `chore`: Build/tooling changes
- `perf`: Performance improvement

### Scopes
- `osint`: OSINT system
- `web`: Web interface
- `storage`: Storage layer
- `llm`: LLM integration
- `agents`: Agent system
- `telemetry`: Monitoring
- `docs`: Documentation

## Best Practices

### DO
✅ Create atomic commits (one logical change)
✅ Write detailed commit bodies
✅ Include why, not just what
✅ Reference related issues/PRs
✅ Verify tests pass before committing
✅ Use conventional commit format

### DON'T
❌ Mix unrelated changes in one commit
❌ Write vague commit messages ("fix stuff")
❌ Commit without running tests
❌ Commit directly to main branch
❌ Commit generated files unnecessarily

## Agent Workflow

1. **Analyze**: Scan modified files and group logically
2. **Validate**: Ensure code compiles and tests pass
3. **Prepare**: Draft detailed commit messages
4. **Stage**: Add files for each atomic commit
5. **Commit**: Create commits with proper messages
6. **Verify**: Confirm all commits created successfully

## Integration

### With Other Agents
- **QA Review Specialist**: Review before committing
- **QA Testing Specialist**: Run tests before committing
- **DevOps Operations Engineer**: Coordinate with CI/CD

### With Git Workflow
- Pre-commit hooks validation
- Branch protection verification
- Commit message linting
- Changelog generation

## Configuration

Agent behavior can be configured in:
```
config/commit_coordinator.exs
```

Settings:
- `atomic_commits`: Enable/disable atomic commits
- `conventional_format`: Enforce conventional commits
- `require_tests`: Block commits if tests fail
- `max_files_per_commit`: Maximum files in one commit

## Troubleshooting

### Common Issues

**"Tests are failing"**
- Agent blocks commit until tests pass
- Fix failing tests before committing
- Use `--skip-tests` flag (not recommended)

**"Too many files changed"**
- Agent will suggest breaking into smaller commits
- Use `--granular` flag for file-by-file commits

**"Commit message too short"**
- Agent requires detailed commit bodies
- Provide more context about changes

## Related Documentation

- [Agent Specification](./../agents/commit-coordinator.md)
- [Git Workflow](../../docs/development/git-workflow.md)
- [Conventional Commits](https://www.conventionalcommits.org/)

---

**Slash Command**: `/commit` active and ready
**Agent**: Commit Coordinator ready for deployment
**Status**: Fully operational

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
