# Compilation Warning Fix Scripts

**Generated**: 2025-10-29
**Purpose**: Automated and semi-automated tools to eliminate 225 compilation warnings
**Location**: `/Users/korczis/dev/prismatic-platform/scripts/`

## Quick Start

```bash
# 1. Review current warnings
./scripts/report_remaining_warnings.sh

# 2. Run all automated fixes (safest approach)
./scripts/fix_all_quick_wins.sh

# 3. Review never-matching clauses (requires manual fixes)
./scripts/review_never_matching_clauses.sh
```

## Scripts Overview

| Script | Warnings Fixed | Risk | Time | Manual Review |
|--------|---------------|------|------|---------------|
| `fix_unused_imports.sh` | 1 | ZERO | 10s | No |
| `fix_missing_aliases.sh` | 6 | ZERO | 30s | No |
| `fix_societies_functions.sh` | 2 | ZERO | 20s | No |
| `fix_all_quick_wins.sh` | 10 | ZERO | 1m | No |
| `report_remaining_warnings.sh` | 0 (info) | N/A | 30s | N/A |
| `review_never_matching_clauses.sh` | 0-80 | MEDIUM | 5m+ | Yes |

## Individual Scripts

### 1. fix_unused_imports.sh

**Purpose**: Remove unused `import Ecto.Query` statement
**Files Modified**: 1
**Warnings Fixed**: 1
**Risk**: ZERO - safely removes unused code

```bash
./scripts/fix_unused_imports.sh
```

**What it does**:
- Removes `import Ecto.Query` from Investigation module
- Creates backup (.bak file) before modification
- Verifies fix by recompiling

**Files changed**:
- `apps/prismatic/lib/prismatic/investigations/investigation.ex`

### 2. fix_missing_aliases.sh

**Purpose**: Add missing module aliases to fix undefined function warnings
**Files Modified**: 4
**Warnings Fixed**: 6
**Risk**: ZERO - adds correct aliases

```bash
./scripts/fix_missing_aliases.sh
```

**What it does**:
- Adds `alias PrismaticWeb.SSEConsumer` to PromptIdeLive
- Adds `alias PrismaticWeb.LLM.Orchestrator` to PromptIdeLive
- Adds `alias PrismaticWeb.Prompts.VariableValidator` to Prompts context
- Fixes `CrossDomainNavigation.render` to just `CrossDomainNavigation`

**Files changed**:
- `apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex`
- `apps/prismatic_web/lib/prismatic_web/contexts/prompts.ex`
- `apps/prismatic_web/lib/prismatic_web/live/prompt_editor_live.ex`

### 3. fix_societies_functions.sh

**Purpose**: Fix incorrect Societies function calls
**Files Modified**: 2
**Warnings Fixed**: 2
**Risk**: ZERO - fixes to correct function names

```bash
./scripts/fix_societies_functions.sh
```

**What it does**:
- Changes `Events.subscribe_to_society` → `Events.subscribe_society`
- Changes `PubSub.subscribe(PubSub, topic)` → `Phoenix.PubSub.subscribe(PubSub, topic)`

**Files changed**:
- `apps/prismatic_web/lib/prismatic_web/live/societies/show_live.ex`
- `apps/prismatic_web/lib/prismatic_web/live/admin/deploy_live.ex`

**Note**: Some Societies functions still need implementation:
- `get_society/1` → should use `get_society!/1` with error handling
- `list_society_members/1` → should use `list_members/1`
- `list_society_tasks/1` → needs implementation
- `list_society_runs/1` → needs implementation
- `list_society_artifacts/1` → needs implementation

### 4. fix_all_quick_wins.sh

**Purpose**: Master script that runs all automated fixes in sequence
**Files Modified**: 8
**Warnings Fixed**: 10
**Risk**: ZERO - runs other zero-risk scripts

```bash
./scripts/fix_all_quick_wins.sh
```

**What it does**:
1. Shows initial warning report
2. Runs fix_unused_imports.sh
3. Runs fix_missing_aliases.sh
4. Runs fix_societies_functions.sh
5. Shows final warning report

**Interactive**: Prompts between each step for user confirmation

### 5. report_remaining_warnings.sh

**Purpose**: Generates detailed report of remaining warnings
**Files Modified**: 0 (read-only)
**Warnings Fixed**: 0
**Risk**: N/A - information only

```bash
./scripts/report_remaining_warnings.sh
```

**What it shows**:
- Total warning count
- Breakdown by category (unused imports, undefined functions, never-matching clauses)
- Top 10 files with most warnings
- Available automated fixes
- Files requiring manual review

### 6. review_never_matching_clauses.sh

**Purpose**: Analyze never-matching case clauses and suggest fixes
**Files Modified**: 0 (generates patches in /tmp)
**Warnings Fixed**: 0-80 (requires manual fixes)
**Risk**: LOW (generates patches, doesn't modify code)

```bash
./scripts/review_never_matching_clauses.sh
```

**What it does**:
- Analyzes all 80 never-matching clause warnings
- Groups by file and shows context
- Suggests specific fixes for each file
- Optionally generates patch files in `/tmp/warning-fixes/`
- Provides fix patterns and examples

**Output**:
- Console report with file-by-file analysis
- Patch files in `/tmp/warning-fixes/` (if requested)

## Workflow

### Recommended Approach

```bash
# Step 1: Create backup branch
git checkout -b fix/compilation-warnings-backup
git checkout -b fix/compilation-warnings

# Step 2: Review current state
./scripts/report_remaining_warnings.sh

# Step 3: Run automated fixes
./scripts/fix_all_quick_wins.sh

# Step 4: Review changes
git diff

# Step 5: Test
mix compile --warnings-as-errors --force
mix test

# Step 6: Commit automated fixes
git add .
git commit -m "fix: eliminate quick-win compilation warnings

- Remove unused Ecto.Query import
- Add missing module aliases (SSEConsumer, Orchestrator, VariableValidator)
- Fix Societies function calls (subscribe_to_society → subscribe_society)
- Fix PubSub.subscribe arity
- Fix CrossDomainNavigation component syntax

Automated by scripts/fix_all_quick_wins.sh
Eliminates 10 compilation warnings with zero risk."

# Step 7: Review never-matching clauses
./scripts/review_never_matching_clauses.sh

# Step 8: Manual fixes for priority files
# (See output from step 7)

# Step 9: Commit manual fixes incrementally
git add path/to/fixed/file.ex
git commit -m "fix: remove never-matching error clause in XyzLive"

# Step 10: Verify
./scripts/report_remaining_warnings.sh
```

### Incremental Approach (Safest)

```bash
# Run one script at a time with review between each

# Fix 1: Unused imports
./scripts/fix_unused_imports.sh
git diff
git add -p
git commit -m "fix: remove unused Ecto.Query import"

# Fix 2: Missing aliases
./scripts/fix_missing_aliases.sh
git diff
git add -p
git commit -m "fix: add missing module aliases"

# Fix 3: Societies functions
./scripts/fix_societies_functions.sh
git diff
git add -p
git commit -m "fix: correct Societies function calls"

# Verify each step
mix compile --warnings-as-errors --force
```

## Safety Features

All scripts include:

1. **Backup files**: Creates `.bak` files before modification
2. **Verification**: Recompiles to check if warning resolved
3. **Dry-run capability**: Review never-matching clauses generates patches without modifying code
4. **Clear output**: Shows exactly what changed
5. **Error handling**: Exits on failure with descriptive message

## Manual Fixes Required

After running automated scripts, these issues need manual attention:

### High Priority (Blocks functionality)

1. **InvestigationPlatform module** (4 warnings)
   - Module doesn't exist
   - Either create or alias to Investigations
   - File: `apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex`

2. **Societies functions** (10+ warnings)
   - Multiple undefined/private functions
   - Add implementations to `apps/prismatic/lib/prismatic/societies.ex`

3. **Agents.Registry** (3 warnings)
   - Module doesn't exist
   - Create or alias to AgentManagement
   - File: `apps/prismatic_web/lib/prismatic_web/kernel/agents_provider.ex`

### Medium Priority (Type safety)

4. **Never-matching clauses** (80 warnings)
   - Functions typed to always succeed but code has error handlers
   - Remove unreachable error clauses
   - Use `review_never_matching_clauses.sh` for analysis

### Low Priority (Future features)

5. **DisclosureLive stubs** (7 warnings)
   - All functions return `{:error, :not_implemented}`
   - Either implement or simplify error handling

6. **CircuitBreaker** (3 warnings)
   - Module doesn't exist
   - Implement resilience pattern or stub

7. **Missing LiveViews** (2 warnings)
   - PerformanceDashboardLive
   - OpsLive
   - Create stubs or comment out routes

## Verification

After running fixes, verify:

```bash
# 1. Compilation succeeds
mix compile --warnings-as-errors --force

# 2. Count remaining warnings
mix compile --force 2>&1 | grep "warning:" | wc -l

# 3. Tests pass
mix test

# 4. Credo passes
mix credo --strict

# 5. Server starts
mix phx.server
# Manually verify - check for errors in logs

# 6. Full quality check
mix clean && \
  mix deps.get && \
  mix compile --warnings-as-errors --force && \
  MIX_ENV=test mix compile --warnings-as-errors && \
  mix credo --strict && \
  mix test
```

## Rollback

If anything goes wrong:

```bash
# Rollback all changes
git checkout fix/compilation-warnings-backup

# Or rollback specific file
git checkout HEAD -- path/to/file.ex

# Or restore from .bak file
mv path/to/file.ex.bak path/to/file.ex
```

## Expected Results

After running all automated scripts:

| Metric | Before | After Scripts | After Manual | Target |
|--------|--------|---------------|--------------|--------|
| Total Warnings | 225 | 215 | 100 | 0 |
| Unused Imports | 1 | 0 | 0 | 0 |
| Undefined Functions | 68 | 62 | 10 | 0 |
| Never-matching Clauses | 80 | 80 | 0 | 0 |
| Deprecations | 1 | 1 | 0 | 0 |
| Other | 75 | 72 | 40 | 0 |

**Time estimates**:
- Automated scripts: 1 minute
- Manual review of changes: 10 minutes
- Never-matching clause fixes: 2-4 hours
- Undefined function implementations: 4-8 hours
- Total to zero warnings: 8-16 hours

## Troubleshooting

### Script fails with permission error

```bash
chmod +x scripts/*.sh
```

### Backup files not created

```bash
# Check if sed supports -i.bak
sed --version

# On macOS, use: sed -i '' (scripts already handle this)
# On Linux, use: sed -i
```

### Warning still present after fix

```bash
# Clean and recompile
mix clean
mix deps.get
mix compile --force

# Check if fix was actually applied
git diff path/to/file.ex
```

### Tests fail after automated fixes

```bash
# Rollback and review
git diff path/to/file.ex

# Check if alias conflicts with existing code
grep "alias.*SSEConsumer" path/to/file.ex

# Run specific failing test
mix test path/to/failing_test.exs
```

## Additional Resources

- **Detailed analysis**: `tmp/self/reports/compilation-warnings-analysis-2025-10-29.md`
- **Quick summary**: `tmp/self/reports/quick-fix-summary-2025-10-29.md`
- **Zero-warning policy**: `CLAUDE.md` (Section 4)
- **Quality gates**: `CLAUDE.md` (Code Quality Gates section)

## Contributing

When adding new fix scripts:

1. Follow naming convention: `fix_<category>.sh`
2. Include verification step
3. Create backups before modification
4. Add clear output messages
5. Update this README
6. Test on backup branch first

## Questions

For issues with automated fixes:

1. Check git diff to see what changed
2. Review script output for errors
3. Try incremental approach instead of all-at-once
4. Consult detailed analysis document
5. Ask team for architectural decisions (InvestigationPlatform, CircuitBreaker, etc.)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
