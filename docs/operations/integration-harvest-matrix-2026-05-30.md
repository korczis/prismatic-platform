# Integration Harvest Matrix — 2026-05-30

| ID | Type | Source | Base | Age | Diff Size | Areas | Risk | Decision | Reason | Validation | Final State |
|---:|---|---|---|---|---:|---|---|---|---|---|---|
| 1 | GitLab MR | !28 feature/monitoring-deploy-ops-docs | main | 0 days | 300+ files | docs,web,tests,scripts | HIGH | CHERRY_PICK_PARTIAL | Massive valuable work bundled with docs bloat | Production fixes only |
| 2 | GitLab MR | !26 integration/markdown-cleanup-1779406738 | main | Recent | Small | docs | LOW | MERGE_NOW | Clean documentation consolidation | Full merge safe |
| 3 | GitLab MR | !25 integration/fix-skill-drops-1779406640 | main | Recent | Small | .claude | LOW | MERGE_NOW | DX improvement, deduplication | Full merge safe |
| 4 | GitLab MR | !24 claude/seo-dominance-phase-14-19 | main | Recent | Medium | web,seo | MEDIUM | MERGE_AFTER_FIX | SEO improvements but needs testing | Verify no conflicts |
| 5 | GitLab MR | !23 wt/claude/gitlab-ci-green/20260512-000600 | main | 18 days | Medium | .gitlab-ci | MEDIUM | MERGE_NOW | Critical CI pipeline hardening | Infrastructure priority |
| 6 | GitLab MR | !22 wt/claude/dashboards-orchestrate/20260511-233344 | main | 19 days | Large | web,dashboard | MEDIUM | MERGE_AFTER_FIX | Dashboard feature, needs conflict resolution | Test thoroughly |
| 7 | GitLab MR | !19 wt/claude/dx-enforcement-hard-block/20260511-232245 | main | 19 days | Medium | hooks,dx | HIGH | MERGE_NOW | DX enforcement improvements | Developer workflow |
| 8 | GitLab MR | !18 wt/claude/ci-hardening/20260509-143246 | main | 21 days | Small | .gitlab-ci | LOW | MERGE_NOW | CI infrastructure improvement | Safe, focused |
| 9 | Stashed Work | emergency-infra-only | main | 0 days | Medium | ci,infra,scripts | MEDIUM | MERGE_NOW | Infrastructure fixes from current session | Apply from stash |
| 10+ | GitHub Branches | claude/* automated | main | Various | Unknown | Unknown | LOW | SKIP_STALE | 44 automated/legacy branches likely obsolete | Bulk ignore |
| 20+ | Origin Branches | wt/claude/* | main | Various | Various | Various | MEDIUM | NEEDS_INSPECTION | 22 worktree branches, may contain valuable work | Individual review |

## Integration Priority Queue

**PHASE 1 - Infrastructure & DX (Immediate)**
1. !18 - CI hardening (simple, safe)
2. !23 - GitLab CI pipeline fixes (critical infrastructure)  
3. !19 - DX enforcement (developer workflow)
4. Stashed emergency-infra-only work (current session fixes)

**PHASE 2 - Documentation & Cleanup (Fast)**
1. !26 - Documentation cleanup (safe consolidation)
2. !25 - Skill deduplication (DX improvement)

**PHASE 3 - Feature Work (Careful)**  
1. !28 - Cherry-pick production/WebSocket fixes only (not docs)
2. !24 - SEO improvements (test for conflicts)
3. !22 - Dashboard features (test thoroughly)

**PHASE 4 - Worktree Review (Selective)**
1. Review 22 worktree branches individually
2. Preserve valuable work, close stale branches

**PHASE 5 - Branch Cleanup (Bulk)**
1. Close/ignore 44 GitHub automated branches

## Estimated Timeline
- **Phase 1**: 30-45 minutes (critical path)
- **Phase 2**: 15-30 minutes (safe merges)
- **Phase 3**: 60-90 minutes (careful work)
- **Total to production**: ~2.5 hours maximum

## Risk Mitigation
- Start with lowest-risk items for momentum
- Test each merge in integration worktree
- Validate before pushing to main
- Cherry-pick rather than full merge for complex MRs
- Document all skipped work for future reference