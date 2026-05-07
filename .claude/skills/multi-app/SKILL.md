---
"name": "multi-app"
"description": "Cross-app coordination for umbrella operations - deploy, test, refactor, and sync across multiple apps"
"argument-hint": "[OPERATION] [--apps=app1,app2] [--pattern=\"*osint*\"] [--sync-mode=parallel|sequential]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write"
"version": "1.0.0"
"category": "umbrella-coordination"
"classification": "MULTI-APP ORCHESTRATION"
"operational-authority": "Cross-App Command Coordination"
"mission-type": "Umbrella Application Management"
"auto-routing": "INTELLIGENT APP DISCOVERY"
"output": "COORDINATED EXECUTION REPORT + CROSS-APP INSIGHTS"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "1-15 minutes (depends on operation)"
"success-metrics": "All selected apps complete operation successfully"
"quality-gates": "Cross-app dependency validation, consistency checks"
---

**Supreme Command Note**: MULTI-APP is designed for the unique challenges of managing 99+ umbrella applications in the Prismatic Platform. It provides intelligent app selection, dependency-aware execution, and coordinated operations across the entire ecosystem.

## Core Operations

### App Discovery & Selection
**Smart Pattern Matching**:
```bash
# OSINT-related apps
/multi-app status --pattern="*osint*"
# Result: prismatic_osint_core, prismatic_osint_business_financial, prismatic_osint_czech_legal, etc.

# Storage layer apps
/multi-app test --pattern="*storage*"
# Result: prismatic_storage_core, prismatic_storage_ets, prismatic_storage_kuzudb, etc.

# Web/API apps
/multi-app deploy --apps="prismatic_web,prismatic_api,prismatic_perimeter_web"
```

**Agent-Powered App Classification**:
- `app-discovery-specialist` - Intelligent app categorization
- `dependency-resolver` - Cross-app dependency analysis
- `umbrella-coordinator` - Multi-app execution orchestration

### Supported Operations

| Operation | Description | Example |
|-----------|-------------|---------|
| **status** | Health check across apps | `/multi-app status --pattern="*web*"` |
| **test** | Run tests with dependency ordering | `/multi-app test --apps="prismatic_core,prismatic_web"` |
| **deploy** | Coordinated deployment sequence | `/multi-app deploy --pattern="*api*" --sync-mode=sequential` |
| **refactor** | Cross-app refactoring operations | `/multi-app refactor "rename function" --apps="prismatic_web,prismatic_api"` |
| **sync** | Synchronize configurations/schemas | `/multi-app sync --operation=schemas --pattern="*storage*"` |
| **quality** | Multi-app quality check | `/multi-app quality --depth=full --apps="prismatic_web,prismatic_api"` |

## Usage Examples

### OSINT Platform Coordination
```bash
/multi-app deploy --pattern="*osint*" --sync-mode=sequential
```

**Agent Discovery**:
- Finds all OSINT-related apps: prismatic_osint_core, prismatic_osint_business_financial, prismatic_osint_czech_legal, prismatic_osint_eu_institutions, prismatic_osint_monitoring, prismatic_osint_network, prismatic_osint_social_media, prismatic_osint_sources
- Analyzes dependencies: osint_core → business_financial, czech_legal, etc.
- Executes deployment in dependency order

**Expected Output**:
```markdown
# 🎯 Multi-App Operation: Deploy OSINT Platform

## 📋 App Discovery Results
- **Pattern**: "*osint*"
- **Apps Found**: 8 apps
- **Execution Mode**: Sequential (dependency-aware)

## 🔄 Execution Plan
1. prismatic_osint_core (foundation - no dependencies)
2. prismatic_osint_sources (depends on core)
3. prismatic_osint_business_financial (depends on core, sources)
4. prismatic_osint_czech_legal (depends on core, sources)
5. prismatic_osint_eu_institutions (depends on core)
6. prismatic_osint_network (depends on core, sources)
7. prismatic_osint_social_media (depends on core, sources)
8. prismatic_osint_monitoring (depends on all above)

## ✅ Execution Results
- [1/8] prismatic_osint_core: ✅ Deployed (build: 45s, tests: 12s)
- [2/8] prismatic_osint_sources: ✅ Deployed (build: 32s, tests: 8s)
- [3/8] prismatic_osint_business_financial: ✅ Deployed (build: 28s, tests: 15s)
- [4/8] prismatic_osint_czech_legal: ✅ Deployed (build: 34s, tests: 11s)
- [5/8] prismatic_osint_eu_institutions: ✅ Deployed (build: 29s, tests: 9s)
- [6/8] prismatic_osint_network: ✅ Deployed (build: 31s, tests: 7s)
- [7/8] prismatic_osint_social_media: ✅ Deployed (build: 26s, tests: 13s)
- [8/8] prismatic_osint_monitoring: ✅ Deployed (build: 22s, tests: 6s)

## 📊 Summary
- **Total Time**: 8m 32s
- **Success Rate**: 100% (8/8)
- **Critical Path**: osint_core → monitoring (longest dependency chain)
- **Performance**: All apps deployed within SLA (<10 minutes)
```

### Storage Layer Testing
```bash
/multi-app test --pattern="*storage*" --sync-mode=parallel
```

**Agent Discovery**:
- Finds storage apps: prismatic_storage_core, prismatic_storage_ets, prismatic_storage_ecto, prismatic_storage_kuzudb, prismatic_storage_meilisearch, prismatic_storage_redis
- Runs contract compliance tests across all storage adapters
- Validates storage trait implementation consistency

### Cross-App Refactoring
```bash
/multi-app refactor "Update authentication pattern from JWT to OAuth2" --apps="prismatic_web,prismatic_api,prismatic_perimeter_web"
```

**Agent Coordination**:
- `refactoring-specialist` - Safe code transformation
- `auth-security-specialist` - Authentication pattern expertise
- `cross-app-consistency-guardian` - Inter-app interface validation

## Interactive App Selection

```bash
/multi-app status
```

**Interactive Discovery**:
```
🎯 Multi-App Operation: Status Check

📋 App Categories Discovered:
[1] Web Applications (3 apps)
    - prismatic_web, prismatic_perimeter_web, app_ai_drift_web

[2] API Applications (2 apps)
    - prismatic_api, prismatic_hawkeye

[3] OSINT Intelligence (8 apps)
    - prismatic_osint_core, prismatic_osint_business_financial, ...

[4] Storage & Database (7 apps)
    - prismatic_storage_core, prismatic_storage_ets, ...

[5] AI & Machine Learning (9 apps)
    - app_ai_drift, app_ai_safety, app_ai_transparency, ...

🔄 Your Selection:
[1-5] Category number | [A] All apps | [C] Custom pattern | [S] Specific apps
Pattern: ________________
```

## Dependency Management

### Automatic Dependency Resolution
```bash
# When you select prismatic_web, automatically includes:
- prismatic_core (required dependency)
- prismatic_auth (authentication dependency)
- prismatic_storage_core (data access dependency)
```

### Dependency Visualization
```
prismatic_web
├── prismatic_core ✅
├── prismatic_auth ✅
├── prismatic_storage_core ✅
│   ├── prismatic_storage_ets ✅
│   └── prismatic_storage_ecto ✅
└── prismatic_telemetry ✅

Execution Order: core → auth → storage_core → storage_* → telemetry → web
```

## Advanced Features

### Cross-App Quality Synchronization
```bash
/multi-app sync --operation=quality-standards --pattern="*web*"
```
**Result**: Synchronizes quality DNA, coding standards, and test patterns across all web applications

### Schema Migration Coordination
```bash
/multi-app sync --operation=schema-migration --pattern="*storage*"
```
**Result**: Coordinates database schema changes across all storage adapters

### Configuration Propagation
```bash
/multi-app sync --operation=config-update --apps="prismatic_web,prismatic_api" --config="auth_timeout=300"
```
**Result**: Updates configuration across specified apps with validation

## Performance Optimization

### Parallel Execution Engine
- **Independent Apps**: Execute in parallel (faster)
- **Dependent Apps**: Execute in dependency order (safer)
- **Mixed Operations**: Hybrid parallel/sequential execution

### Resource Management
- **Memory Limits**: Automatic memory allocation per app
- **CPU Throttling**: Prevent system overload during parallel operations
- **Timeout Management**: Per-app timeout with graceful degradation

## Error Handling & Recovery

### Failure Modes
```bash
# Partial failure recovery
/multi-app test --pattern="*osint*" --recovery-mode=continue
# Result: Continues testing remaining apps even if one fails

# Strict failure handling
/multi-app deploy --apps="critical-apps" --recovery-mode=abort
# Result: Aborts entire operation if any app fails
```

### Rollback Capability
```bash
# Automatic rollback on deployment failure
/multi-app deploy --apps="production-apps" --rollback-on-failure
# Result: Automatic rollback to previous version if deployment fails
```

## Integration with Platform Systems

### GitLab Integration
- Automatic issue creation for multi-app operations
- Cross-app merge request coordination
- Multi-repository deployment tracking

### Quality DNA Integration
- Cross-app quality trend analysis
- Umbrella-wide quality score calculation
- Quality regression detection across apps

### AIAD Agent Coordination
- Automatic agent assignment based on app types
- Cross-domain expertise routing
- Multi-agent collaboration for complex operations

## Tips for Maximum Efficiency

1. **Use Patterns**: `--pattern="*osint*"` is faster than listing all OSINT apps
2. **Leverage Dependencies**: Let automatic resolution handle complex dependency chains
3. **Parallel When Possible**: Use `--sync-mode=parallel` for independent operations
4. **Monitor Resources**: Watch system load during parallel operations
5. **Use Interactive Mode**: For learning app relationships and dependencies

**Multi-App Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: Umbrella Architecture, Dependency Resolver, AIAD Agents, GitLab CI/CD

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
