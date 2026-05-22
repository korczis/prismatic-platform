# Session Context Timestamp Enforcement

## Overview

Session context files in `.claude/session-context/` require strict timestamp formatting to ensure:
- **Chronological ordering** — files naturally sort by creation time
- **Collision detection** — prevents duplicate timestamps within the same minute
- **Unique identity** — each session has a globally unique timestamp identifier
- **Compliance** — enforced at pre-commit stage with emergency bypass options

## File Naming Convention

### Format

```
YYYY-MM-DD-HHMMSS-slug.md
```

### Components

| Component | Format | Range | Example |
|-----------|--------|-------|---------|
| **Date** | `YYYY-MM-DD` | Valid calendar date | `2026-05-22` |
| **Time** | `HHMMSS` | 00:00:00 — 23:59:59 | `140530` |
| **Slug** | kebab-case | `a-z`, `0-9`, hyphens | `embodiment-phase2-iie` |
| **Extension** | `.md` | Markdown | `.md` |

### Examples

#### Valid Filenames ✅

```
2026-05-22-140530-embodiment-phase2-iie-committed.md
2026-05-22-133200-dashboard-chart-implementation.md
2026-05-14-235959-final-delivery-ma-dd.md
2026-03-15-090000-archer-supreme-session.md
2024-12-17-162145-hawkeye-production-monitoring-session.md
```

#### Invalid Filenames ❌

| Filename | Problem |
|----------|---------|
| `2026-05-22-embodiment-phase2.md` | Missing timestamp (HH:MM:SS) |
| `05-22-2026-140530-session.md` | Wrong date format |
| `session-context-2026-05-22.md` | Components in wrong order |
| `2026-05-22-25-0000-bad-hour.md` | Invalid hour (25 > 23) |
| `2026-05-22-140560-bad-seconds.md` | Invalid seconds (60 > 59) |
| `2026-05-22-140530-Embodiment-Phase2.md` | Slug not kebab-case (capitals) |
| `2026-05-22-140530-embodiment_phase2.md` | Slug with underscores (should be hyphens) |

## Pre-Commit Hook

### Location

```
.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh
```

### Validation Steps

1. **Filename Format** — Regex match: `YYYY-MM-DD-HHMMSS-slug.md`
2. **Date Validation** — Confirms date is valid calendar date
3. **Time Validation** — Confirms HH:MM:SS within 00:00:00 — 23:59:59
4. **Slug Validation** — Confirms kebab-case format
5. **Collision Detection** — No two files with identical YYYY-MM-DD-HHMMSS

### Behavior

#### Success Path

```
[session-context] all 3 file(s) pass timestamp enforcement
```

**Exit Code**: `0` (commit allowed)

#### Failure Path

```
━━━ SESSION-CONTEXT TIMESTAMP: FORMAT VIOLATIONS ━━━
Invalid filename format in .claude/session-context/:
  ✗ 2026-05-22-embodiment-phase2.md
  ✗ session-context-2026-05-22.md

Expected format: YYYY-MM-DD-HHMMSS-slug.md
Examples:
  ✅ 2026-05-22-140530-embodiment-phase2-iie.md
  ✅ 2026-05-22-133200-dashboard-implementation.md
  ❌ 2026-05-22-embodiment-phase2.md (missing time)

Helper script to generate correctly named files:
  scripts/session_context_new.sh <slug-description>

Bypass options (narrow cases only):
  1. Rename file(s) to match format (recommended)
  2. Use helper script: scripts/session_context_new.sh <slug>
  3. Emergency bypass: [HYGIENE:SESSION_CONTEXT] in commit message
  4. Environment bypass: SESSION_CONTEXT_BYPASS=1 git commit
```

**Exit Code**: `1` (commit blocked)

### Performance

- **Typical case**: < 100ms for < 50 session context files
- **Collision scan**: O(n) where n = number of staged files
- **Regex validation**: Built-in bash (no external deps)

### Audit Logging

All hook invocations are logged to `.trinity-hooks.log`:

```
[2026-05-22T14:05:30Z] SESSION-CONTEXT PASS valid_files=3
[2026-05-22T14:10:45Z] SESSION-CONTEXT BLOCKED invalid_files=2 collisions=0
[2026-05-22T14:15:20Z] SESSION-CONTEXT BYPASS-TAG [HYGIENE:SESSION_CONTEXT] detected; skipping
```

## Helper Script

### Usage

```bash
scripts/session_context_new.sh <slug> [--options]
```

### Arguments

```
<slug>    Kebab-case description (a-z, 0-9, hyphens)
          Used in filename: YYYY-MM-DD-HHMMSS-<slug>.md
```

### Options

| Option | Description |
|--------|-------------|
| `--editor vim\|nano\|code` | Override default editor (env: `$EDITOR`) |
| `--template minimal` | Use minimal template (title + body) |
| `--template full` | Use full template with sections |
| `--dry-run` | Show what would be created, don't create |
| `--help` | Show help message |

### Examples

#### Basic Usage

```bash
scripts/session_context_new.sh embodiment-phase2-iie-committed
```

Creates and opens in `$EDITOR`:
```
.claude/session-context/2026-05-22-140530-embodiment-phase2-iie-committed.md
```

#### With Specific Editor

```bash
scripts/session_context_new.sh dashboard-implementation --editor code
# Opens in VS Code
```

#### Using Full Template

```bash
scripts/session_context_new.sh final-delivery-ma-dd --template full
# Uses comprehensive template with sections
```

#### Dry-Run Mode

```bash
scripts/session_context_new.sh test-session --dry-run
# Shows what would be created, doesn't create file
```

### Template Styles

#### Default Template

Balanced structure with:
- Summary section
- Key achievements (bulleted list)
- Technical details
- Next steps
- References

Best for: Most session context files

#### Minimal Template

Lightweight structure with:
- Title
- Date metadata
- Empty body

Best for: Quick notes, status updates

#### Full Template

Comprehensive structure with:
- Executive summary
- Objectives
- Approach & methodology
- Key achievements (detailed)
- Technical implementation
- Metrics & performance
- Challenges & resolutions
- Integration & deployment
- Quality & compliance
- Next steps
- References
- Timeline

Best for: Major initiatives, complex projects, detailed analysis

### Collision Handling

If the exact timestamp already exists, the script automatically increments the seconds:

```
Warning: file with timestamp 2026-05-22-140530 already exists
Retrying with incremented second...
✓ Using adjusted timestamp: 2026-05-22-140531
```

This ensures unique timestamps even if you create multiple files in the same second.

### Output

After file creation, the script provides:

```
✓ Created: .claude/session-context/2026-05-22-140530-embodiment-phase2-iie.md
✓ Timestamp: 2026-05-22-140530
✓ Template: default

Opening in vim...

[Editor opens]

Session context file ready for git:
  git add .claude/session-context/2026-05-22-140530-embodiment-phase2-iie.md
  git commit -m 'docs(session): embodiment-phase2-iie'
```

## Bypass Mechanisms

### Recommended: Fix the Filename

The best approach is to rename files to match the format:

```bash
mv .claude/session-context/old-session.md \
   .claude/session-context/2026-05-22-140530-old-session.md
git add .claude/session-context/2026-05-22-140530-old-session.md
git commit -m 'docs(session): old-session'
```

### Option 1: Use Helper Script

Use the helper script to generate properly named files:

```bash
scripts/session_context_new.sh your-slug-here
```

### Option 2: Per-Commit Bypass

Add `[HYGIENE:SESSION_CONTEXT]` to commit message:

```bash
git commit -m "docs(session): legacy context files

This commit updates legacy session context files with timestamps.

[HYGIENE:SESSION_CONTEXT]"
```

**Note**: This is intended for narrow cases only (legacy files, bulk migrations). Regular sessions should use proper format.

### Option 3: Emergency Environment Bypass

Set environment variable for single commit:

```bash
SESSION_CONTEXT_BYPASS=1 git commit -m "docs: session context update"
```

**Note**: This is logged to `.trinity-hooks.log` for audit trail.

**Warning**: This should only be used in genuine emergencies (e.g., recovering from external source). Regular development should use helper script.

### Bypass Audit Logging

All bypasses are logged to `.trinity-hooks.log`:

```
[2026-05-22T14:05:30Z] SESSION-CONTEXT BYPASS-TAG [HYGIENE:SESSION_CONTEXT] detected; skipping
[2026-05-22T14:10:45Z] SESSION-CONTEXT BYPASS-ENV SESSION_CONTEXT_BYPASS=1 active; skipping
```

## Integration with Existing Infrastructure

### Pre-Commit Hook Pipeline

This hook is part of the standard pre-commit pipeline:

```
.githooks/pre-commit → .githooks/pre-commit.d/ → [all *.sh hooks]
```

Hooks are executed in numerical order:
- `01-universal-doctrine-enforcement`
- ...
- `75-session-context-timestamp-enforcement` (this hook)
- ...
- `95-nclb-validation`

### Doctrine Compliance

This hook enforces:

- **HYGIENE Pillar** — Repository cleanliness, consistent naming, organization
- **CZE Pillar** — Czech-language documentation guidance

### No Dependencies

The hook requires only:
- Bash (built-in)
- `git` (already in use)
- `date` (system utility)
- `grep` (system utility)

No external tools, no jq, no Python, no special environments.

## Testing

### Manual Testing

```bash
# Test 1: Valid file passes
touch .claude/session-context/2026-05-22-140530-test-session.md
git add .claude/session-context/2026-05-22-140530-test-session.md
git commit -m "test: valid session context format"  # Should pass

# Test 2: Invalid format is blocked
touch .claude/session-context/invalid-session.md
git add .claude/session-context/invalid-session.md
git commit -m "test: invalid session context format"  # Should fail

# Test 3: Collision detection
touch .claude/session-context/2026-05-22-140530-test1.md
touch .claude/session-context/2026-05-22-140530-test2.md
git add .claude/session-context/2026-05-22-140530-test*.md
git commit -m "test: collision detection"  # Should fail
```

### Hook Self-Test

```bash
.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh --self-test
# Output: session-context-timestamp-enforcement self-test: OK
# Exit code: 0
```

## Troubleshooting

### Hook is blocking my commit

**Problem**: Pre-commit hook rejects session context files

**Solution**:

1. Check filenames match format `YYYY-MM-DD-HHMMSS-slug.md`:
   ```bash
   ls -la .claude/session-context/*.md
   ```

2. Use helper script to generate properly named files:
   ```bash
   scripts/session_context_new.sh your-slug
   ```

3. If files need renaming:
   ```bash
   mv .claude/session-context/old-name.md \
      .claude/session-context/2026-05-22-140530-new-name.md
   ```

### Timestamp collision

**Problem**: Script says timestamp already exists

**Helper script**: Automatically increments seconds
```bash
scripts/session_context_new.sh my-slug
# Automatically finds next available timestamp
```

**Manual fix**: Use different second
```bash
# Instead of 140530, use 140531
mv .claude/session-context/2026-05-22-140530-session.md \
   .claude/session-context/2026-05-22-140531-session.md
```

### Need to bypass for legitimate reason

**Use per-commit bypass** (narrow cases only):

```bash
git commit -m "docs(session): migrating legacy sessions

[HYGIENE:SESSION_CONTEXT]"
```

**Record reason** in session context file or separate issue.

## Best Practices

### 1. Use Helper Script

Always use the helper script to generate new session context files:

```bash
scripts/session_context_new.sh your-slug-description
```

This ensures proper format, timestamp uniqueness, and content structure.

### 2. Descriptive Slugs

Use clear, descriptive slugs that capture session purpose:

```
✅ Good:
  - embodiment-phase2-iie-committed
  - dashboard-chart-implementation
  - final-delivery-ma-dd
  - archer-supreme-overnight-credo

❌ Bad:
  - session1
  - work-today
  - stuff
  - xxx
```

### 3. Consistent Case

Slugs must be lowercase (kebab-case):

```
✅ Good:
  - phase2-implementation
  - ma-dd-final-delivery

❌ Bad:
  - Phase2Implementation
  - MA_DD_Final_Delivery
```

### 4. Update Session Context Regularly

Create session context files as work progresses:

```bash
# Start of session
scripts/session_context_new.sh my-mission-start

# Mid-session checkpoint
scripts/session_context_new.sh my-mission-progress

# End of session
scripts/session_context_new.sh my-mission-complete
```

### 5. Link Related Sessions

In session context files, link to related sessions:

```markdown
## Related Sessions

- [Initial discovery](../2026-05-22-120000-my-mission-discovery.md)
- [Follow-up work](../2026-05-23-090000-my-mission-followup.md)
```

## Reference

### Environment Variables

| Variable | Purpose | Default | Scope |
|----------|---------|---------|-------|
| `SESSION_CONTEXT_BYPASS` | Emergency bypass | `0` | Pre-commit hook |
| `EDITOR` | Editor for script | `vim` | Helper script |

### Command Reference

```bash
# Create new session context file
scripts/session_context_new.sh <slug>

# With specific options
scripts/session_context_new.sh <slug> --editor code --template full

# Dry-run (preview)
scripts/session_context_new.sh <slug> --dry-run

# Test helper script
scripts/session_context_new.sh --help

# Test pre-commit hook
.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh --self-test
```

### Files

| Path | Purpose |
|------|---------|
| `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh` | Pre-commit enforcement hook |
| `scripts/session_context_new.sh` | Helper script for file generation |
| `.claude/session-context/` | Session context files directory |
| `.trinity-hooks.log` | Audit log (all hook invocations) |

### Related Documentation

- **Git Hooks**: [.githooks/pre-commit.d/README.md](./.githooks/pre-commit.d/README.md)
- **Session Context**: [.claude/session-context/README.md](./../.claude/session-context/README.md)
- **HYGIENE Pillar**: [.aiad/policies/hygiene.policy.md](./.aiad/policies/hygiene.policy.md)
- **CZE Pillar**: [.aiad/policies/cze-czech-language-excellence.policy.md](./.aiad/policies/cze-czech-language-excellence.policy.md)

---

**Version**: 1.0.0  
**Last Updated**: 2026-05-22  
**Status**: Design Document (not yet installed)  
**Authority**: HYGIENE Pillar (repository organization) + CZE Pillar (Czech documentation)

