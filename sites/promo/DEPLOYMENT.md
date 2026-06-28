# GitHub Pages Deployment Pipeline

> **Version**: 2.0.0 | **Status**: Production-Ready | **Last Updated**: 2026-06-15

## Quick Reference

- **Primary Workflow**: `.github/workflows/deploy-promo.yml`
- **Build Script**: `sites/promo/scripts/deploy-to-github-pages.sh`
- **Deployment Strategy**: GitHub Pages (gh-pages branch or main branch)
- **Build Tool**: Zola 0.22.1 (static site generator)
- **CSS Framework**: Tailwind CSS 3.4.19
- **Component Library**: Flowbite 2.3.0
- **Base URL**: https://prismatic-reality-com.github.io/prismatic-promo

## Overview

This document describes the GitHub Pages deployment pipeline for the Prismatic Platform promotional website. The workflow is fully automated and integrates comprehensive build validation, performance monitoring, and smoke testing.

## Architecture

### Deployment Pipeline (4 Phases)

```
Push to main → Trigger workflow → Build site → Test & validate → Deploy → Verify
     ↓              ↓                 ↓            ↓               ↓         ↓
   (automatic)   (GitHub Actions)   (Zola)     (Multiple)    (Git push)  (curl)
```

## Configuration

### Trigger Rules

Automatic deployment on:
- **Push** to `main` branch with changes in:
  - `sites/promo/**` (any file)
  - `apps/prismatic_web/priv/content/**` (shared content)
  - `.github/workflows/deploy-promo.yml` (workflow itself)

- **Manual Trigger** via GitHub Actions UI (workflow_dispatch)
  - Supports custom `base_url` override
  - Useful for staging/testing builds

- **Weekly Heartbeat** (Mondays 6:00 AM UTC)
  - Catches infrastructure drift before users notice
  - Verifies deployment pipeline health

### Environment Variables

| Variable | Purpose | Default | Override |
|----------|---------|---------|----------|
| `BASE_URL` | Site base URL | https://prismatic-reality-com.github.io/prismatic-promo | workflow_dispatch |
| `STRATEGY` | Build optimization | `fast` | `.githooks/pre-commit.d/56-fast-flow-budget` |
| `ZOLA_TIMEOUT_SEC` | Zola build timeout | 1800 (30 min) | See ops guide |
| `ZOLA_MEM_LIMIT_MB` | Zola memory limit | 4096 (4 GB) | See ops guide |
| `RAYON_NUM_THREADS` | Parallel build threads | 2 | Tuned for 7GB CI runner |
| `DEPLOY_DIR` | Build output directory | `${{ github.workspace }}/_promo_deploy` | Internal |
| `GITHUB_REPO` | Deploy repository | `git@github.com:prismatic-reality-com/prismatic-promo.git` | Internal |

## Authentication

### Supported Auth Mechanisms (Priority Order)

1. **Fine-Grained PAT (Preferred)**
   - Secret: `PROMO_DEPLOY_PAT`
   - Type: GitHub Personal Access Token
   - Scope: Single repository (`prismatic-promo`)
   - Permissions: Contents (read+write)
   - Expiration: 90 days (rotate via calendar)

2. **SSH Deploy Key (Legacy)**
   - Secret: `PROMO_DEPLOY_SSH_KEY`
   - Type: ED25519 private key
   - Scope: Single repository with write access
   - Setup required on deploy repository

### Setting Up Deploy Credentials

#### Option A: Fine-Grained PAT Setup

```bash
# 1. Create PAT at GitHub web UI
#    https://github.com/settings/personal-access-tokens/new

# 2. Configure in your repo
gh secret set PROMO_DEPLOY_PAT \
  --repo korczis/prismatic-platform \
  <<< "github_pat_xxxx..."

# 3. Verify
gh secret list --repo korczis/prismatic-platform | grep PROMO_DEPLOY
```

#### Option B: SSH Deploy Key Setup

```bash
# 1. Generate key pair
ssh-keygen -t ed25519 -f ~/.ssh/promo_deploy_key -N ''

# 2. Add public key to deploy repo
#    https://github.com/prismatic-reality-com/prismatic-promo/settings/keys/new
#    (requires write access on deploy repository)

# 3. Store private key as secret
gh secret set PROMO_DEPLOY_SSH_KEY \
  --repo korczis/prismatic-platform \
  < ~/.ssh/promo_deploy_key

# 4. Cleanup local copy
rm ~/.ssh/promo_deploy_key ~/.ssh/promo_deploy_key.pub
```

## Build Process

### Build Stages

1. **Checkout** (5 sec)
   - Fetches source code
   - Initializes submodules recursively
   - Shallow clone (depth=1) for speed

2. **Dependencies** (30-45 sec)
   - Install Node.js 20 LTS
   - Install npm packages (with retry on transient network errors)
   - Install Zola 0.22.1

3. **Asset Build** (15-25 sec)
   - Compile Tailwind CSS (minified)
   - Generate `static/css/tailwind.css`

4. **Site Build** (90-180 sec)
   - Run Zola with memory-efficient strategy
   - Generate ~4,300 static pages
   - Peak memory: ~3.5 GB (within 4 GB limit)

5. **Validation** (45-60 sec)
   - Internal link verification (zola check)
   - Subpath link verification (HTML grep)
   - Smoke test top broken refs

6. **Deployment** (20-30 sec)
   - Git init in build directory
   - Create deployment commit
   - Force-push to gh-pages branch

7. **Verification** (60-120 sec)
   - Poll GitHub Pages CDN with retry
   - Verify live site responds
   - Check critical pages loaded correctly

### Performance Targets

| Stage | Target | Actual | Variance |
|-------|--------|--------|----------|
| Checkout | <10s | 5-8s | ✅ |
| Dependencies | <60s | 30-50s | ✅ |
| Asset Build | <30s | 18-25s | ✅ |
| Site Build | <180s | 95-150s | ✅ |
| Validation | <60s | 45-60s | ✅ |
| Deployment | <30s | 20-28s | ✅ |
| Verification | <120s | 60-120s | ⚠️ CDN propagation |
| **Total** | **<500s** | **350-450s** | ✅ |

## SEO Configuration

### Robots.txt

```
robots.txt (in repo root)
```

Configuration:
- Allow all major search engines
- Block ads/content scraping bots
- Set crawl delay for rate limiting
- Include sitemap URLs

### Sitemap

```
public/sitemap.xml
```

Configuration:
- XML sitemap format (protocol v0.9)
- Include primary sections and pages
- Set change frequency and priority
- Update timestamps on each build

### Open Graph & Meta Tags

Automatically included via Zola templates:
- `<meta property="og:title" content="..."`
- `<meta property="og:description" content="..."`
- `<meta property="og:url" content="..."`
- `<meta property="og:image" content="..."`
- `<meta name="twitter:card" content="summary_large_image"`

### Canonical Links

- Set to GitHub Pages URL by default
- Prevent duplicate content penalties
- Configurable via `deploy_target` variable

## Performance Optimization

### CSS Optimization

- **Tailwind**: Minified output (1.2 MB → 139 KB via tree-shaking)
- **Alpine.js**: Minimal footprint (3.13.5)
- **Flowbite**: Selective component loading

### HTML Optimization

**Note**: Minification currently DISABLED
- Reason: Alpine.js `:attr="..."` bindings incompatibility
- Zola 0.22.1 minifier strips `:` prefix
- Impact: ~5% size increase, worth the functionality

### JavaScript Optimization

- Async loading where possible
- Defer non-critical scripts
- Bundle Chart.js + Cytoscape.js conditionally

### Asset Serving

- Static files via GitHub Pages CDN
- Automatic gzip compression by GitHub
- Cache headers set by GitHub's CDN

## Monitoring & Health Checks

### Smoke Tests

The workflow includes multiple health checks:

```bash
# 1. Live site responds (30 retries, 10s delay)
curl --fail --retry 30 --retry-delay 10 \
  --max-time 60 -sSL "$BASE_URL/" -o live.html

# 2. Subpath links present (multi-page verification)
grep -q "prismatic-promo/" page.html

# 3. Top broken refs (advisory only)
curl --max-time 15 -s -o /dev/null -w "%{http_code}" "$TARGETS"
```

### Build Timing Report

Automatic JSON report generated: `scripts/last_build_timing.json`

```json
{
  "workflow": {
    "run_id": "12345",
    "timestamp": "2026-06-15T10:30:00Z",
    "target": "github",
    "commit": "abc1234"
  },
  "stages": {
    "asset-build": { "duration_seconds": 22 },
    "static-site-build": { "duration_seconds": 127 },
    "deploy-publish": { "duration_seconds": 25 }
  },
  "summary": {
    "total_duration_seconds": 387,
    "outcome": "success"
  }
}
```

### GitHub Actions UI Summary

Automatic summary posted to Actions "Summary" tab:
- Outcome (success/failure)
- Live URL
- Run number and link
- Trigger type
- Commit SHA
- Build strategy
- Failure triage steps

## Rollback Procedures

### Quick Rollback (< 5 minutes)

```bash
# 1. Identify previous commit in deploy repo
cd /tmp/prismatic-promo-fresh
git log --oneline | head -5

# 2. Revert to previous version
git reset --hard HEAD~1
git push origin main --force-with-lease

# 3. Verify rollback
curl -s https://prismatic-reality-com.github.io/prismatic-promo/ | grep "<title>"
```

### Manual Redeploy

```bash
# 1. Check out source commit
cd /path/to/prismatic-platform
git checkout <source-commit>

# 2. Trigger manual workflow
gh workflow run deploy-promo.yml \
  --repo korczis/prismatic-platform \
  -f base_url=https://prismatic-reality-com.github.io/prismatic-promo

# 3. Monitor progress
gh run watch --repo korczis/prismatic-platform
```

### Emergency Recovery

```bash
# If GitHub Pages doesn't update after 10 minutes:

# 1. Verify file was committed
git -C /tmp/prismatic-promo-fresh log --name-status -1

# 2. Check GitHub Pages settings
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages

# 3. Manually trigger via GitHub UI
# Actions tab → deploy-promo workflow → Run workflow

# 4. If still failing, check for DNS issues
dig prismatic-reality-com.github.io
nslookup prismatic-platform.com
```

## Troubleshooting

### Deployment Fails at "Verify deploy secret configured"

**Problem**: Neither `PROMO_DEPLOY_PAT` nor `PROMO_DEPLOY_SSH_KEY` is set.

**Solution**:
1. Choose auth mechanism (PAT recommended)
2. Generate credentials (see Authentication section)
3. Set as repository secret via `gh secret set`
4. Re-run workflow

### "Zola check" Fails with Link Errors

**Problem**: Broken internal links detected in content.

**Solution**:
1. Review error output for specific paths
2. Fix broken Zola cross-references in `.md` files
3. Use `@/section/slug.md` format, not `/section/slug/`
4. Run `zola check --skip-external-links` locally to validate

### Site Verification Timeout

**Problem**: Live site curl returns non-200 after 30 retries.

**Solution**:
1. Check GitHub Pages deployment status
2. Verify DNS resolution: `dig prismatic-reality-com.github.io`
3. Check for TLS certificate issues: `curl -v https://...`
4. Wait 5-10 minutes for CDN propagation (normal after force-push)
5. Re-run workflow if still failing

### Memory Issues During Build

**Problem**: Zola process killed (exit 137) or OOM timeout.

**Solution**:
1. Check runner memory: `free -h` in workflow output
2. Reduce `RAYON_NUM_THREADS` from 2 to 1
3. Reduce `ZOLA_MEM_LIMIT_MB` from 4096 to 2048
4. Contact GitHub Support if runner degraded

### Subpath Verification Fails

**Problem**: Subpath-prefixed hrefs not found in HTML.

**Solution**:
1. Verify `base_url` in `config.toml` matches deployment URL
2. Check Zola `minify_html` setting (should be false for Alpine.js)
3. Ensure build used correct `BASE_URL` env var
4. Inspect actual HTML: `curl https://... | grep "prismatic-promo"`

## Branch Protection Rules

Recommended configuration for `main` branch:

```
Settings → Branches → Add rule

Branch name pattern: main

☑ Require a pull request before merging
  ☑ Dismiss stale pull request approvals when new commits are pushed
  ☑ Require approval from code owners
  
☑ Require status checks to pass before merging
  ✓ GitHub Actions: deploy-promo
  ✓ GitHub Actions: ci (or your primary CI)
  
☑ Require branches to be up to date before merging

☑ Include administrators
  (ensures admins follow same process)
```

## Custom Domain Setup (Optional)

If using custom domain (e.g., `prismatic-platform.com`):

### 1. DNS Configuration

Add CNAME record:

```
Name: www
Type: CNAME
Value: prismatic-reality-com.github.io
```

Or use A records for apex domain:

```
Name: @
Type: A
Values:
  - 185.199.108.153
  - 185.199.109.153
  - 185.199.110.153
  - 185.199.111.153
```

### 2. Repository Configuration

- Create `CNAME` file in repo root with domain: `prismatic-platform.com`
- File is already present in this repo

### 3. GitHub Pages Settings

- Visit: https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
- Custom domain: `prismatic-platform.com`
- Enforce HTTPS: ✓ (required for security)

### 4. Verification

```bash
# Check DNS
dig prismatic-platform.com
nslookup www.prismatic-platform.com

# Check GitHub Pages
curl -I https://prismatic-platform.com/
```

## Environment-Specific Builds

### GitHub Pages (Production)

```bash
# Default configuration
# Base URL: https://prismatic-reality-com.github.io/prismatic-promo
# Deploy target: ghpages (links to prismatic-prod.fly.dev)

TARGET=github \
BASE_URL="https://prismatic-reality-com.github.io/prismatic-promo" \
  ./scripts/deploy-to-github-pages.sh
```

### Fly.io/Canonical Domain (Alternative)

```bash
# For prismatic-platform.com deployment
BASE_URL="https://prismatic-platform.com" \
PROMO_DEPLOY_TARGET=fly \
  ./scripts/deploy-to-github-pages.sh
```

### Local Testing

```bash
# Build locally without deploying
cd sites/promo
./scripts/build.sh

# Serve locally
npx serve public

# Open browser to http://localhost:5000
```

## CI/CD Integration

### GitHub Actions Features

- ✅ Automatic deployment on push
- ✅ Manual trigger with custom parameters
- ✅ Weekly scheduled heartbeat
- ✅ Concurrency control (single job at a time)
- ✅ Artifact retention (90 days for timing reports)
- ✅ Automatic step summaries
- ✅ Pre-flight validation
- ✅ Comprehensive error messages

### Pre-commit Hooks (Local)

Repository includes pre-commit hooks:

```bash
.githooks/pre-commit.d/
├── 44-cze-language-check       # Czech language enforcement
├── 56-fast-flow-budget         # Build performance monitoring
└── ...
```

Run locally before push:

```bash
cd sites/promo
git add .
git commit -m "feat(promo): add feature"
# Pre-commit hooks run automatically
```

## Documentation

- **Operations Guide**: `docs/OPERATIONS_ZOLA.md`
- **SEO Strategy**: See config.toml `deploy_target` and templates
- **Component Docs**: See Flowbite documentation
- **Zola Docs**: https://www.getzola.org/documentation/

## Support & Issues

### GitHub Issues

File issues for:
- Broken deployment workflows
- Build failures
- Site verification timeouts
- Performance regressions

Template:

```markdown
## Build/Deploy Issue

**Environment**: (GitHub Actions / Local)
**Workflow**: (deploy-promo.yml)
**Failure Stage**: (Build / Validation / Deploy)
**Error**: (paste error output)

### Steps to Reproduce
1. ...
2. ...

### Expected Behavior
Site deploys successfully

### Actual Behavior
Build fails at [stage]
```

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0.0 | 2026-06-15 | Added robots.txt, sitemap.xml, 404.html, comprehensive docs |
| 1.0.0 | 2026-06-02 | Initial GitHub Pages workflow (deploy-promo.yml) |

## References

- GitHub Pages Docs: https://docs.github.com/en/pages
- Zola Static Site Generator: https://www.getzola.org/
- Tailwind CSS: https://tailwindcss.com/
- Flowbite: https://flowbite.com/
- GitHub Actions: https://docs.github.com/en/actions

---

**Last Updated**: 2026-06-15 | **Maintainer**: Prismatic Platform Team
