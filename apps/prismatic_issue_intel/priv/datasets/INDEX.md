# Issue Intelligence — Gold-Standard Dataset

> 🇨🇿 **Manažerské shrnutí**: Kurátorovaný dataset issue intelligence příkladů z reálné Prismatic historie. Slouží pro validaci, benchmarking, kalibraci scoreru, AI fine-tuning a regresní testy IINTEL pilíře.

**Schema version**: 1.0.0
**Generated**: 2026-05-11 (Phase 4 of Issue Intelligence Evolution Pipeline)
**Source**: Real Prismatic git history (90-day window) + memory archive + synthetic illustrations
**Total files**: 43 (40 examples + INDEX.md + manifest.json + this header)

---

## 1. Categories breakdown

| Category | Count | Score range | Purpose |
|----------|------:|:-----------:|---------|
| Gold-standard | 7 | 88-95 | Reference exemplars for scoring calibration |
| Rejected | 7 | 12-35 | Anti-pattern catalog + remediation paths |
| Transformations | 3 sets (9 files) | 28-30 → 84-88 | Before/after for fine-tuning |
| Patterns | 12 | n/a | Per-pattern (feat/fix/refactor/perf/build/ci/style/test/revert/docs/security/chore) |
| Doctrine | 5 | 72-82 | BURL/CDUP/TEAM/IINTEL/CZE violation + remediation |
| Conflicts | 4 | n/a | Architecture drift + worktree coordination |

---

## 2. Quality score distribution

```
 0-19  ██ (RJ-007)
20-29  ██ (RJ-002)
30-39  ████ (RJ-001, RJ-003, RJ-005, RJ-006)
40-49  · (none)
50-59  · (none)
60-69  · (none)
70-79  ████████ (BURL 78, CDUP 76, TEAM 72, IINTEL 80, CZE 82)
80-89  ████ (GS-004 88, GS-007 90, TX-001-after 88, TX-002-after 87, TX-003-after 84)
90-99  ████████ (GS-001 93, GS-002 91, GS-003 95, GS-005 92, GS-006 90)
```

Median: 84
Gold tier (>= 90): 5
Acceptable tier (75-89): 7
Draft tier (60-74): 1 (TEAM example)
Rejected tier (< 60): 7

---

## 3. Pattern coverage matrix

| Pattern | Real commit | Synthetic | Quality demonstrated |
|---------|:-----------:|:---------:|---------------------|
| feat | ✅ `e97b9a2be1` | — | Additive infrastructure |
| fix | ✅ `45e40730a0` | — | Runtime correctness restoration |
| refactor | ✅ `30237fa530` | — | Internal restructure, behavior-preserving |
| perf | ✅ `55d6194ba4` | — | Measurement-driven optimization |
| build | ✅ `e38e6003f3` | — | Schema/build pipeline |
| ci | ✅ `c92efcfa97` | — | Pipeline policy |
| style | ✅ `3b07bdafa9` | — | Format-only |
| test | ✅ `b67351688b` | — | Snapshot regression lock |
| revert | — | ✅ synthetic | Last-resort governance (none in 90 days — good signal) |
| docs | ✅ `ca9ae1963c` | — | Bilingual user reference |
| security | — | ✅ synthetic | CWE/OWASP-tagged (mirrors gold_issue fixture) |
| chore | ✅ `282057f0c6` | — | Hygiene batch |

Real coverage: 10/12 (83 %). Synthetic for `:revert` (no real example in
window) and `:security` (uses fixture pattern).

---

## 4. File inventory

### Gold-standard (GS-001 to GS-007)

| File | Score | Pattern | Source |
|------|------:|---------|--------|
| `gold_standard/GS-001-kuzu-sigsegv-eradication.{md,json}` | 93 | fix | `f06e786a2f` |
| `gold_standard/GS-002-phoenix-codereloader-perf.{md,json}` | 91 | perf | `55d6194ba4` |
| `gold_standard/GS-003-issue-intel-pipeline-step3e.{md,json}` | 95 | feat | memory:2026-05-10 |
| `gold_standard/GS-004-formatter-crash-logger.{md,json}` | 88 | fix | `13c627e4cc` |
| `gold_standard/GS-005-wos-worktree-os.{md,json}` | 92 | feat | `5c4c25515f` triad |
| `gold_standard/GS-006-mcp-orphan-reaper.{md,json}` | 90 | feat | `ff4b7dae85` |
| `gold_standard/GS-007-rfc-grade-issue-body-v1.3.{md,json}` | 90 | feat | `5055aa1788` triad |

### Rejected (RJ-001 to RJ-007)

| File | Score | Failure mode |
|------|------:|--------------|
| `rejected/RJ-001-fix-stuff.{md,json}` | 14 | Meaningless title |
| `rejected/RJ-002-todo-refactor.{md,json}` | 22 | TODO as title + 'sometime' |
| `rejected/RJ-003-update-dependency.{md,json}` | 28 | No version, no CHANGELOG |
| `rejected/RJ-004-flaky-test.{md,json}` | 18 | 'Just retry' anti-pattern |
| `rejected/RJ-005-add-feature.{md,json}` | 30 | Generic + 'soon' |
| `rejected/RJ-006-bug-fix-bypass.{md,json}` | 35 | Stacked bypass tokens |
| `rejected/RJ-007-fixme-later.{md,json}` | 12 | Empty body, FIXME title |

### Transformations (TX-001 to TX-003)

| File | Before → After | Delta |
|------|:--------------:|------:|
| `transformations/TX-001-apishield-health-bypass-{before,after,diff}.md` | 32 → 88 | +56 |
| `transformations/TX-002-credo-strict-{before,after,diff}.md` | 28 → 87 | +59 |
| `transformations/TX-003-hygiene-batch-{before,after,diff}.md` | 30 → 84 | +54 |

### Patterns (12 files, one per change class)

`patterns/<class>/<commit-id>.md` — see Pattern coverage matrix above

### Doctrine (5 files, one per pillar)

| File | Pillar | Severity |
|------|--------|----------|
| `doctrine/burl-example.{md,json}` | BURL | medium |
| `doctrine/cdup-example.{md,json}` | CDUP | medium |
| `doctrine/team-example.{md,json}` | TEAM | high |
| `doctrine/iintel-example.{md,json}` | IINTEL | medium (advisory→blocking) |
| `doctrine/cze-example.{md,json}` | CZE | high (Level 3) |

### Conflicts (4 files)

| File | Drift type | Severity |
|------|------------|----------|
| `conflicts/CF-001-issue-intel-chain.md` | Chained base-branch | low |
| `conflicts/CF-002-hypothetical-claimed-path-overlap.md` | claimed-paths overlap | medium |
| `conflicts/CF-003-architecture-drift-supervisor.md` | Supervisor tree violation | high |
| `conflicts/CF-004-layer-violation-osint-from-web.md` | Layer boundary violation | medium |

---

## 5. Usage notes

### For benchmarking the scorer

```elixir
# Load gold-standard examples and verify scores
gold_files = Path.wildcard("priv/datasets/gold_standard/*.json")
for f <- gold_files do
  expected = File.read!(f) |> Jason.decode!()
  issue = PrismaticIssueIntel.Dataset.load(f)
  actual = PrismaticIssueIntel.Scorer.score(issue)
  assert_in_delta actual.total, expected["annotations"]["quality_score"], 5
end
```

### For regression testing

* `gold_standard/*` should always score >= 88
* `rejected/*` should always score < 50
* Doctrine examples should trigger the documented violations
* Conflict examples should trigger `WorktreeCoordinator.detect_conflict/2` correctly

### For AI fine-tuning

Pair `transformations/*-before.md` with `transformations/*-after.md`
as input/output examples. Each `*-diff.md` provides rationale annotations.

### For doctrine compliance education

Each `doctrine/*.md` example pairs a violation with a remediation,
showing both the failure mode and the canonical fix.

---

## 6. Recommendations for Phase 5 (self-evolution feedback loop)

1. **Periodic regeneration**: Re-curate dataset every 30 days from
   newest git history; archive prior datasets in
   `priv/datasets/archive/<date>/`.

2. **Drift detection**: If a gold-standard issue's source commit ages
   beyond 180 days, replace with a fresher exemplar of the same pattern.

3. **Scorer-vs-dataset alignment**: When scorer thresholds change, run
   the full dataset and verify expected verdicts still hold. Treat
   misalignment as scorer bug or dataset staleness.

4. **Synthetic-to-real migration**: Replace synthetic patterns
   (`revert`, `security`) with real examples as history accumulates
   them. Currently the corpus is 83 % real (10/12 patterns from history).

5. **AI feedback ingestion**: When AI agents struggle on a real issue,
   capture the issue + agent transcript as a candidate for the corpus.

6. **Cross-doctrine coverage gap**: Add doctrine examples for the
   remaining pillars NOT yet covered (ZERO, SEAL, PERF, HYGIENE, NMND,
   TACH, DEPS, RDME) — these are pre-commit BLOCKING and deserve their
   own remediation walkthroughs.
