# Promo Content Validation — Operational Runbook

**Version**: 1.0.0
**Last Updated**: 2026-05-03
**Owner**: Platform / Promo
**Review Cycle**: Per-incident + quarterly

---

## Purpose

Pre-flight validation gate for every change touching `sites/promo/**` or `apps/prismatic_web/priv/content/**`. Catches link rot, anchor breakage, missing image assets, and Zola build failures **before** they reach the deploy pipeline. The same gate set runs in CI, in `mix check.precommit`, and in `.githooks/pre-push-validation` — this runbook explains how to run it locally and how to triage failures.

---

## Quick start

```bash
# Single-command pre-flight (fail-fast, all 5 stages)
mix promo.validate

# Run all stages even if one fails (full summary)
mix promo.validate --no-fail-fast

# Suppress per-stage chatter (only show summary)
mix promo.validate --quiet

# Justfile alias (same effect)
just promo-validate
```

End-to-end runtime on M3 Max: **~48s** (~12s link-normalize + 5s anchors + 26s broken-refs + 4s broken-images + 1.5s zola check).

---

## The five stages

In order, each measured with millisecond wall-clock timing:

### 1. `link-normalize` — `mix promo.fix_links --check`

**What it checks:** absolute-style links (`/path/`), section typos, Phoenix routes, anchor mismatches, broken `@/` refs, raw HTML blank-line issues.

**Why it matters:** Promo site uses Zola which treats `/section/slug/` as literal — under subpath deploy (`https://host/prismatic-promo/...`), those URLs 404.

**Common failures:**
- New blog post uses `[text](/glossary/foo/)` instead of `[text](@/glossary/foo.md)` — fix with `mix promo.fix_links` (autofix mode).
- Section typo (`/kompendium/06-klinicke/` should be `/kompendium/06-klinicke-aplikace/`) — autofix handles it.

**Skip:** never. Use exemption marker `<!-- NLLB:ABS_OK -->` for legitimate placeholders.

### 2. `anchor-check` — `mix promo.check_anchors --check --quiet`

**What it checks:** every fragment ID (`#section-name`) used in markdown resolves to an actual heading in the target file.

**Common failures:**
- Heading renamed (`## Old name` → `## New name`) but anchor `#old-name` still referenced elsewhere. Fix: search for stale anchors with `mix promo.check_anchors --report`.

**Skip:** never. Anchors are part of the content contract.

### 3. `broken-refs` — `bash scripts/validate-promo-broken-refs.sh check`

**What it checks:** NLLB ratchet — host-absolute `[text](/section/slug/)` refs where target doesn't exist on disk. Baseline: `.aiad/baselines/promo-broken-refs.count` (currently `0`).

**Common failures:**
- New blog post links to a planned-but-not-yet-written glossary entry — fix: write the entry first, or use `<!-- NLLB:ABS_OK -->` marker with a one-line justification (`<!-- NLLB:ABS_OK — placeholder for Q3 glossary expansion -->`).

**Why ratchet vs hard-zero:** the count was 3375 a few sessions ago; ratchet allowed progressive eradication without blocking all work.

### 4. `broken-image-assets` — `bash scripts/validate-promo-broken-images.sh check`

**What it checks:** NLLB ratchet — markdown `![alt](path)` and frontmatter `image = "..."` refs whose target file does not exist in `sites/promo/static/` or `apps/prismatic_web/priv/static/`. Baseline: `.aiad/baselines/promo-broken-images.count` (currently `161`).

**Common failures:**
- Blog post sets `image = "/images/blog/foo.png"` in frontmatter but `sites/promo/static/images/blog/foo.png` doesn't exist (most common — blog imagery is the largest debt category at 71% of total).
- New section landing page uses `/images/sections/<name>.png` without committing the actual asset.

**Detect-only:** image paths cannot be safely autofixed. Either add the asset, change the path, remove the ref, or apply `<!-- NLLB:IMG_OK -->` marker.

**Sidecar:** `.aiad/baselines/promo-broken-images.json` has the sorted violation list grouped by prefix for review.

### 5. `zola-build` — `cd sites/promo && zola check --skip-external-links`

**What it checks:** Zola's own internal-link integrity, template syntax, frontmatter parsing.

**Skipped if:** `sites/promo/` is absent OR `zola` is not on PATH.

**Common failures:**
- Template variable typo (`{{ site.title }}` instead of `{{ config.title }}`) — error message names the line.
- Front-matter `+++ ... +++` block with TOML syntax error.
- Section template `_index.md` declares `template = "wrong/path.html"` (this caused the kompendium HTTP 404 bug 2026-05-03).

---

## Failure triage

| Stage | Symptom | Root cause | Resolution |
|---|---|---|---|
| `link-normalize` | "X violation(s)" | Absolute-style link, section typo, broken `@/` ref | `mix promo.fix_links` (autofix) |
| `anchor-check` | "N broken anchors" | Heading renamed/removed, stale fragment ID | `mix promo.check_anchors --report`, fix or update referencing markdown |
| `broken-refs` | "INCREASED — +N broken ref(s)" | New blog/glossary post links to nonexistent target | Write target, change link, or `<!-- NLLB:ABS_OK -->` |
| `broken-image-assets` | "INCREASED — +N broken image ref(s)" | Frontmatter `image = "..."` to nonexistent file | Add asset, change path, remove ref, or `<!-- NLLB:IMG_OK -->` |
| `zola-build` | "Error: ..." with line number | Template/frontmatter syntax | Fix at indicated line; rerun `zola check` |

---

## Updating NLLB baselines safely

Both `broken-refs` and `broken-image-assets` use ratchet baselines. **Update only after validating real reduction**, never to mask a regression.

```bash
# Workflow: validate, then update
bash scripts/validate-promo-broken-refs.sh --report   # See current violations
# ... fix the underlying problem ...
bash scripts/validate-promo-broken-refs.sh check      # Verify reduced
bash scripts/validate-promo-broken-refs.sh --update   # Update baseline

# JSON sidecar is regenerated automatically for broken-images
bash scripts/validate-promo-broken-images.sh --update # Updates BOTH .count and .json

git add .aiad/baselines/promo-broken-{refs,images}.{count,json}
git commit -m "refactor(promo): broken-refs N → M after fixing X"
```

**Anti-pattern:** updating baseline on the SAME commit that introduced the regression. The reduction must be a separate, reviewable diff.

---

## CI integration points

```
.githooks/pre-commit.d/42-nllb-enforcement   →   mix promo.fix_links --check --staged
.githooks/pre-push-validation                →   bash scripts/validate-promo-{broken-refs,broken-images}.sh check
.github/workflows/ci.yml                     →   nllb-ratchet-test, nllb-broken-images-ratchet
mix.exs check.precommit / check.ci aliases   →   chains the same scripts via mix cmd
```

The 5-stage `mix promo.validate` task is the **local convenience** layer — the CI gates are wired separately as standalone bash-only jobs (each ~5s) for failure isolation.

---

## Avoiding hidden regressions

1. **Run `mix promo.validate` BEFORE pushing** — pre-push hook will reject otherwise, but local feedback is faster.
2. **Never use `git push --no-verify`** — bypasses the entire ratchet ecosystem; the next push from anyone will fail with a confusing baseline drift.
3. **Use exemption markers with one-line justifications**, not blanket file-level skips — markers are searchable for audit.
4. **When fixing 50+ violations, split into multiple commits** — easier to review and revert.
5. **Triple defense (per-file hook + ratchet + CI)** must all pass; if one fails, do NOT bypass — diagnose.

---

## Troubleshooting

### `mix promo.validate` reports `zola-build` skipped

- Either `sites/promo/` doesn't exist (sparse checkout) or `zola` binary not on PATH.
- Install: `brew install zola` (macOS) or `cargo install zola` (cross-platform).
- Skip is advisory; CI's deploy-promo workflow has its own zola install step.

### `broken-refs` baseline file missing

- Run `bash scripts/validate-promo-broken-refs.sh --update` to initialize.
- This was the root cause of the 2026-05-03 CI red signal (baseline files untracked, scripts referenced them).

### Stage timing differs wildly between runs

- `broken-refs` is shell-heavy (~26s); other stages are Elixir or zola.
- If shell stage drifts to >60s, check disk I/O — `find` over `apps/prismatic_web/priv/content/**/*.md` (~5000 files) is the bottleneck.

---

## See also

- [`docs/quality/ratchets.md`](../quality/ratchets.md) — Operator runbook for all ratchet pillars (NLLB, FLLM, ZERO, TACH)
- [`.claude/patterns/RATCHET_PATTERN.md`](../../.claude/patterns/RATCHET_PATTERN.md) — Generator spec for new ratchets
- [`.aiad/baselines/README.md`](../../.aiad/baselines/README.md) — Active baselines inventory
- `apps/prismatic_web/lib/mix/tasks/promo.validate.ex` — Implementation
- `apps/prismatic_web/lib/mix/tasks/promo/passes/` — Per-pass detection logic
