---
"name": "task-finder"
"description": "Intelligent mix task discovery and execution - search, explore, and run tasks across 344+ mix tasks"
"argument-hint": "[SEARCH-TERM] [--category=quality|deploy|test] [--app=specific-app] [--dry-run]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write"
"version": "1.0.0"
"category": "task-management"
"classification": "MIX TASK INTELLIGENCE"
"operational-authority": "Task Discovery & Execution"
"mission-type": "Intelligent Task Management"
"auto-routing": "MIX TASK SPECIALIST"
"output": "TASK RECOMMENDATIONS + USAGE EXAMPLES + EXECUTION RESULTS"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "10s-2 minutes"
"success-metrics": "Relevant tasks found, successful execution, workflow optimization"
"quality-gates": "Task validation, parameter verification, safe execution"
---

**Supreme Command Note**: TASK-FINDER solves the critical developer bottleneck identified in platform analysis: 344 mix tasks with no unified discovery interface. Developers currently run `mix help` and manually search through cryptic task names. This skill provides intelligent search, categorization, and safe execution.

## Critical Problem Solved

**Before**: "Which mix task does X?" → Manual search through 344 tasks
**After**: "Find quality tasks" → Intelligent categorization and execution

**Impact**: Reduces cognitive load, accelerates experimentation, enables task discovery

## Core Discovery Engine

### Intelligent Task Search
```bash
# Semantic search across task names and documentation
/task-finder quality
```

**Search Results**:
```markdown
# 🔍 Mix Task Search: "quality"

## Primary Quality Tasks (8 found)
1. **mix quality.gates** - Comprehensive quality gate orchestrator (13 checks)
   - Usage: `mix quality.gates [--brief]`
   - Runtime: 45-90s | Score: 0-100 | Targets: ≥95 (Excellent), ≥80 (Acceptable)

2. **mix quality.memory_safety** - String.to_atom violation detection
   - Usage: `mix quality.memory_safety [--fix]`
   - Runtime: 5-15s | Found: 0 violations | Target: 0 violations

3. **mix quality.unsafe_map_access** - Map access safety validation
   - Usage: `mix quality.unsafe_map_access [--pattern=pattern]`
   - Runtime: 10-20s | Found: 0 violations | Target: 0 violations

## Related Tasks (5 found)
4. **mix credo** - Code style and quality analysis
5. **mix dialyzer** - Static type analysis
6. **mix compile --warnings-as-errors** - Zero-warning compilation

## Suggested Workflow
```bash
# Quality check workflow (based on recent commit patterns)
mix quality.gates              # Overall check (if fails, run specific tasks below)
mix quality.memory_safety      # Fix String.to_atom violations
mix quality.unsafe_map_access  # Fix map access patterns
mix compile --warnings-as-errors --force  # Ensure zero warnings
```

🔄 **Execute Workflow**: [Y/n/customize] | **Dry Run**: [d] | **Individual Task**: [1-6]
```

### Category-Based Discovery
```bash
/task-finder --category=deploy
```

**Deployment Tasks**:
```markdown
# 🚀 Deployment Tasks (12 found)

## Production Deployment
1. **mix deploy** - One-command deployment orchestration
2. **mix deploy.production** - Production deployment with health monitoring
3. **mix deploy.staging** - Staging environment deployment

## Database Deployment
4. **mix ecto.migrate** - Run database migrations
5. **mix ecto.rollback** - Rollback database changes

## Service-Specific Deployment
6. **mix deploy.meilisearch** - Deploy Meilisearch configuration
7. **mix phx.server** - Start Phoenix development server

## Build & Release
8. **mix release** - Create production release
9. **mix assets.deploy** - Deploy static assets

## Health & Monitoring
10. **mix health** - System health monitoring
11. **mix monitoring.deploy** - Deploy monitoring configuration
```

### App-Specific Discovery
```bash
/task-finder --app=prismatic_web
```

**Web App Tasks**:
```markdown
# 🌐 Prismatic Web Tasks (15 found)

## LiveView Development
1. **mix phx.gen.live** - Generate LiveView components
2. **mix phx.routes** - List all Phoenix routes
3. **mix phx.server** - Start development server

## Asset Management
4. **mix assets.build** - Build static assets
5. **mix assets.watch** - Watch and rebuild assets

## Testing
6. **mix test --only liveview** - Run LiveView-specific tests
7. **mix test.e2e** - End-to-end testing
```

## Task Intelligence Features

### Usage Pattern Analysis
```bash
/task-finder analytics --timeframe=30-days
```

**Task Usage Analytics**:
```markdown
# 📊 Mix Task Usage Analytics (Last 30 Days)

## Most Frequent Tasks
1. **mix quality.gates** - 156 executions (5.2/day)
2. **mix test** - 134 executions (4.5/day)
3. **mix compile** - 89 executions (3.0/day)
4. **mix credo** - 67 executions (2.2/day)
5. **mix phx.server** - 45 executions (1.5/day)

## Success Rates
- **mix quality.gates**: 87% pass rate (20 failures = quality violations)
- **mix test**: 94% pass rate (8 failures = test regressions)
- **mix compile**: 91% pass rate (8 failures = syntax/warning issues)

## Performance Trends
- **Average quality.gates runtime**: 52s (improving -8s vs last month)
- **Test suite runtime**: 2m 34s (stable)
- **Compilation time**: 28s (improving -4s vs last month)
```

### Task Dependency Analysis
```bash
/task-finder dependencies --task=quality.gates
```

**Dependency Graph**:
```markdown
# 🔗 Task Dependencies: mix quality.gates

## Prerequisites (must run first)
1. **mix compile** - Required for code analysis
2. **mix deps.compile** - Required for dependency analysis

## Internal Dependencies (called automatically)
- mix quality.memory_safety
- mix quality.timing_patterns
- mix quality.guard_functions
- mix quality.todo_management
- mix quality.regression_prevention
- mix credo --strict
- mix dialyzer

## Typical Follow-Up Tasks (if failures)
- **mix quality.memory_safety --fix** (for memory violations)
- **mix quality.unsafe_map_access --fix** (for map access violations)
- **mix test** (after fixes applied)
```

### Smart Task Recommendations
```bash
/task-finder recommend --context=after-code-change
```

**Context-Aware Recommendations**:
```markdown
# 💡 Recommended Tasks (Context: After Code Change)

## Files Changed Detection
- **Modified**: 3 .ex files in apps/prismatic_web/
- **Modified**: 2 test files
- **Added**: 1 new LiveView component

## Recommended Task Sequence
1. **mix compile --warnings-as-errors** ⚡ (15s) - Verify syntax
2. **mix test apps/prismatic_web/** ⚡ (45s) - Run affected tests
3. **mix quality.gates --brief** 🔍 (30s) - Quick quality check
4. **mix credo apps/prismatic_web/** 📋 (20s) - Style validation

**Estimated Total**: 1m 50s | **Confidence**: 94% success rate

🔄 **Execute Sequence**: [Y] | **Customize**: [c] | **Individual**: [1-4]
```

## Interactive Execution Interface

### Safe Execution Mode
```bash
/task-finder execute --task=quality.gates --mode=safe
```

**Safety Checks**:
1. **Pre-execution validation**: Verify task exists and parameters are valid
2. **Dependency check**: Ensure prerequisites are met
3. **Impact analysis**: Predict potential side effects
4. **Rollback preparation**: Prepare recovery if task fails
5. **Progress monitoring**: Real-time execution feedback

### Dry Run Analysis
```bash
/task-finder dry-run --task=ecto.migrate
```

**Dry Run Output**:
```markdown
# 🧪 Dry Run Analysis: mix ecto.migrate

## What Would Happen
- **Database**: 3 pending migrations would be applied
- **Schema Changes**: 2 new tables, 1 column addition
- **Data Impact**: No data loss expected (additive changes only)
- **Runtime Estimate**: 15-30 seconds
- **Rollback Available**: Yes (mix ecto.rollback --step=3)

## Safety Assessment
- ✅ **Migration Safety**: All migrations are forward-compatible
- ✅ **Data Integrity**: No destructive operations detected
- ✅ **Performance**: No heavy operations (indexes created in background)
- ⚠️  **Warning**: Production deployment will require downtime for migration

## Execution Impact
- **Services Affected**: Database connection pool (brief interruption)
- **Dependencies**: No other tasks blocked by this migration
- **Monitoring**: Migration progress will be logged

🔄 **Proceed with Actual Execution**: [Y/n]
```

### Batch Execution
```bash
/task-finder batch --tasks="compile,test,quality.gates" --mode=sequential
```

**Batch Execution Control**:
```markdown
# 🔄 Batch Task Execution (Sequential Mode)

## Execution Plan
1. **mix compile** (est. 25s)
2. **mix test** (est. 2m 30s) - Only if compile succeeds
3. **mix quality.gates** (est. 45s) - Only if tests pass

## Progress Tracking
[1/3] ✅ mix compile - Completed (22s) - 0 warnings
[2/3] 🔄 mix test - Running... (1m 15s elapsed)
        ├─ Unit tests: ✅ 1,247 passed
        ├─ Integration: 🔄 Running (23/45 tests)
        └─ E2E: ⏳ Queued
[3/3] ⏳ mix quality.gates - Waiting for test completion

## Options During Execution
- **Interrupt**: [Ctrl+C] (safe interruption at task boundaries)
- **Skip Failed**: [s] (continue to next task even if current fails)
- **Abort Batch**: [a] (stop entire batch execution)
```

## Advanced Task Management

### Custom Task Categories
```bash
/task-finder create-category --name=promo-site --pattern="*promo*"
```

**Custom Categories**:
- **promo-site**: Tasks related to promotional site management
- **osint**: OSINT and intelligence gathering tasks
- **security**: Security and compliance tasks
- **performance**: Performance analysis and optimization

### Task Bookmarking
```bash
/task-finder bookmark --task=quality.gates --alias=qc
```

**Personal Shortcuts**:
- `qc` → `mix quality.gates`
- `deploy-stage` → `mix deploy.staging --env=staging`
- `full-test` → `mix test --cover --parallel`

### Task Performance Monitoring
```bash
/task-finder monitor --task=quality.gates --alert-threshold=60s
```

**Performance Monitoring**:
- Track execution times over time
- Alert when tasks exceed performance thresholds
- Identify performance regressions
- Suggest optimization opportunities

## Integration with Platform Systems

### AIAD Agent Coordination
**Smart Agent Assignment**:
- Quality tasks → quality-guardian-supreme
- Testing tasks → test-coverage-specialist
- Deployment tasks → deployment-coordinator
- Performance tasks → performance-analyst

### GitLab Integration
**Automatic Issue Updates**:
- Task execution results posted to active GitLab issues
- Performance metrics tracked in issue comments
- Failed task results trigger investigation workflows

### Quality DNA Integration
**Quality Score Impact Tracking**:
- Predict quality score impact before task execution
- Track actual quality score changes after tasks
- Correlate task success with quality improvements

## Error Handling & Recovery

### Failed Task Analysis
```bash
/task-finder diagnose --task=quality.gates --failure-id=last
```

**Failure Diagnosis**:
```markdown
# 🔍 Task Failure Diagnosis: mix quality.gates

## Failure Details
- **Exit Code**: 1 (quality gate failure)
- **Runtime**: 47s (within normal range)
- **Failure Point**: Dialyzer analysis (7/13 checks)

## Root Cause Analysis
- **Primary Issue**: 3 Dialyzer warnings in apps/prismatic_web/
- **Secondary Issue**: 1 unsafe map access in apps/prismatic_core/

## Recommended Fix Sequence
1. **mix dialyzer --fix** - Auto-fix Dialyzer warnings (est. 2 min)
2. **mix quality.unsafe_map_access --fix** - Fix map access (est. 1 min)
3. **mix quality.gates** - Retry quality check (est. 45s)

🔄 **Execute Fix Sequence**: [Y] | **Manual Fix**: [m] | **Investigate**: [i]
```

### Task Recovery
```bash
/task-finder recover --session=interrupted --task=ecto.migrate
```

**Recovery Process**:
- Detect interrupted database migrations
- Analyze migration state and lock status
- Provide safe recovery options
- Execute recovery with full rollback capability

## Tips for Maximum Efficiency

1. **Use Semantic Search**: Search by what you want to accomplish, not exact task names
2. **Leverage Categories**: Use `--category` for focused task discovery
3. **Try Dry Runs**: Always dry-run destructive operations first
4. **Monitor Performance**: Set up alerts for slow-running critical tasks
5. **Batch Related Tasks**: Group related tasks for efficient execution
6. **Bookmark Common Tasks**: Create shortcuts for frequently used task combinations

**Task-Finder Status**: ✅ Active (NEW - Critical Priority)
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: Mix Task System, AIAD Agents, GitLab API, Quality DNA

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
