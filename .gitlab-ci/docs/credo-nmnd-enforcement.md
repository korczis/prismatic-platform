# Unified Credo+NMND Enforcement - CI/CD Integration

## Overview

The Unified Credo+NMND Enforcement system provides comprehensive code quality analysis with specialized NO MERCY, NO DOUBTS (NMND) violation detection for CI/CD pipelines.

## Architecture

```
GitLab CI Pipeline
├── credo:nmnd:enforcement (blocking)
├── credo:nmnd:analysis (scheduled)
└── quality:unified (includes NMND)
```

## Components

### 1. Enforcement Script
- **Location**: `.gitlab-ci/scripts/credo-nmnd-enforcement.sh`
- **Modes**: `analysis`, `enforce`, `strict`
- **Timeout Protection**: 120s for full analysis, 60s for NMND-only
- **Output**: JSON artifacts, environment variables, evidence files

### 2. CI/CD Jobs

#### credo:nmnd:enforcement
- **Stage**: quality
- **Trigger**: MR events, main branch commits
- **Mode**: enforce (blocking on violations)
- **Timeout**: 10 minutes
- **Artifacts**: JSON results, metrics, evidence

#### credo:nmnd:analysis
- **Stage**: quality
- **Trigger**: scheduled pipelines
- **Mode**: analysis (non-blocking)
- **Timeout**: 15 minutes
- **Purpose**: Metrics collection and trending

### 3. Integration Points

#### Git Hooks (Phase 12)
```bash
# Pre-commit hook integration
mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming --strict --format=oneline
```

#### Quality Pipeline Integration
```bash
# Integrated into quality-unified.sh
.gitlab-ci/scripts/credo-nmnd-enforcement.sh enforce  # CI/Prepush mode
.gitlab-ci/scripts/credo-nmnd-enforcement.sh strict   # Release mode
```

## NMND Check Categories

### 1. Non-Determinism Prevention
- **EnumRandomInProduction**: Detects `Enum.random/1` calls
- **RandInProduction**: Detects `:rand.uniform/1` and similar calls
- **Fix**: Use hash-based deterministic selection or seeded generators

### 2. Production Debug Detection
- **IoPutsInProduction**: Detects `IO.puts/1` debug statements
- **Fix**: Remove debug prints from production code

### 3. Code Quality Standards
- **ModuleNaming**: Enforces domain-specific module naming
- **Fix**: Rename modules using business domain terminology

## Artifacts Generated

### 1. JSON Results
```
.aiad/credo/
├── credo_full_results.json     # Complete Credo analysis (13MB)
├── credo_nmnd_results.json     # NMND-specific violations (2.8MB)
└── nmnd_enforcement_evidence.json # Enforcement audit trail
```

### 2. Environment Variables
```bash
CREDO_TOTAL_VIOLATIONS=28106      # All Credo violations
CREDO_NMND_VIOLATIONS=5557        # NMND-specific violations
CREDO_ENUM_RANDOM_COUNT=910       # Enum.random violations
CREDO_RAND_COUNT=3480             # :rand violations
CREDO_IO_PUTS_COUNT=1013          # IO.puts violations
CREDO_MODULE_NAMING_COUNT=154     # Module naming violations
CREDO_EXIT_CODE=31                # Credo process exit code
CREDO_TIMESTAMP=2026-03-02T09:30:43Z
```

### 3. Evidence Files
```json
{
  "version": "1.0.0",
  "enforcement": "unified_credo_nmnd",
  "pipeline_id": "12345",
  "commit_sha": "abc123",
  "timestamp": "2026-03-02T09:30:43Z",
  "duration_seconds": 98,
  "status": "FAILED|PASSED",
  "nmnd": {
    "total_violations": 5557,
    "breakdown": {
      "enum_random": 910,
      "rand_calls": 3480,
      "io_puts": 1013,
      "module_naming": 154
    }
  }
}
```

## Usage

### Manual Execution
```bash
# Analysis mode (always succeeds, collects metrics)
.gitlab-ci/scripts/credo-nmnd-enforcement.sh analysis /path/to/output

# Enforcement mode (fails on NMND violations)
.gitlab-ci/scripts/credo-nmnd-enforcement.sh enforce /path/to/output

# Strict mode (release quality)
.gitlab-ci/scripts/credo-nmnd-enforcement.sh strict /path/to/output
```

### Local Development
```bash
# Quick NMND check (used in git hooks)
mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming --strict

# Full analysis with JSON output
NO_COLOR=1 mix credo --strict --format json > credo_results.json
```

## Performance Characteristics

| Mode | Duration | Violations Detected | Memory Usage |
|------|----------|-------------------|--------------|
| NMND-only | ~30s | 5,557 NMND | ~500MB |
| Full Analysis | ~98s | 28,106 Total | ~1GB |
| Git Hook | ~15s | NMND Staged Files | ~200MB |

## Enforcement Levels

### 1. Pre-commit (Phase 12)
- **Speed**: 15s timeout
- **Scope**: Staged files only
- **Action**: Warning on timeout, block on violations

### 2. CI/Prepush
- **Speed**: 10min timeout
- **Scope**: Full codebase
- **Action**: Block pipeline on NMND violations

### 3. Release
- **Speed**: 15min timeout
- **Scope**: Full codebase + documentation
- **Action**: Strict enforcement, comprehensive evidence

## Error Handling

### Timeout Protection
- Full analysis: 120s timeout → fallback to NMND-only
- NMND-only: 60s timeout → generate error artifact
- Git hooks: 15s timeout → warning + manual check

### JSON Validation
- Validates JSON output with `jq`
- ANSI color stripping with `NO_COLOR=1`
- Fallback error objects for failed parsing

### Circuit Breaker
- Analysis mode: Always succeeds for metrics collection
- Enforce mode: Fails immediately on NMND violations
- Evidence generation: Always completes for audit trail

## Integration Checklist

- [x] Script: `.gitlab-ci/scripts/credo-nmnd-enforcement.sh`
- [x] CI Jobs: `credo:nmnd:enforcement`, `credo:nmnd:analysis`
- [x] Quality Integration: Updated `quality-unified.sh`
- [x] Git Hook Integration: Phase 12 pre-commit
- [x] Artifact Collection: JSON, env vars, evidence
- [x] Environment Variables: GitLab CI metrics export
- [x] Timeout Protection: Multiple fallback strategies
- [x] Documentation: This file

## Monitoring and Metrics

### GitLab CI Variables
- `CREDO_NMND_VIOLATIONS`: Trend violation counts
- `CREDO_TOTAL_VIOLATIONS`: Overall code quality metric
- `CREDO_EXIT_CODE`: Build failure correlation

### Scheduled Analysis
- Daily comprehensive scans via `credo:nmnd:analysis`
- 30-day artifact retention for trend analysis
- JSON output for external metric systems

## Future Enhancements

1. **JUnit XML Output**: When Credo adds XML support
2. **Violation Trend Analysis**: Historical violation tracking
3. **Custom Check Integration**: Platform-specific NMND checks
4. **Performance Optimization**: Parallel file analysis
5. **IDE Integration**: Real-time NMND violation highlighting

---

**Authority**: ARCHER SUPREME + NO MERCY NO DOUBTS
**Version**: 1.0.0
**Last Updated**: 2026-03-02