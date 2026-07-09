# Dev Observatory (`/dev/`)

A generated, operator-grade documentation section inside the existing `sites/promo`
Zola site. It treats `~/dev/` as a **source inventory** and produces a dense, dark
command-center view of every catalogued repository — never publishing source, secrets,
or raw private paths.

```
~/dev/*  ──scan──▶  data/dev_*.json  ──render──▶  content/dev/**.md  ──build──▶  /dev/
```

## Why it exists

Not "every README copied into one graveyard." A searchable topology: project matrix,
stack/domain distribution, per-project dossiers, and a health/attention queue — so the
real, active projects surface above the accumulated mirror-clone sediment.

## Layout

| Path | Role |
|------|------|
| `scripts/dev-catalog-scan.py` | Scan `~/dev`, emit `data/dev_projects.json` / `dev_relations.json` / `dev_health.json` |
| `scripts/dev-catalog-render.py` | Render `content/dev/**` (landing, matrix, dossiers, stacks, systems, health) |
| `scripts/dev-catalog-build.sh` | Orchestrate scan → render → validate (→ optional build) |
| `scripts/dev-catalog-verify.sh` | **Isolated** low-memory Zola build of just `/dev/` (full site OOMs on small hosts) |
| `templates/dev/{section,project,stack,health,macros}.html` | Dark command-center templates extending `base.html` |
| `static/css/dev-observatory.css` | Self-contained scoped styling (no Tailwind-build dependency) |
| `content/dev/**` | **Generated** — gitignored, reproducible |
| `data/dev_*.json` | **Generated** — gitignored, reproducible |

## Run

```bash
# scan + render + validate front matter/JSON
bash sites/promo/scripts/dev-catalog-build.sh

# also do an isolated low-memory Zola build of /dev/ only (recommended on small hosts)
DEV_CATALOG_VERIFY=1 bash sites/promo/scripts/dev-catalog-build.sh

# full-site build (heavy — uses the memory-bounded wrapper, see OOM notes)
DEV_CATALOG_FULL=1 bash sites/promo/scripts/dev-catalog-build.sh
```

### Environment

| Var | Default | Meaning |
|-----|---------|---------|
| `DEV_ROOT` | `~/dev` | source root to scan |
| `DEV_CATALOG_MODE` | `public` | `public` redacts absolute paths/tokens; `private` adds `path_private` (gitignored) |
| `DEV_CATALOG_MAX_DEPTH` | `3` | git-repo search depth |
| `DEV_CATALOG_TS` | now | pin timestamp for reproducible output |

## Privacy / safety guarantees

- **No source code is copied** into the site — only metadata + signals.
- **Public mode** (default) emits paths as `~/dev/<project>`, never `/home/<user>/…`.
- Git remotes are **token-redacted** (`user:token@` / `oauth2:token@` stripped).
- Secret/`.env` values are never read or emitted. Verified by the build's leak guard
  (greps rendered HTML for absolute paths + key patterns; fails on any hit).
- Generated `content/dev/**` and `data/dev_*.json` are **gitignored** (reproducible, not source).

## OOM notes (memory-bounded builds)

The full promo site is ~5.8k pages; default Zola parallelism peaks at 8–14 GB RSS and
OOMs on constrained hosts. Mitigations, in order of leverage:

1. `safe-zola-build.sh` forces `RAYON_NUM_THREADS=1` (single-threaded render → low peak RSS).
2. Provide swap headroom (e.g. a 16 GB swapfile) and raise the soft cap:
   `ZOLA_MEM_LIMIT_MB=26000 RAYON_NUM_THREADS=1 bash scripts/safe-zola-build.sh`.
3. For iterating on just the Observatory, use `dev-catalog-verify.sh` — it builds only the
   `/dev/` section against the real templates/static/data (≈40 s, well under 2 GB).

Measured: full 5773-page build (incl. 1013 dev pages) renders at ~2 GB RSS with the above.

## Visual doctrine

Dark high-density command-center UI (slate-950 background, gray-900 cards, cyan/emerald/
violet/amber accents), 12-column grid, sticky sidebar + right TOC on dossiers, compact
badges/matrices/stat-cards. Styling is a single scoped `dev-observatory.css` (the platform's
Tailwind is shipped pre-purged with no `node_modules`, so new utility classes would not
apply — a scoped stylesheet is the deterministic, build-independent choice).

## Tests (Playwright)

Cross-browser UI suite under `tests/dev-observatory/` (Chromium + Firefox + WebKit):

```bash
bash sites/promo/scripts/../tests/dev-observatory/run-tests.sh   # builds isolated dist + runs all 3 browsers
```

It builds a fresh isolated `/dev/` dist, serves it, and asserts: landing dashboard
(stat cards, stack bars, matrix), sidebar nav, Alpine matrix filter + status dropdown,
project dossier sections + TOC, health queues, and the **no-`/home/`-leak** privacy guard.
7 specs × 3 browsers = 21 checks. (`@playwright/test` is global → `run-tests.sh` exports
`NODE_PATH=$(npm root -g)`.)

## Acceptance status

- `/dev/`, `/dev/projects/`, `/dev/stacks/`, `/dev/systems/`, `/dev/health/` render.
- Every catalogued `~/dev` git repo gets a `/dev/projects/<slug>/` dossier.
- Public mode leaks no `/home/...` paths (asserted in `dev-catalog-verify.sh` + Playwright privacy guard).
- No new static-site generator, npm dependency, or non-stdlib Python import added.
- Playwright suite: **21/21 passing** across Chromium, Firefox, WebKit.
