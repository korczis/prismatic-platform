# WOS Multi-Agent Coordination Framework

## Deployment Protocol

### 1. Session Isolation Requirements

Every AI agent session (Claude/Codex/ChatGPT/human/autoheal) MUST:

- **Create dedicated worktree**: `just wt-new <agent> <task>`
- **Declare scope**: `just wt-claim <paths>`
- **Use isolated env**: `source scripts/worktree-env.sh`
- **Validate before merge**: `just wt-doctor && just wt-test fast`

### 2. Coordination Matrix

| Agent Type | Worktree Prefix | Branch Pattern | Build Isolation |
|------------|----------------|----------------|-----------------|
| claude | claude-* | wt/claude/* | ✅ Required |
| codex | codex-* | wt/codex/* | ✅ Required |
| chatgpt | chatgpt-* | wt/chatgpt/* | ✅ Required |
| human | human-* | wt/human/* | ✅ Required |
| autoheal | autoheal-* | wt/autoheal/* | ✅ Required |

### 3. Conflict Resolution Protocol

#### Path Overlap Detection
```bash
just wt-open-conflicts  # Check before starting work
```

#### Resolution Strategies
1. **Sequential**: Wait for path release (`just wt-unclaim <paths>`)
2. **Partition**: Split work into non-overlapping segments
3. **Coordination**: Use shared coordination channel

#### Emergency Override
```bash
PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1  # Main root only for P0 emergencies
```

### 4. Build Isolation Framework

#### Per-Worktree Environment Variables
```bash
export MIX_BUILD_PATH="$HOME/.cache/mix_build/$(basename $PWD)"
export PHX_PORT="4$RANDOM"
export WORKTREE_LOCK_ID="$(basename $PWD)"
```

#### Shared Resource Prevention
- ✅ No shared `_build/` usage
- ✅ No shared `deps/` locks
- ✅ No shared Phoenix ports
- ✅ No shared database connections (dev env)

### 5. Monitoring & Health Checks

#### Automated Monitoring
```bash
# Hourly cron
0 * * * * /path/to/scripts/wos-monitoring.sh --auto-fix

# Pre-session check
just wt-doctor --strict
```

#### Health Metrics Targets
- Registry accuracy: >95%
- Build isolation: >95%  
- Session conflicts: 0

### 6. Cleanup & Maintenance

#### Automatic Cleanup Triggers
- Merged worktrees: Immediate cleanup
- Abandoned worktrees: 14+ days stale
- Missing paths: Registry cleanup

#### Manual Maintenance Commands
```bash
just wt-clean --force           # Registry cleanup
just wt-repair-metadata         # Metadata integrity
./scripts/wos-monitoring.sh     # Health assessment
```

### 7. Integration Guidelines

#### GitLab MR Workflow
1. Create worktree for MR branch
2. Claim affected paths
3. Work in isolation
4. Validate before merge
5. Cleanup post-merge

#### CI/CD Pipeline Integration
- Pre-commit: Validate WOS compliance
- Post-merge: Trigger cleanup
- Health monitoring: Continuous validation

## Current Deployment Status

### Active Framework
- ✅ **12 compliant worktrees**
- ✅ **Zero registry violations**
- ✅ **100% build isolation**
- ✅ **Zero path conflicts**
- ✅ **Monitoring framework deployed**

### Performance Metrics
- Registry efficiency: 100% (12/12 valid)
- Build artifacts isolation: 100% (0 shared beam files)
- Session conflict prevention: 100% (0 overlaps)
- Cleanup automation: 100% functional

## Operating Procedures

### New Session Startup
```bash
# 1. Health check
just wt-doctor --strict

# 2. Create isolated workspace
just wt-new claude my-task-$(date +%Y%m%d)

# 3. Change to worktree
cd ../prismatic-worktrees/claude-my-task-*

# 4. Load isolated environment
source scripts/worktree-env.sh

# 5. Claim paths (prevent conflicts)
just wt-claim apps/my_app lib/specific_module

# 6. Begin work (fully isolated)
mix deps.get && mix compile
```

### Session Termination
```bash
# 1. Pre-merge validation
just wt-test fast && just wt-doctor

# 2. Merge to target
just wt-merge $(just wt-current) main

# 3. Automatic cleanup triggers
# (Registry maintenance runs automatically)
```

### Emergency Procedures
```bash
# Critical registry corruption
WT_ASSUME_YES=1 just wt-clean --force

# Build isolation failure  
find _build -name "*.beam" -delete

# Metadata corruption
just wt-repair-metadata --dry-run
```

## Compliance Enforcement

- **Mandatory**: All non-trivial work uses worktree isolation
- **Blocked**: Main root work (except 4 narrow exceptions)
- **Monitored**: Continuous health validation
- **Automated**: Self-healing cleanup processes

**Framework Status: ✅ FULLY OPERATIONAL**