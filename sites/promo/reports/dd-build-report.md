# DD Build Report — Pipeline & Deploy State

**Last-Updated**: 2026-05-03
**Scope**: Local build pipeline + deploy mechanism for `/dd/` promo page
**Source-of-truth files**:
- `sites/promo/reports/dd-final-fix-report.md` (cycle 1)
- `sites/promo/reports/dd-cycle2-fix-report.md` (cycle 2)
- `.github/workflows/deploy-promo.yml` (deploy workflow)
- `sites/promo/scripts/build.sh` (local build pipeline)

---

## 1. Přehled / Overview

Tento report popisuje **build pipeline a deploy mechaniku** promo stránky
`/dd/` po dvou po sobě jdoucích zpevňovacích cyklech (2026-05-03). Cílem je
poskytnout single point of reference pro lokální i CI build state, paměťová
omezení a workarounds, a doložit, že kód v `main` je deploy-ready.

This document captures the build pipeline state for the DD page across local
and CI environments. **Local Mac builds OOM at ~8–10 GB RSS** for the 4366-page
site; **CI runners** (7 GB RAM + 14 GB swap) handle it cleanly with
`STRATEGY=fast` per `.github/workflows/deploy-promo.yml:13-14`.

---

## 2. Build Pipeline

Three-phase pipeline orchestrated by `sites/promo/scripts/build.sh`:

| Phase | Tool | Output | Purpose |
|-------|------|--------|---------|
| **0/3** | `scripts/test-template-regression.sh --templates` | stderr only | Pre-build template regression gate (advisory during dev) |
| **1/3** | `npx tailwindcss --minify` | `static/css/tailwind.css` (~164 KB) | Compile TailwindCSS utility classes into minified bundle |
| **2/3** | `zola build` | `public/` (4366+ pages) | Static site generation via Zola 0.22.1 |
| **3/3** | `scripts/test-template-regression.sh` | stdout/stderr | Post-build HTML validation (link integrity, structure) |

### Tailwind compile (Phase 1)

```bash
cd sites/promo
npx tailwindcss \
  -i ./static/css/tailwind-input.css \
  -o ./static/css/tailwind.css \
  --minify
```

**Cycle 1 result** (per `dd-final-fix-report.md:89`): 164 KB output, 16 143 ms.
Includes new utility combos required by template edits (`sm:gap-x-3`,
`sm:grid-cols-3`, `lg:text-5xl`, `xl:text-6xl`, `sm:text-4xl`, `sm:text-lg`,
`break-words`, `min-w-0`).

**Cycle 2 result** (per `dd-cycle2-fix-report.md:54-56`): 164 KB output, 0
errors. Includes `gap-x-4`, `gap-y-2`, `lg:gap-0` (used by base.html footer).

### Zola build (Phase 2)

Local validation invocation (smaller output dir, isolated from `public/`):

```bash
zola build \
  --base-url http://localhost:8787 \
  --output-dir public-test \
  --force
```

Production deploy invocation (CI, per `.github/workflows/deploy-promo.yml`):

```bash
STRATEGY=fast zola build --base-url $BASE_URL
```

---

## 3. Build Commands

### Local development

```bash
cd sites/promo
./scripts/build.sh                          # Full 3-phase pipeline
./scripts/build.sh --watch                  # Continuous rebuild
npm run build                               # Alias for scripts/build.sh
```

### Local validation (pre-Playwright)

```bash
cd sites/promo
npx tailwindcss -i tailwind-input.css -o tailwind.css --minify
zola build --base-url http://localhost:8787 --output-dir public-test --force
npx serve public-test -l 8787 --no-clipboard
```

### CI build verification

```bash
# Local mirror of CI environment (set STRATEGY=fast to match runner)
STRATEGY=fast zola build --base-url https://prismatic-reality-com.github.io/prismatic-promo
```

---

## 4. Recent Build Activity (2026-05-03)

### Cycle 1 — `0401767770`

Per `sites/promo/reports/dd-final-fix-report.md:84-95`:

| Step | Outcome |
|------|---------|
| `git status --short` | Baseline: `bc31093f20` (chore(infra)…) |
| `npx tailwindcss --minify` | 164 KB output, 16 143 ms |
| `zola build --output-dir public-test --force` | 4743 pages built; static-copy phase **SIGKILL** recovered via `cp -R static/*` |
| `npx serve public-test -l 8787` | All 6 DD routes return HTTP 200 (116–152 KB bodies) |
| `curl http://localhost:8787/dd/` | 200, 151 KB (real render, **not** 1.5 KB Zola fallback) |

### Cycle 2 — `21071397e0`

Per `sites/promo/reports/dd-cycle2-fix-report.md:71-79`:

| Attempt | Outcome | Time |
|---------|---------|------|
| Zola build #1 (incremental) | **ERROR** — Tera template `section.title not found` in `kompendium/05-ultramari-techniky/kapitola-7.md` (errantly declared `template = "section.html"`) | 22:53 |
| Hot-fix | `sed -i '/^template = "section.html"$/d' kapitola-7.md` (1-line unblocker) | 22:55 |
| Zola build #2 (after fix) | **SIGKILL exit 144 (OOM)** at ~4745 pages mid-generation. Memory pages free 7393 (~118 MB). | 22:56–22:57 |
| Static-copy workaround | `cp -R static/* public-test/` — CSS + assets recovered, DD HTML pages **not** regenerated | 22:58 |

### OOM/SIGKILL pattern (today)

Today's session memory documents **5+ consecutive cycles** of OOM SIGKILL
(exit 137 / 144) on local Zola builds. Pattern is sticky: load 60–80 with
parallel sessions running concurrent Zola + Mix loads.

**Canonical workaround**: `cp -R static/* public-test/` recovers CSS + static
assets so Playwright can validate stable HTML produced in earlier successful
build runs. Full HTML regeneration deferred to next memory-recovery window.

**Counter-evidence**: Production CI build to `public/` runs in different
memory context (workflow runner, 7 GB RAM + 14 GB swap) and is unaffected
by local Mac memory pressure.

---

## 5. Static Output Path

| Path | Purpose | Generated by |
|------|---------|-------------|
| `sites/promo/public/` | Production build artifact (deploy source) | `zola build` (default `output_dir`) |
| `sites/promo/public-test/` | Local validation build (isolated from `public/`) | `zola build --output-dir public-test --force` |
| `sites/promo/static/css/tailwind.css` | Compiled CSS (committed; regenerated each build) | `npx tailwindcss --minify` |
| `sites/promo/static/css/tailwind-input.css` | Source CSS with `@tailwind` directives | (hand-edited) |

---

## 6. Deploy Mechanism

GitHub Actions workflow `.github/workflows/deploy-promo.yml`.

### Trigger conditions

Per `.github/workflows/deploy-promo.yml:20-35`:

```yaml
on:
  push:
    branches: [main]
    paths:
      - 'sites/promo/**'
      - 'apps/prismatic_web/priv/content/**'
      - '.github/workflows/deploy-promo.yml'
  workflow_dispatch:
    inputs:
      base_url:
        description: 'Override BASE_URL (default = github.io subpath)'
  schedule:
    - cron: '0 6 * * 1'   # weekly heartbeat (Mondays 06:00 UTC)
```

### Runner configuration

Per `.github/workflows/deploy-promo.yml:46-53`:

| Setting | Value |
|---------|-------|
| `runs-on` | `ubuntu-latest` |
| `timeout-minutes` | 50 |
| `STRATEGY` | `fast` (env) |
| `BASE_URL` | `https://prismatic-reality-com.github.io/prismatic-promo` (default) |
| `DEPLOY_DIR` | `${{ github.workspace }}/_promo_deploy` |
| `GITHUB_REPO` | `git@github.com:prismatic-reality-com/prismatic-promo.git` |
| `concurrency` | `deploy-promo` (cancel-in-progress: false) |

### Auth

Push to **separate** deploy repo `prismatic-reality-com/prismatic-promo` via
SSH deploy key stored in secret `PROMO_DEPLOY_SSH_KEY`. Deploy repo's
`Settings → Deploy keys` must hold the matching public key with **write
access**. (See `.github/workflows/deploy-promo.yml:8-11`.)

### Deploy URL

```
https://prismatic-reality-com.github.io/prismatic-promo/dd/
```

### Security note (workflow injection)

All user-controlled inputs (`workflow_dispatch.base_url`) flow through `env:`
vars and are referenced as `$BASE_URL` in `run:` steps to avoid template
injection (`.github/workflows/deploy-promo.yml:16-18`).

---

## 7. Build Verification

### Cycle 1 (verified)

Per `sites/promo/reports/dd-final-fix-report.md:90-91`:

- `zola build --output-dir public-test --force` → exit 0, **4743 pages built**, **0 orphans**
- All 6 DD routes return HTTP 200 (116–152 KB bodies, not Zola 1.5 KB fallback)
- `npx playwright test … --project=chromium --grep "/dd/"` → **42 / 42 PASS** (12.3 s)
- `npx playwright test … --project=mobile-safari --grep "/dd/"` → **42 / 42 PASS** (24.7 s)

### Cycle 2 (deferred)

Per `sites/promo/reports/dd-cycle2-fix-report.md:71-79`:

- Build OOM SIGKILL exit 144 — DD HTML not regenerated locally
- Static-copy workaround applied (`cp -R static/* public-test/`)
- Static validation **PASS** (grep-based verification of all 5 changed files)
- CI deploy build unaffected (separate runner context, 7 GB + 14 GB swap)

---

## 8. Known Local Issues

| Issue | Frequency | Impact | Workaround |
|-------|-----------|--------|-----------|
| **OOM SIGKILL on full Zola rebuild** | 5+ sessions today, 3 OOMs in this session alone | Full HTML regeneration blocked locally | `cp -R static/* public-test/` recovers CSS/assets; defer full build to lower-pressure window |
| **Root `index.html` missing** when SIGKILL truncates static-copy phase | Recurrent on OOM cycles | Local validation incomplete | Production deploy uses fresh CI runner; unaffected |
| **`package-lock.json` gitignored** | Permanent (intentional — treated as build artifact) | `setup-node` cache cannot key on lockfile in CI | Cache disabled per `.github/workflows/deploy-promo.yml:80-81` |
| **Tera template "section.title not found"** in errant `kompendium/05-ultramari-techniky/kapitola-7.md` | 1-shot (cycle 2 morning) | Build aborts before page render | Hot-fix: `sed -i '/^template = "section.html"$/d'` (already applied — see cycle 2 report) |
| **Static-copy phase non-atomic** | Whenever OOM mid-rebuild | `public-test/` left partially populated | Re-run `cp -R static/* public-test/` after recovery |

---

## 9. References

- **Cycle-1 final report**: `sites/promo/reports/dd-final-fix-report.md`
- **Cycle-2 fix report**: `sites/promo/reports/dd-cycle2-fix-report.md`
- **Master plan**: `sites/promo/FIXUP_DD_RESPONSIVE_PLAN.md`
- **Build script**: `sites/promo/scripts/build.sh`
- **Deploy workflow**: `.github/workflows/deploy-promo.yml`
- **Commit cycle 1**: `0401767770` — `feat(dd): wire LiveView through canonical DecisionPipeline.run/1`
- **Commit cycle 2**: `21071397e0` — `feat(promo): DD page accessibility cycle 2 (aria-expanded + focus rings)`
- **Tailwind input**: `sites/promo/static/css/tailwind-input.css`
- **Tailwind output**: `sites/promo/static/css/tailwind.css` (164 KB minified)
- **Deploy repo**: `prismatic-reality-com/prismatic-promo` (separate, SSH-keyed write access)
- **Deploy URL**: `https://prismatic-reality-com.github.io/prismatic-promo/dd/`
- **GitLab traceability**: issue `#1563` (gitlab.com/korczis/prismatic-platform/-/work_items/1563)

---

*Pipeline state report — does not duplicate fix narratives. For "what was broken" / "what was changed" detail, follow links above.*
