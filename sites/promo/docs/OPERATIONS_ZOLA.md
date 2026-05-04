# Promo Site — Bezpečné Zola Operace

**Verze**: 1.0.0 (2026-05-04) | **Doktrína**: ZERO + PERF + HYGIENE | **Vlastník**: Promo deploy pipeline

## 🇨🇿 Manažerské shrnutí

Tento dokument popisuje **závazný způsob** budování a deploymentu promo
stránek. Po mnohonásobném selhání `zola build` s 8 GB+ paměťovým peakem,
zombie procesy a rekurzivním výstupem (`public/public/...`) byla zavedena
sada bezpečnostních wrapperů. **Žádný vývojář ani CI job nesmí volat `zola
build` ani `zola serve` přímo** — vždy přes `safe-zola-build.sh` resp.
`safe-zola-serve.sh`. Diagnostika přes `zola-doctor.sh` je povinný krok
před každým deployem.

## What changed (root cause)

Memory peaks of 8 GB+ on local builds were caused by four compounding factors:

1. **`static/cases/` bloat (41 MB)** — DD case investigations including 3.6 MB
   tarballs (`DD-REDACTED-REDACTED-2026-04-21__Pass11__*.tar.gz`) and 47 MB total
   nested directories that Zola copies verbatim into every build.
2. **`link_checker.internal_level = "error"`** in `config.toml` — forces Zola
   to materialise the full link graph in memory across 1 291 glossary terms ×
   18 717 cross-references.
3. **456 MB of leftover output dirs** (`public/`, `public-build/`,
   `public-doctrines-check/`, `public-mermaid-verify/`, `public-test-cases/`)
   — never cleaned between builds, doubled disk pressure during `find` /
   `du` operations.
4. **Process leaks** — `memory-efficient-build.sh:75` ran `zola build &`
   without a trap; `justfile:3788` ran `zola serve` with no port pinning,
   no PID guard, no cleanup. Orphaned zola processes survived job exits and
   accumulated until the dev machine was OOM-killed.

The new wrappers eliminate all four classes:

| Defense | Layer | Mechanism |
|---|---|---|
| Stale-process refusal | Pre-flight | `pgrep -x zola` filtered by CWD inside repo; refuse unless `FORCE=1` |
| Recursion guard | Pre-flight | Refuses `OUTPUT_DIR` under `content/static/templates/`; refuses `static/public*` |
| Wall-clock timeout | Runtime | `timeout(1)` (or Bash watchdog) kills build at `ZOLA_TIMEOUT_SEC` (default 600s) |
| Memory cap (Linux) | Runtime | `ulimit -v` set to `ZOLA_MEM_LIMIT_MB × 1024` (advisory on macOS) |
| Peak RSS monitor | Runtime | Background `ps -o rss=` polls PID, records peak, reported on exit |
| Trap cleanup | Cleanup | `trap cleanup EXIT INT TERM HUP` — graceful TERM then KILL after 5s grace |
| Post-build orphan check | Verification | `pgrep` + repo-CWD filter; fails the build if orphans remain |
| Output verification | Verification | Fails if `public/index.html` missing or HTML count < 10 |
| Recursion verification | Verification | Fails if `public/public/` exists post-build |

## The three commands

### 1. `safe-zola-build.sh` — build wrapper (use ALWAYS)

```bash
# Default: target=github, output=public, strategy=fast
sites/promo/scripts/safe-zola-build.sh

# Custom target / output / base URL
TARGET=canonical sites/promo/scripts/safe-zola-build.sh
OUTPUT_DIR=public-test BASE_URL=http://localhost:8787 \
  sites/promo/scripts/safe-zola-build.sh

# Override resource budgets
ZOLA_MEM_LIMIT_MB=8192 ZOLA_TIMEOUT_SEC=900 \
  sites/promo/scripts/safe-zola-build.sh

# Kill stale repo-local zola first (CI / forced cleanup)
FORCE=1 sites/promo/scripts/safe-zola-build.sh
```

**Exit codes**:

| Code | Meaning | Action |
|---|---|---|
| 0 | Success, no orphans | Proceed |
| 2 | Stale repo-local zola active | Investigate `pgrep -x zola`; use `FORCE=1` if intentional |
| 3 | Timeout (`ZOLA_TIMEOUT_SEC` exceeded) | Bump timeout OR investigate slow build (see "Performance triage") |
| 4 | `zola build` non-zero | Read zola error output above |
| 5 | Output verification failed | Build silently produced empty/incomplete `public/` |
| 6 | Peak memory exceeded budget (advisory) | Build succeeded; consider raising `ZOLA_MEM_LIMIT_MB` or trimming `static/` |
| 7 | Recursion detected | `public/public/` or `static/public*` exists — clean and rebuild |

### 2. `safe-zola-serve.sh` — local preview only (NEVER in CI)

```bash
# Default: 127.0.0.1:1111
sites/promo/scripts/safe-zola-serve.sh

# Custom port
PORT=8787 sites/promo/scripts/safe-zola-serve.sh

# Optional auto-stop after N seconds (0 = unlimited; default)
ZOLA_TIMEOUT_SEC=3600 sites/promo/scripts/safe-zola-serve.sh
```

Cleanup is automatic on `Ctrl+C`, terminal close, or `kill <wrapper-pid>`.
The wrapper traps `EXIT INT TERM HUP` and sends `TERM` then `KILL` (after
5s grace) to the child zola process.

**Never** run this in automation, CI, or deploy scripts. Use
`safe-zola-build.sh` for one-shot output, `just promo-preview` for local
iteration.

### 3. `zola-doctor.sh` — pre-flight diagnostic

```bash
# Human-readable
sites/promo/scripts/zola-doctor.sh

# Machine-readable (JSON)
sites/promo/scripts/zola-doctor.sh --json
```

Reports:

- Active zola processes (global vs. repo-local)
- Sizes of `content/`, `static/`, `public/`
- Markdown count, generated HTML count
- All `public*` directories at `sites/promo/` (leftovers)
- Recursion detection (`public/public`, `static/public*`, `content/public*`)
- Top 20 largest files in `static/` (these get copied into every build)
- Memory environment (`ulimit -v`, `ulimit -m`, free MB)

Exit code reflects issue count (0 = healthy, N = N issues to investigate).

## Justfile targets

```bash
just promo-build [target]      # → safe-zola-build.sh (was: direct zola build)
just promo-preview             # → safe-zola-serve.sh (was: direct zola serve)
just zola-doctor               # → zola-doctor.sh
just deploy-promo-safe [target] # doctor → deploy-to-github-pages.sh → orphan check
```

## Recovery procedure (when builds start OOM-ing)

1. **Doctor first**:
   ```bash
   just zola-doctor
   ```
   Look for: leftover `public-*` dirs, stale zola pids, oversized `static/`.

2. **Kill stale processes**:
   ```bash
   # Show what's running, scoped to this repo
   sites/promo/scripts/zola-doctor.sh | grep "repo-local"

   # If the doctor shows orphan pids, terminate them safely:
   FORCE=1 sites/promo/scripts/safe-zola-build.sh   # implicit cleanup + rebuild
   ```

3. **Clean leftover output**:
   ```bash
   cd sites/promo
   rm -rf public public-build public-doctrines-check \
          public-mermaid-verify public-test-cases public-test
   ```
   These are `.gitignored` — safe to delete at any time.

4. **Trim `static/` bloat** (one-time, if `static/cases/*.tar.gz` etc.):
   ```bash
   ls -lhS sites/promo/static/cases/*.tar.gz
   # Decide: do these need to be served as downloadable assets?
   # If not, move them to release artifacts or git-lfs.
   ```

5. **Re-run with extra headroom**:
   ```bash
   ZOLA_MEM_LIMIT_MB=8192 ZOLA_TIMEOUT_SEC=1200 \
     sites/promo/scripts/safe-zola-build.sh
   ```

6. **If builds still OOM at >4 GB peak**, investigate:
   - Toggle `link_checker.internal_level = "warn"` temporarily in
     `config.toml` to confirm link checking is the dominant cost.
   - Run with `STRATEGY=fast` (skips post-build link verification).
   - Inspect `peak_rss=...MB` in wrapper output to confirm magnitude.

## Performance triage — known memory ceiling

The dominant memory cost is **Zola's parallel rendering pool** (Rayon),
not the link checker. The wrapper now defaults `RAYON_NUM_THREADS=1`,
which trades wall-clock for safety. Override only when the runner has
confirmed headroom AND nothing else is running concurrently.

| RAYON_NUM_THREADS | Peak RSS (4 744 pages, 2026-05-04) | Wall clock | Recommended for |
|---|---|---|---|
| 1 (default) | ~1.3 GB | 25–30 min | Local Mac (16 GB), CI shared runners |
| 4 | ~5–7 GB | 8–12 min | Dedicated dev box (≥16 GB free) |
| unset (Rayon picks `nproc`) | **8–14 GB** (OOM on 16 GB) | 5–10 min | NEVER on machines <32 GB |

Confirmed peaks measured with this content set:
- **14.4 GB peak RSS** observed during real build on macOS dev machine
  with default Rayon (8 cores) → wrapper now hard-defaults to threads=1.
- `link_checker.internal_level = "error"` adds ~500 MB on top of whatever
  Rayon uses — toggle to `"warn"` if you must squeeze further.
- External link validation is separate: `validate-external-links.sh`
  (chunked, never run inline with build).

**The 8 GB+ regime is gated behind explicit `RAYON_NUM_THREADS=N` override.
If you see it again with default settings, run `zola-doctor.sh` and check
the build banner — `rayon_threads=1` should appear.**

## Hard rules

1. **NEVER** call `zola build` or `zola serve` directly from any automation,
   justfile, npm script, CI workflow, or deploy script.
   **Carve-out**: `zola check --skip-external-links` IS allowed in CI (one
   approved location: `.github/workflows/deploy-promo.yml`). Reason: it
   walks the link graph only — no HTML rendering, no Rayon pool. Peak
   ~500 MB RSS, ~89s wall-clock. ALWAYS wrap with `timeout --kill-after=10s
   180s` for fail-fast on runaway. Do NOT wrap in `safe-zola-build.sh`
   (different semantics — the wrapper expects `--output-dir` + `--base-url`).
2. **NEVER** background zola with `&` outside of the wrapper's controlled
   monitor loop (the wrapper handles its own backgrounding inside a trap).
3. **NEVER** add unbounded retries or build loops — the wrapper enforces
   single invocation per call.
4. **NEVER** disable the orphan check after `zola build` in CI — it's the
   final guard against leaked processes accumulating across job retries.
5. **NEVER** put output dirs (`public*`) under `static/` or `content/` —
   the recursion guard refuses, but don't tempt fate.
6. **ALWAYS** run `just zola-doctor` before any production deploy on a
   shared/CI machine.
7. **ALWAYS** add `static/` archives (>1 MB) to a deliberate keep-list.
   The wrapper warns about them but does not block.

## Legacy scripts (now thin shims)

These pre-existed the safe wrapper system and contained the original
unbounded `zola build` patterns that caused the 8 GB+ peaks. All now
delegate to the safe wrapper or use the lighter `zola check`:

| Script | Status | Behavior |
|---|---|---|
| `manual_deploy.sh` | DEPRECATED shim | Delegates to `deploy-to-github-pages.sh` |
| `scripts/optimize-zola-build.sh` | DEPRECATED shim | Runs `zola-doctor.sh` then `safe-zola-build.sh` |
| `scripts/check-critical-links.sh` | UPDATED | Uses `zola check --skip-external-links` (no Rayon, ~89s) instead of full `zola build` |
| `scripts/comprehensive-link-validation.sh` | UPDATED | Same swap as above |
| `sites/promo/build-with-static.sh` | shim | Delegates to `safe-zola-build.sh` |
| `sites/promo/scripts/memory-efficient-build.sh` | shim | Delegates to `safe-zola-build.sh` (preserves argv contract) |
| `scripts/deploy/vercel-deploy.sh` | DEFERRED | Generates inline `package.json` with raw `zola` — Vercel deploy is aspirational per session memory; rewrite when activated |

## Bloat removed (one-time, not in version control)

The following untracked directories under `sites/promo/static/cases/` were
deleted on 2026-05-04 because they were generated artifacts not referenced
by any markdown content, template, or `cases/index.yaml`:

| Path | Size | Reason for removal |
|---|---|---|
| `static/cases/DD-REDACTED-REDACTED-2026-04-21/` | 16 MB | Untracked, no registry entry, would copy verbatim into every deploy |
| `static/cases/REDACTED_SRO_INVESTIGATION/` | 568 KB | Untracked workspace, no live references |

Kept (active deliverables):
- `static/cases/DD-AK-REDACTED-Brno-2026-05-03/` (268 KB) — registered in `cases/index.yaml`, tested by `public_cases_live_test.exs`

The `*.tar.gz` and `*.zip` files in `static/cases/` are `.gitignored` and
do not enter version control. They are local-only artifacts.

## See also

- `sites/promo/scripts/safe-zola-build.sh` — implementation
- `sites/promo/scripts/safe-zola-serve.sh` — implementation
- `sites/promo/scripts/zola-doctor.sh` — implementation
- `sites/promo/scripts/deploy-to-github-pages.sh` — production deploy (uses safe wrapper)
- `sites/promo/docs/DEPLOY_SETUP.md` — SSH key provisioning
- `sites/promo/docs/LOCAL_DEPLOY.md` — local deploy bypass procedure
- `.github/workflows/deploy-promo.yml` — production CI deploy
- `justfile` — `promo-build`, `promo-preview`, `zola-doctor`, `deploy-promo-safe` targets
