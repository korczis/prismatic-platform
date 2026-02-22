# OSINT MVP Smoke Test - Quick Usage Guide

## Overview

The `mix osint.mvp_smoke` task provides comprehensive E2E validation of the complete OSINT investigation pipeline, testing all M4.1-M4.3 milestone components with performance benchmarking.

---

## Quick Start

### Basic Usage

```bash
# Run complete E2E smoke test (recommended)
mix osint.mvp_smoke
```

**Expected**: All 7 steps complete, performance targets met, exit code 0

---

## Advanced Usage

### Custom Investigation Types

```bash
# Test email investigation (default)
mix osint.mvp_smoke --type email --identifier "test@example.com"

# Test domain investigation
mix osint.mvp_smoke --type domain --identifier "example.com"

# Test IP investigation
mix osint.mvp_smoke --type ip --identifier "8.8.8.8"

# Test phone investigation
mix osint.mvp_smoke --type phone --identifier "+1234567890"

# Test URL investigation
mix osint.mvp_smoke --type url --identifier "https://example.com/page"
```

### Performance Testing Mode

```bash
# Run with performance focus (generates detailed metrics)
mix osint.mvp_smoke --performance
```

---

## What Gets Tested

### Step 1: E2E Pipeline (M4.1)

**Validates**:
- Complete investigation workflow via `OSINT.Core.run_investigation/3`
- Investigation initialization and lifecycle
- OSINT collection phase
- Detection processing phase
- Investigation completion
- **Target**: <5s E2E duration

**Success**: Investigation completes with signals and artifacts

### Step 2: Load/Save/Patch API

**Validates**:
- SessionContext.load/1 (ETS cache performance)
- SessionContext.save/1 (PostgreSQL persistence)
- SessionContext.patch/2 (partial updates)

**Success**: All API operations complete <10ms (cached)

### Step 3: Signal Processing (M4.2)

**Validates**:
- Signal retrieval from investigation
- Signal aggregation (total, average, categories)
- Signal correlation analysis
- **Target**: <50ms per signal processing

**Success**: Signals processed and correlated successfully

### Step 4: Detection Integration

**Validates**:
- Detection Engine integration points
- Signal/artifact retrieval
- Investigation status querying

**Success**: All signals and artifacts accessible

### Step 5: Storage Integration (M4.3)

**Validates**:
- Results synthesis
- Fulltext indexing (Meilisearch) - async
- Graph storage (KuzuDB/mock) - async
- **Target**: Non-blocking async processing

**Success**: Storage tasks spawned, metadata confirmed

### Step 6: Investigation Export

**Validates**:
- Complete data export
- Export structure validation
- Export size verification

**Success**: Export contains all investigation data

### Step 7: Performance Targets

**Validates**:
- M4.1 E2E target (<5s)
- M4.2 Signal target (<50ms/signal)
- M4.3 Storage target (async)
- Overall target compliance

**Success**: All performance targets met

---

## Expected Output

### Success Output

```
╔════════════════════════════════════════════════════════════════════════════╗
║                 🎉 OSINT MVP E2E SMOKE TEST - SUCCESS                      ║
╚════════════════════════════════════════════════════════════════════════════╝

════════════════════════════════════════════════════════════════════════════
MILESTONE VALIDATION - M4.1, M4.2, M4.3
════════════════════════════════════════════════════════════════════════════

M4.1 - OSINT.Core Orchestrator
  ✅ E2E Investigation: 3524ms
  ✅ Signals Generated: 5
  ✅ Artifacts Collected: 8
  ✅ Performance Target: MET (<5000ms)

M4.2 - SignalProcessor Pipeline
  ✅ Signals Processed: 5
  ✅ Duration/Signal: 12ms
  ✅ Correlations Found: 3
  ✅ Performance Target: MET (<50ms)

M4.3 - Storage Integration (Async)
  ✅ Fulltext Indexed: true
  ✅ Graph Stored: true
  ✅ Async Processing: true
  ✅ Non-Blocking: Confirmed

════════════════════════════════════════════════════════════════════════════
PERFORMANCE SUMMARY
════════════════════════════════════════════════════════════════════════════

Overall Status: ✅ ALL TARGETS MET

╔════════════════════════════════════════════════════════════════════════════╗
║              ✅ OSINT MVP READY FOR PRODUCTION DEPLOYMENT                 ║
╚════════════════════════════════════════════════════════════════════════════╝
```

### Failure Output

```
╔════════════════════════════════════════════════════════════════════════════╗
║           ❌ OSINT MVP E2E SMOKE TEST - FAILED AT step1_e2e_pipeline     ║
╚════════════════════════════════════════════════════════════════════════════╝

Failure Reason: [error details]

Context: [investigation state]
```

---

## Exit Codes

- **0**: All tests passed, all targets met
- **1**: One or more tests failed

**CI/CD Integration**:
```bash
mix osint.mvp_smoke
if [ $? -ne 0 ]; then
  echo "Smoke test failed - deployment blocked"
  exit 1
fi
```

---

## Performance Targets

### M4.1: E2E Investigation

**Target**: <5s (5000ms)
**Measures**: Complete investigation from start to completion
**Impact**: User-facing investigation latency

**Good**: 2-4s
**Acceptable**: 4-5s
**Warning**: >5s (investigate performance issues)

### M4.2: Signal Processing

**Target**: <50ms per signal
**Measures**: Signal transformation, correlation, analysis
**Impact**: Detection phase performance

**Good**: 10-30ms
**Acceptable**: 30-50ms
**Warning**: >50ms (optimize signal processor)

### M4.3: Storage Integration

**Target**: Async, non-blocking
**Measures**: Fulltext + Graph indexing triggered asynchronously
**Impact**: E2E investigation not blocked by storage

**Good**: Async task spawned, <100ms overhead
**Acceptable**: Async task spawned, <500ms overhead
**Warning**: Blocking behavior (redesign required)

---

## Troubleshooting

### Common Issues

#### 1. E2E Investigation Timeout

**Symptom**: Step 1 takes >5s or times out

**Causes**:
- OSINT sources unavailable
- Network latency
- Database performance issues

**Fix**:
```bash
# Check OSINT source availability
curl -I https://haveibeenpwned.com/api/v3

# Check database performance
mix ecto.stats

# Reduce timeout (if needed)
# Edit mix task and adjust timeout parameter
```

#### 2. Signal Processing Slow

**Symptom**: Step 3 shows >50ms per signal

**Causes**:
- Complex signal correlation
- Large signal batches
- Database queries in signal processing

**Fix**:
```bash
# Check signal count
# Review SignalProcessor correlation algorithm
# Profile signal processing
```

#### 3. Storage Integration Fails

**Symptom**: Step 5 shows `fulltext_indexed: false` or `graph_stored: false`

**Causes**:
- Meilisearch not running
- KuzuDB adapter unavailable
- Network issues

**Fix**:
```bash
# Check Meilisearch status
curl http://localhost:7700/health

# Check logs for storage errors
tail -f log/development.log | grep OSINT.Fulltext
tail -f log/development.log | grep OSINT.Graph
```

#### 4. Task Doesn't Start

**Symptom**: `mix osint.mvp_smoke` fails to run

**Causes**:
- Application dependencies not started
- Database migration pending

**Fix**:
```bash
# Ensure dependencies installed
mix deps.get

# Run migrations
mix ecto.migrate

# Start application
mix app.start
```

---

## CI/CD Integration

### GitHub Actions

```yaml
name: OSINT MVP Smoke Test

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  smoke-test:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3

      - name: Setup Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.19'
          otp-version: '27'

      - name: Install dependencies
        run: |
          mix deps.get
          mix compile

      - name: Run smoke test
        run: mix osint.mvp_smoke

      - name: Check exit code
        if: failure()
        run: |
          echo "Smoke test failed - MVP not ready"
          exit 1
```

### GitLab CI

```yaml
smoke-test:
  stage: test
  script:
    - mix deps.get
    - mix compile
    - mix osint.mvp_smoke
  only:
    - main
    - develop
  allow_failure: false
```

---

## Development Workflow

### Pre-Deployment Checklist

1. ✅ Run smoke test locally
2. ✅ Verify all 7 steps pass
3. ✅ Check performance targets met
4. ✅ Review smoke test output for warnings
5. ✅ Confirm exit code 0
6. ✅ Deploy to staging
7. ✅ Run smoke test on staging
8. ✅ Deploy to production

### Post-Deployment Validation

```bash
# Run smoke test on deployed environment
SSH_HOST=production.example.com

ssh $SSH_HOST "cd /app && mix osint.mvp_smoke"

# Check exit code
if [ $? -eq 0 ]; then
  echo "Production deployment validated ✅"
else
  echo "Production deployment failed validation ❌"
  # Trigger rollback
fi
```

---

## Additional Resources

- **M4.1 Documentation**: `apps/prismatic/lib/prismatic/osint/core.ex`
- **M4.2 Documentation**: `apps/prismatic/lib/prismatic/osint/signal_processor.ex`
- **M4.3 Documentation**: `apps/prismatic/lib/prismatic/osint/fulltext.ex`, `apps/prismatic/lib/prismatic/osint/graph.ex`
- **SessionContext API**: `apps/prismatic/lib/prismatic/session_context.ex`
- **Mission Report**: `.claude/reports/2025-11-19-m4.4-e2e-smoke-test-complete.md`

---

**Last Updated**: 2025-11-19
**Version**: 1.0.0
**Author**: QA Testing Specialist (Elite QA Team)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
