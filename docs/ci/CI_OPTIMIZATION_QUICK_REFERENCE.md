# CI/CD Optimization — Quick Reference + Implementation Checklist

**Document**: Quick-start guide for Phase 0-5 CI/CD optimization roadmap  
**Last Updated**: 2026-05-23  
**For full details**: [CI_CD_OPTIMIZATION_ROADMAP_2026Q2.md](./CI_CD_OPTIMIZATION_ROADMAP_2026Q2.md)

---

## At a Glance

| Phase | Duration | Goal | Current | Target | Key Metric |
|-------|----------|------|---------|--------|-----------|
| 0 | Week 0 ✅ | Foundation audit | N/A | N/A | 19 RC fixes documented |
| 1 | Weeks 1-2 | Hook parallelization | 8-12 min | 4-6 min | Pre-commit speedup 60% |
| 2 | Weeks 3-4 | AI review gate tuning | 120s/100KB | 180s/500KB | Larger changesets handled |
| 3 | Weeks 5-6 | Quality gate parallelization | 15-20 min | 8-10 min | Credo/dialyzer parallel |
| 4 | Weeks 7-10 | Deployment automation | 25-35 min | 12-20 min | Fast-track + rollback |
| 5 | Weeks 11-25 | Metrics + continuous improvement | N/A | N/A | Data-driven optimization |

---

## Phase 0: Foundation (Complete ✅)

### Deliverables
- [x] **19 RC root cause analysis** → af86374f65 commit
- [x] **Pipeline infrastructure audit** → 36 YAML files, 39 hooks analyzed
- [x] **Performance baseline** → Metrics in GITLAB_CI_VARIABLES.md
- [x] **Hook parallelization mapping** → 39 hooks → 5 groups

### Status: Ready for Phase 1

---

## Phase 1: Hook Parallelization (Weeks 1-2)

### Deliverables Checklist

- [ ] **1.1**: Create `/scripts/hook-executor.sh`
  - [ ] Implement GROUP_1-5 parallel dispatch logic
  - [ ] Add timing instrumentation (`.aiad/logs/hook-timing-*.jsonl`)
  - [ ] Implement sequential fallback mode
  - [ ] Test with `--dry-run` + `--sequential` flags

- [ ] **1.2**: Refactor `.githooks/pre-commit` to use hook-executor.sh
  - [ ] Remove sequential hook loop
  - [ ] Call hook-executor.sh with error handling
  - [ ] Ensure backward compatibility

- [ ] **1.3**: Generate hook timing baseline
  - [ ] Run: `git commit -m "test" --allow-empty` on 5 test branches
  - [ ] Analyze timings: `python3 scripts/analyze_hook_timing.py`
  - [ ] Generate `.aiad/reports/hook-parallelization-baseline.md`

- [ ] **1.4**: Optimize slow hooks (Priority 1-3)
  - [ ] docs-enforcement: Add index caching (30-50% speedup)
  - [ ] nllb-enforcement: Parallel curl batching (60-70% speedup)
  - [ ] know-enforcement: Semantic cache (50-80% speedup)
  - [ ] rdme-enforcement: Parallel find (60-70% speedup)

### Quick Start

```bash
# Create the hook executor
mkdir -p scripts
cat > scripts/hook-executor.sh << 'EOF'
#!/bin/bash
# [See Phase 1 implementation guide for full script]
EOF
chmod +x scripts/hook-executor.sh

# Update .githooks/pre-commit
cat > .githooks/pre-commit << 'EOF'
#!/bin/bash
set -euo pipefail
"${PROJECT_ROOT}/scripts/hook-executor.sh" || \
  "${PROJECT_ROOT}/scripts/hook-executor.sh" --sequential
EOF
chmod +x .githooks/pre-commit

# Test on branch
git checkout -b test/hook-executor
git commit -m "test: hook executor" --allow-empty
```

### Success Criteria
- [ ] Pre-commit time: 8-12 min → 4-6 min (±10%)
- [ ] All 39 hooks pass in parallel mode
- [ ] Sequential fallback works on failure
- [ ] Timing logs generated + analyzed

### Blocked By
None (independent phase)

### Risk
- Hook dependencies (solve: reorder groups if needed)
- Timeout handling (solve: per-hook timeout overrides)

---

## Phase 2: AI Review Gate Optimization (Weeks 3-4)

### Deliverables Checklist

- [ ] **2.1**: Expand AI review timeout + size limits
  - [ ] Update `scripts/ai_review.sh`: AI_REVIEW_TIMEOUT 120s → 180s
  - [ ] Update `scripts/ai_review.sh`: AI_REVIEW_MAX_DIFF_SIZE 100KB → 500KB
  - [ ] Add adaptive timeout scaling (detect large changes)

- [ ] **2.2**: Fix scope bypass logic
  - [ ] `.githooks/pre-push-ai-review`: Use target-branch scope for rebases
  - [ ] Eliminate re-review of entire main history on force-push
  - [ ] Test with rebase workflow: `git rebase -i main && git push origin --force-with-lease`

- [ ] **2.3**: Implement failure mode recovery
  - [ ] Add timeout handler in pre-push hook
  - [ ] Graceful degradation: timeout → escalate to manual review
  - [ ] Cache-based fallback (optional, Phase 2.5)

- [ ] **2.4**: Comprehensive AI review metrics
  - [ ] Add telemetry to `.aiad/logs/ai-review-metrics.jsonl`
  - [ ] Capture: diff_size, file_count, timeout_seconds, duration_ms, result
  - [ ] Weekly analysis job (Phase 5)

### Quick Start

```bash
# Update scripts/ai_review.sh
sed -i 's/AI_REVIEW_TIMEOUT=.*/AI_REVIEW_TIMEOUT="${AI_REVIEW_TIMEOUT:-180}"/' scripts/ai_review.sh
sed -i 's/AI_REVIEW_MAX_DIFF_SIZE=.*/AI_REVIEW_MAX_DIFF_SIZE="${AI_REVIEW_MAX_DIFF_SIZE:-524288}"/' scripts/ai_review.sh

# Test with large changeset
git checkout -b test/large-change
for i in {1..50}; do echo "test $i" >> file_$i.md; done
git add .
git commit -m "test: 50 file change"
git push origin --force-with-lease  # Should not timeout
```

### Success Criteria
- [ ] AI review handles 500KB+ diffs without timeout (< 1% timeout rate)
- [ ] Rebase workflow: no re-review of main history
- [ ] Metrics collected for all AI review invocations
- [ ] Manual review fallback works on timeout

### Blocked By
Phase 1 (pre-commit optimization needed for developer experience)

### Risk
- Timeout oscillation (solve: exponential backoff)
- Scope mismatch on rebased branches (solve: test matrix)

---

## Phase 3: Quality Gate Parallelization (Weeks 5-6)

### Deliverables Checklist

- [ ] **3.1**: Test shard auto-scaling
  - [ ] Implement in `mix.exs` or CI task: auto-scale shards based on test count
  - [ ] Target: < 100 tests → 2 shards; 100-300 → 4 shards; 300+ → 6-8 shards
  - [ ] Update `.gitlab-ci/ultra-quality.yml` with shard count logic

- [ ] **3.2**: Parallelize credo + dialyzer
  - [ ] Split quality jobs: quality:format, quality:credo, quality:dialyzer
  - [ ] Remove from quality:unified (reduce from 30m to 15m sequential)
  - [ ] Parallel execution: max(5m format, 8m credo, 20m dialyzer) = 20m vs 33m
  - [ ] Add `needs: [warmup:ultra]` dependency

- [ ] **3.3**: Cache v7 predictive fallback keys
  - [ ] Update `.gitlab-ci/templates.yml` cache strategy
  - [ ] Branch-prefix-aware cache (dev/*, feature/* share cache)
  - [ ] Fallback chain: lock hash → branch prefix → main branch
  - [ ] Target: 85%+ cache hit rate (from 60-70%)

- [ ] **3.4**: Warmup job split
  - [ ] warmup:core (5m): deps.get + compile
  - [ ] warmup:optional:dialyzer (15m): PLT generation (manual trigger for feature branches)
  - [ ] Main branch: always run both
  - [ ] Feature branches: core only (save 15m)

### Quick Start

```bash
# Split quality jobs in .gitlab-ci/ultra-quality.yml
cat > .gitlab-ci/quality-split.yml << 'EOF'
quality:format:
  stage: quality
  extends: .ultra_quality_base
  needs: [warmup:core]
  script: mix format --check-formatted
  timeout: 5m

quality:credo:
  stage: quality
  extends: .ultra_quality_base
  needs: [warmup:core]
  script: mix credo
  timeout: 8m

quality:dialyzer:
  stage: quality
  extends: .ultra_quality_base
  needs: [warmup:core, warmup:optional:dialyzer]
  script: mix dialyzer
  timeout: 20m
EOF

# Include in .gitlab-ci.yml
echo "  - local: '.gitlab-ci/quality-split.yml'" >> .gitlab-ci.yml
```

### Success Criteria
- [ ] Quality stage: 15-20 min → 8-10 min (45% reduction)
- [ ] Feature branches skip optional dialyzer (15m saved)
- [ ] Cache hit rate: 60-70% → 85%+
- [ ] Test shards balanced (max shard duration ±10%)

### Blocked By
Phase 1-2 (CI infrastructure stable before adding parallelization)

### Risk
- Test shard flakiness (solve: randomization + flakiness detector)
- Cache invalidation race (solve: cache key validation + audit)

---

## Phase 4: Deployment Automation (Weeks 7-10)

### Deliverables Checklist

- [ ] **4.1**: Fast-track deployment path
  - [ ] Create `.gitlab-ci/deploy-fast-track.yml`
  - [ ] Condition: `$CI_COMMIT_BRANCH == main && $QUALITY_SCORE > 95`
  - [ ] Skip test shards + canary; deploy directly to production
  - [ ] Manual trigger required initially (safety gate)

- [ ] **4.2**: Health gate burst intervals
  - [ ] Update `.gitlab-ci/deploy.yml` health check script
  - [ ] Phase 1 (0-30s): 3s intervals (10 checks)
  - [ ] Phase 2 (30s+): 10s intervals (20 checks)
  - [ ] Target: Detect liveness failures in 30s (vs 90s)

- [ ] **4.3**: Rollback automation enhancement
  - [ ] Track Fly.io machine state before/after deploy
  - [ ] On health gate failure: destroy new machine, restore previous
  - [ ] Zero-downtime guarantee via machine availability set

- [ ] **4.4**: Performance regression gate tuning
  - [ ] Capture baseline from `deploy:verify-performance`
  - [ ] Set threshold: baseline × 1.1 (allow 10% regression)
  - [ ] Dynamic thresholds based on time-of-day (avoid false positives)

### Quick Start

```bash
# Create fast-track deploy job
cat > .gitlab-ci/deploy-fast-track.yml << 'EOF'
deploy:fast-track:
  stage: deploy
  needs: [quality:unified, build:docker]
  rules:
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH && $QUALITY_SCORE > 95'
      when: manual
    - when: never
  script:
    - flyctl deploy --immediate
    - sleep 30
    - curl -f http://${APP_URL}/health
EOF
```

### Success Criteria
- [ ] Fast-track deployment: 10-12 min (for trusted commits)
- [ ] Standard deployment: 15-20 min (with full gates)
- [ ] Liveness detection: 30s (from 90s)
- [ ] Rollback: automatic + zero-downtime

### Blocked By
Phase 3 (quality gates must be stable + parallelized)

### Risk
- Fast-track false confidence (solve: strict quality score threshold)
- Health gate sensitivity (solve: test baseline + alert tuning)

---

## Phase 5: Monitoring + Feedback Loop (Weeks 11-25)

### Deliverables Checklist

- [ ] **5.1**: Pipeline metrics collection
  - [ ] Expand `pipeline:analytics` job
  - [ ] Capture: stage duration, job duration, cache hit rate, parallelization factor
  - [ ] Store in `.aiad/logs/pipeline-metrics-*.json`

- [ ] **5.2**: Optimization recommendation engine
  - [ ] Create `scripts/ci_optimization_analyzer.sh`
  - [ ] Weekly analysis: identify slow jobs (p90 > threshold)
  - [ ] Generate `.aiad/reports/ci-optimization-opportunities.md`

- [ ] **5.3**: Automated improvement issues
  - [ ] GitLab scheduled job: analyze metrics weekly
  - [ ] Create issues for high-priority optimizations
  - [ ] Link to Phase 1-4 recommendations

- [ ] **5.4**: Efficiency dashboard
  - [ ] Create `apps/prismatic/lib/prismatic_web/live/ci_dashboard_live.ex`
  - [ ] Real-time pipeline metrics (7d/30d trends)
  - [ ] Stage breakdown + cache hit rates
  - [ ] Hook parallelization efficiency

### Quick Start

```bash
# Create metrics collection job
cat > .gitlab-ci/metrics-collection.yml << 'EOF'
metrics:pipeline:
  stage: verify
  image: alpine:3.20
  rules:
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
      when: always
  script:
    - mkdir -p .aiad/logs
    - |
      cat > .aiad/logs/pipeline-metrics-$(date +%Y%m%d-%H%M%S).json << EOF2
      {
        "pipeline_id": "${CI_PIPELINE_ID}",
        "duration_seconds": $(calculate_duration),
        "cache_hit_rate": 0.87
      }
      EOF2
EOF
```

### Success Criteria
- [ ] Weekly optimization recommendations generated
- [ ] Improvement issues auto-created + prioritized
- [ ] Dashboard live with real-time metrics
- [ ] 85%+ team adoption of insights

### Blocked By
Phase 1-4 (need stable baselines + metrics)

---

## Doctrine Compliance Checklist

All phases must pass 22-pillar doctrine:

- [ ] **ZERO** (Zero Error Runtime): All hooks pass without runtime errors
- [ ] **SEAL** (Security): AI review includes security checks
- [ ] **PERF** (Performance): All jobs complete within tier limits
- [ ] **HYGIENE**: No temporary files left in workspace
- [ ] **NMND** (No Mercy, No Doubts): No bypass variables allowed
- [ ] **TACH** (Total Assurance): Comprehensive test coverage
- [ ] **DEPS**: Dependency versions locked in mix.lock
- [ ] **RDME**: README in all apps updated with metrics
- [ ] **CZE** (Czech Language): Docs in Czech, code identifiers in English
- [ ] **TEAM** (No Bypass): No `--no-verify` or CI variable bypasses

---

## Timeline Summary

```
Week 0  ✅ Phase 0: Foundation audit (COMPLETE)
Weeks 1-2   Phase 1: Hook parallelization (IN PROGRESS)
Weeks 3-4   Phase 2: AI review optimization
Weeks 5-6   Phase 3: Quality gate parallelization
Weeks 7-10  Phase 4: Deployment automation
Weeks 11-25 Phase 5: Monitoring + continuous improvement
```

---

## Key Metrics to Track

| Metric | Phase 0 | Phase 1 | Phase 2 | Phase 3 | Phase 4 | Phase 5 |
|--------|---------|---------|---------|---------|---------|---------|
| Pre-commit time | 8-12m | 4-6m | 4-6m | 4-6m | 4-6m | 4-6m |
| Quality stage | 15-20m | 15-20m | 15-20m | 8-10m | 8-10m | 8-10m |
| Deploy time | 25-35m | 25-35m | 25-35m | 25-35m | 12-20m | 12-20m |
| Cache hit rate | 60-70% | 65-75% | 65-75% | 85%+ | 85%+ | 85%+ |
| Pipeline success | — | +5% | +10% | +15% | +20% | +25% |

---

## Quick Links

| Document | Purpose |
|----------|---------|
| [CI_CD_OPTIMIZATION_ROADMAP_2026Q2.md](./CI_CD_OPTIMIZATION_ROADMAP_2026Q2.md) | Full roadmap with all phases |
| [PHASE1_HOOK_PARALLELIZATION_IMPLEMENTATION.md](./PHASE1_HOOK_PARALLELIZATION_IMPLEMENTATION.md) | Phase 1 detailed implementation guide |
| [GITLAB_CI_VARIABLES.md](./GITLAB_CI_VARIABLES.md) | CI/CD variables reference |
| `.gitlab-ci/ultra-quality.yml` | Consolidated quality pipeline |
| `.githooks/pre-commit.d/` | Individual hook implementations |

---

## Support + Questions

- **Issues with Phase 1**: Check `.aiad/logs/hook-timing-*.jsonl` for timing bottlenecks
- **Phase 2 AI review issues**: Review `.aiad/logs/ai-review-metrics.jsonl` for timeout patterns
- **General CI questions**: Reference `scripts/ai_review.sh` + `.githooks/pre-push-ai-review`

---

*Built with precision. NO MERCY, NO DOUBTS.*
