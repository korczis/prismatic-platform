# GitHub Pages Deployment - Setup & Configuration Guide

> **Version**: 1.0.0 | **Updated**: 2026-06-15 | **Status**: Production Ready

## Quick Start (5 Minutes)

If you just want to deploy the site immediately:

```bash
# 1. Ensure deploy secret is configured
gh secret list --repo korczis/prismatic-platform | grep PROMO_DEPLOY

# 2. Trigger deployment
gh workflow run deploy-promo.yml \
  --repo korczis/prismatic-platform

# 3. Watch progress
gh run watch --repo korczis/prismatic-platform

# 4. Verify
curl https://prismatic-reality-com.github.io/prismatic-promo/
```

## Complete Setup Guide

### Prerequisites

**Local Development**:
- Git (with GitHub CLI)
- Node.js 20+ (for npm)
- Zola 0.22.1+ (static site generator)
- Bash 4+

**GitHub Setup**:
- GitHub account with admin access to `korczis/prismatic-platform`
- GitHub account with admin access to `prismatic-reality-com/prismatic-promo` (deploy repo)

### Step 1: Create Deploy Repository

The deploy repository holds the compiled static site (separate from source).

```bash
# A. Create empty repository on GitHub
# https://github.com/new
# Name: prismatic-promo
# Description: Compiled site for GitHub Pages
# Visibility: Public (required for free GitHub Pages)
# Skip "Initialize with README"

# B. Clone and configure
git clone git@github.com:prismatic-reality-com/prismatic-promo.git
cd prismatic-promo

# C. Create initial commit (required for GitHub Pages)
echo "# Prismatic Promo" > README.md
echo "Built by CI/CD. See korczis/prismatic-platform for source." >> README.md
git add README.md
git commit -m "init: github pages repository"
git push origin main

# D. Configure GitHub Pages
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
# Source: Deploy from a branch
# Branch: main
# Folder: / (root)
```

### Step 2: Create Deploy Credentials

Choose ONE authentication method:

#### Option A: Fine-Grained Personal Access Token (Recommended)

```bash
# 1. Create token
# https://github.com/settings/personal-access-tokens/new
# 
# Settings:
#   Token name: Prismatic Promo CI/CD
#   Expiration: 90 days
#   Resource owner: prismatic-reality-com
#   Repository access: Only select repositories
#   Select repositories: prismatic-promo
#   Repository permissions:
#     - Contents: Read and write
#
# (Copy the token)

# 2. Store in source repo
gh secret set PROMO_DEPLOY_PAT \
  --repo korczis/prismatic-platform \
  <<< "github_pat_..."

# 3. Verify
gh secret list --repo korczis/prismatic-platform | grep PROMO
```

#### Option B: SSH Deploy Key

```bash
# 1. Generate key pair
ssh-keygen -t ed25519 -f ~/.ssh/promo_deploy -C "promo-ci" -N ''

# 2. Add public key to deploy repo
# https://github.com/prismatic-reality-com/prismatic-promo/settings/keys/new
# 
# Settings:
#   Title: GitHub Actions CI/CD
#   Key: (paste content of ~/.ssh/promo_deploy.pub)
#   ☑ Allow write access

# 3. Store private key as secret
gh secret set PROMO_DEPLOY_SSH_KEY \
  --repo korczis/prismatic-platform \
  < ~/.ssh/promo_deploy

# 4. Secure local copy
rm ~/.ssh/promo_deploy ~/.ssh/promo_deploy.pub
```

### Step 3: Configure Workflow Secrets

Verify secrets are present in source repo:

```bash
# List secrets
gh secret list --repo korczis/prismatic-platform | grep -i promo

# Expected output (one of):
#  PROMO_DEPLOY_PAT
#  PROMO_DEPLOY_SSH_KEY

# If missing, run Step 2 again
```

### Step 4: Configure GitHub Pages Settings

For the **deploy repository** (`prismatic-reality-com/prismatic-promo`):

```bash
# Web UI: https://github.com/prismatic-reality-com/prismatic-promo/settings/pages

# Settings:
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Build and deployment
#   Source: Deploy from a branch
#   Branch: main / (root)
#
# Custom domain: (optional)
#   Domain: prismatic-platform.com
#   ☑ Enforce HTTPS
#
# HTTPS: (should be automatic)
#   Your site is published at:
#   https://prismatic-reality-com.github.io/prismatic-promo/
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### Step 5: Configure Custom Domain (Optional)

If using custom domain like `prismatic-platform.com`:

#### A. DNS Setup

**Via CNAME** (for subdomain like `www.prismatic-platform.com`):

```
Registrar: [Your DNS provider]
Record type: CNAME
Name: www
Value: prismatic-reality-com.github.io
TTL: 300
```

**Via A Records** (for apex domain `prismatic-platform.com`):

```
Registrar: [Your DNS provider]
Record type: A
Name: @ (or empty)
Values:
  185.199.108.153
  185.199.109.153
  185.199.110.153
  185.199.111.153
TTL: 300
```

#### B. CNAME File in Repository

File already exists: `sites/promo/CNAME` with content:

```
prismatic-platform.com
```

This file is automatically copied to the deploy repository during builds.

#### C. Verify Setup

```bash
# Check DNS propagation
dig prismatic-platform.com
nslookup prismatic-platform.com

# Expected: points to GitHub Pages IPs or CNAME to .github.io domain

# Test SSL
curl -I https://prismatic-platform.com/

# Expected: HTTP 200 with valid TLS certificate
```

### Step 6: Initial Build & Deployment

Trigger the first deployment:

```bash
# 1. Ensure you're in source repo root
cd /path/to/prismatic-platform

# 2. Verify workflow file exists
ls -la .github/workflows/deploy-promo.yml

# 3. Trigger workflow
gh workflow run deploy-promo.yml

# 4. Monitor
gh run watch --repo korczis/prismatic-platform

# 5. Verify site is live
# Check: https://github.com/prismatic-reality-com/prismatic-promo
#   Should show deployed files
#
# Check: https://prismatic-reality-com.github.io/prismatic-promo/
#   Should display homepage

# 6. Run validation script
bash sites/promo/scripts/deployment-validation.sh
```

### Step 7: Configure Branch Protection (Optional but Recommended)

Prevent accidental deployments of broken code:

```bash
# Via GitHub Web UI:
# Settings → Branches → Add rule

# Branch name pattern: main

# ☑ Require a pull request before merging
#   ☑ Dismiss stale pull request approvals when new commits are pushed
#   ☑ Require approval from code owners
#
# ☑ Require status checks to pass before merging
#   (Select: GitHub Actions: deploy-promo)
#
# ☑ Require branches to be up to date before merging
#
# ☑ Include administrators
```

## Configuration Files

### Key Configuration Files

| File | Purpose | Customization |
|------|---------|---------------|
| `.github/workflows/deploy-promo.yml` | Deployment workflow | Base URL, timeout, memory limits |
| `sites/promo/config.toml` | Zola site config | Base URL, analytics, metadata |
| `sites/promo/package.json` | npm dependencies | Node packages, build scripts |
| `sites/promo/tailwind.config.js` | Tailwind CSS config | Colors, fonts, responsive breakpoints |
| `sites/promo/postcss.config.js` | PostCSS plugins | CSS processing pipeline |
| `sites/promo/CNAME` | Custom domain | Domain name for GitHub Pages |

### Base URL Configuration

The site can be deployed to different base URLs:

**GitHub Pages Subpath** (default):
```toml
# sites/promo/config.toml
base_url = "https://prismatic-reality-com.github.io/prismatic-promo"
deploy_target = "ghpages"
```

**Custom Domain**:
```toml
base_url = "https://prismatic-platform.com"
deploy_target = "fly"
```

**Change via Environment**:
```bash
# Build with different base URL
BASE_URL="https://custom-domain.com" \
  ./sites/promo/scripts/deploy-to-github-pages.sh

# Or in workflow (manual dispatch)
gh workflow run deploy-promo.yml \
  -f base_url=https://custom-domain.com
```

## File Structure

```
sites/promo/
├── .github/
│   └── [files for static site GitHub Pages setup, if any]
├── content/                          # Zola content (markdown)
│   ├── _index.md
│   ├── about/
│   ├── glossary/
│   ├── agents/
│   └── ...
├── templates/                        # Zola HTML templates
│   ├── base.html
│   ├── section.html
│   ├── page.html
│   ├── shortcodes/
│   └── macros/
├── static/                           # Static assets
│   ├── css/
│   │   ├── tailwind-input.css       # Tailwind source
│   │   └── tailwind.css             # Compiled (gitignored)
│   ├── js/
│   ├── images/
│   └── icons/
├── public/                           # Public assets (404.html, sitemap.xml, etc.)
│   ├── 404.html
│   ├── robots.txt
│   └── sitemap.xml
├── scripts/
│   ├── build.sh                     # Local build
│   ├── deploy-to-github-pages.sh    # Deploy script
│   ├── deployment-validation.sh     # Post-deploy check
│   └── ...
├── tests/                            # Test suites
├── config.toml                       # Zola configuration
├── package.json                      # npm configuration
├── tailwind.config.js                # Tailwind configuration
├── CNAME                             # Custom domain
├── DEPLOYMENT.md                     # Deployment docs
├── OPERATIONAL_RUNBOOK.md            # Operations guide
├── POST_DEPLOYMENT_CHECKLIST.md      # QA checklist
└── GITHUB_PAGES_SETUP.md             # This file
```

## Build Process Flow

```
┌─────────────────────────────────────────────┐
│ Push to main or manual workflow_dispatch    │
└────────────────┬────────────────────────────┘
                 │
                 ▼
         ┌─────────────────┐
         │ GitHub Actions  │ (automated)
         └────────┬────────┘
                  │
    ┌─────────────┼─────────────┐
    │             │             │
    ▼             ▼             ▼
┌────────┐  ┌──────────┐  ┌──────────┐
│Checkout│  │ Install  │  │ Install  │
│Source  │  │ Node 20  │  │ Zola     │
└────────┘  └──────────┘  └──────────┘
    │
    ▼
┌────────────────────────────┐
│ Build TailwindCSS          │
└─────────┬──────────────────┘
          │
          ▼
┌─────────────────────────────┐
│ Build site with Zola        │ (4300+ pages)
└─────────┬───────────────────┘
          │
    ┌─────┴──────┬──────────────┐
    │            │              │
    ▼            ▼              ▼
┌────────┐ ┌──────────┐ ┌──────────┐
│Internal│ │Subpath   │ │Smoke test│
│links   │ │links     │ │404s      │
│check   │ │verify    │ │(advisory)│
└────────┘ └──────────┘ └──────────┘
    │
    ▼
┌────────────────────────────────┐
│ Deploy to GitHub Pages         │
│ (git init → commit → push)      │
└─────────┬──────────────────────┘
          │
          ▼
┌────────────────────────────────┐
│ Verify live site responds      │
│ (curl with retry)              │
└─────────┬──────────────────────┘
          │
          ▼
    ┌─────────────┐
    │ SUCCESS ✓   │
    └─────────────┘
```

## Environment Variables

### Build Environment

| Variable | Purpose | Default | Override |
|----------|---------|---------|----------|
| `BASE_URL` | Site base URL | From config.toml | workflow_dispatch or env |
| `DEPLOY_DIR` | Build output directory | `/tmp/prismatic-promo-fresh` | Internal |
| `STRATEGY` | Build strategy | `fast` | Via script env |
| `ZOLA_TIMEOUT_SEC` | Zola build timeout | 1800 (30 min) | `.githooks/` gate |
| `ZOLA_MEM_LIMIT_MB` | Memory limit for Zola | 4096 | `.githooks/` gate |
| `RAYON_NUM_THREADS` | Parallel threads | 2 | Via RAYON env var |

### Setting Environment Variables

**In GitHub Actions Workflow**:
```yaml
env:
  BASE_URL: "https://custom-domain.com"
  ZOLA_MEM_LIMIT_MB: "2048"  # Reduce if OOM
```

**In Deployment Script**:
```bash
BASE_URL="https://custom.com" \
ZOLA_MEM_LIMIT_MB=2048 \
  ./scripts/deploy-to-github-pages.sh
```

**In Local Shell**:
```bash
export BASE_URL="https://local.test"
export ZOLA_TIMEOUT_SEC=600
./scripts/deploy-to-github-pages.sh
```

## Performance Tuning

### Optimize Build Time

**Reduce Content**:
```bash
# Check content file count
find sites/promo/content -name "*.md" | wc -l

# If > 5000, consider archiving old posts
mkdir -p content/archive
mv content/posts/2024* content/archive/
```

**Optimize Images**:
```bash
# Check for large images
find sites/promo/static/images -type f -exec ls -lh {} \; | awk '{print $5 "\t" $NF}' | sort -rh | head -10

# Compress PNGs
find . -name "*.png" -exec pngquant --ext .png --force 256 {} \;

# Compress JPEGs
find . -name "*.jpg" -exec jpegoptim --size=250 {} \;
```

**Reduce CSS**:
```bash
# Check Tailwind output
ls -lh sites/promo/static/css/tailwind.css
# Target: < 150 KB

# Review Tailwind config for unused plugins
# Remove unnecessary font weights, colors, etc.
```

### Optimize Runtime Performance

**Compress Assets**:
```bash
# GitHub Pages automatically gzips, but you can pre-compress
find public -type f \( -name "*.js" -o -name "*.css" -o -name "*.html" \) \
  -exec gzip -k9 {} \;
```

**Lazy Load Images**:
```html
<!-- In Zola templates -->
<img loading="lazy" src="..." alt="...">
```

**Optimize JavaScript**:
```bash
# Check script sizes
wc -l sites/promo/static/js/*.js | tail -1

# Remove unused scripts
# Consider async/defer attributes
```

## Monitoring & Alerts

### Set Up Alerts

**GitHub Actions Notifications**:
- Visit: https://github.com/korczis/prismatic-platform/actions
- Click "..." → "Notifications preferences"
- Choose: Email on failed workflow runs

**Uptime Monitoring** (UptimeRobot):
```
https://uptimerobot.com/
Create monitor:
  URL: https://prismatic-reality-com.github.io/prismatic-promo/
  Interval: 5 minutes
  Alert email: ops@example.com
```

**Performance Monitoring**:
```bash
# Add to weekly cron
# Monitors Core Web Vitals via PageSpeed Insights API
curl -s "https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=https://prismatic-reality-com.github.io/prismatic-promo/" | jq '.lighthouseResult.audits'
```

## Troubleshooting

### Site Not Updating After Push

```bash
# 1. Verify workflow ran
gh run list --repo korczis/prismatic-platform --limit 3

# 2. Check workflow logs
gh run view <run-id> --log | tail -50

# 3. If deployment succeeded, wait for CDN (5-10 min)

# 4. Hard refresh browser cache
# Ctrl+Shift+R (Windows) or Cmd+Shift+R (Mac)

# 5. Check GitHub Pages settings
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
```

### Build Fails with Memory Error

```bash
# 1. Reduce memory limit in workflow
ZOLA_MEM_LIMIT_MB=2048 ./deploy-to-github-pages.sh

# 2. Reduce parallel threads
RAYON_NUM_THREADS=1 ./deploy-to-github-pages.sh

# 3. Reduce content (see Performance Tuning)
```

### Custom Domain Not Working

```bash
# 1. Verify CNAME file
cat sites/promo/CNAME

# 2. Check DNS
dig prismatic-platform.com
nslookup www.prismatic-platform.com

# 3. Check GitHub Pages settings
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
# Custom domain should be set and HTTPS enforced

# 4. Verify file in deploy repo
git -C /path/to/deploy-repo show HEAD:CNAME
```

## Next Steps

1. ✅ Complete all setup steps above
2. ✅ Run initial deployment: `gh workflow run deploy-promo.yml`
3. ✅ Verify site is live at GitHub Pages URL
4. ✅ Read [DEPLOYMENT.md](./DEPLOYMENT.md) for detailed workflows
5. ✅ Read [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md) for daily operations
6. ✅ Set up monitoring and alerts
7. ✅ Train team on deployment procedures

## Support

- **Deployment Issues**: Check [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md) Troubleshooting section
- **GitHub Pages Docs**: https://docs.github.com/en/pages
- **Zola Docs**: https://www.getzola.org/documentation/
- **GitHub Actions Help**: https://github.com/actions

---

**Version**: 1.0.0 | **Last Updated**: 2026-06-15
**Maintainer**: Prismatic Platform Team
