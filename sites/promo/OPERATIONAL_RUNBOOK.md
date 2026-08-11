# GitHub Pages Deployment - Operational Runbook

> **Purpose**: Step-by-step procedures for deploying, monitoring, and troubleshooting the Prismatic Platform promotional site.
> **Audience**: DevOps engineers, site maintainers, incident responders
> **Last Updated**: 2026-06-15 | **Version**: 1.0.0

## Table of Contents

1. [Daily Operations](#daily-operations)
2. [Deployment Procedures](#deployment-procedures)
3. [Monitoring & Health Checks](#monitoring--health-checks)
4. [Incident Response](#incident-response)
5. [Maintenance Tasks](#maintenance-tasks)
6. [Troubleshooting Guide](#troubleshooting-guide)

---

## Daily Operations

### Morning Health Check (5 minutes)

Perform this check each morning to catch issues early.

```bash
#!/bin/bash
# Daily health check script

BASE_URL="https://prismatic-reality-com.github.io/prismatic-promo"

echo "📋 Daily Health Check - $(date)"
echo ""

# 1. Homepage responds
echo -n "1. Homepage: "
if curl -s -f "$BASE_URL/" -o /dev/null; then
    echo "✓ OK"
else
    echo "✗ FAILED"
fi

# 2. Critical pages
echo -n "2. About page: "
if curl -s -f "$BASE_URL/about/" -o /dev/null; then
    echo "✓ OK"
else
    echo "✗ FAILED"
fi

# 3. SEO files
echo -n "3. robots.txt: "
if curl -s -f "$BASE_URL/robots.txt" -o /dev/null; then
    echo "✓ OK"
else
    echo "✗ FAILED"
fi

# 4. Recent builds
echo ""
echo "📊 Recent Deployments:"
curl -s "https://api.github.com/repos/korczis/prismatic-platform/actions/workflows/deploy-promo.yml/runs?per_page=3" | \
  jq -r '.workflow_runs[] | "\(.conclusion) - \(.name) (\(.created_at | split("T")[0]))"'
```

### Weekly Metrics Review

Review deployment metrics weekly (usually Monday):

```bash
# Extract timing from last build
curl -s \
  "https://github.com/korczis/prismatic-platform/actions/workflows/deploy-promo.yml/runs?page=1" \
  | grep -oP 'Completed in \K[^<]+' | head -3

# Compare against SLA
# Expected: 350-450 seconds total
```

---

## Deployment Procedures

### Standard Deployment (Automatic)

**Trigger**: Push to `main` branch with changes in:
- `sites/promo/**`
- `apps/prismatic_web/priv/content/**`

**Workflow**:
1. GitHub Actions automatically runs `deploy-promo.yml`
2. Builds site with Zola + TailwindCSS
3. Tests internal links
4. Pushes to GitHub Pages
5. Verifies live site responds
6. Posts summary to Actions UI

**Monitoring**:
```bash
# Watch workflow progress
gh run watch \
  --repo korczis/prismatic-platform \
  --exit-status

# Or open in browser:
# https://github.com/korczis/prismatic-platform/actions/workflows/deploy-promo.yml
```

### Manual Deployment (Scheduled/Testing)

For planned deployments or testing:

```bash
# Trigger workflow with custom parameters
gh workflow run deploy-promo.yml \
  --repo korczis/prismatic-platform \
  -f base_url=https://prismatic-reality-com.github.io/prismatic-promo

# Watch progress
gh run list \
  --repo korczis/prismatic-platform \
  --workflow deploy-promo.yml \
  --limit 1 \
  -v

# View job logs
gh run view <run-id> \
  --repo korczis/prismatic-platform
```

### Hotfix Deployment

For urgent changes:

```bash
# 1. Create hotfix branch
git checkout main
git pull origin main
git checkout -b hotfix/urgent-fix

# 2. Make minimal changes
vim sites/promo/content/section.md
# (fix critical issue)

# 3. Commit and push
git commit -m "fix(promo): urgent fix description"
git push origin hotfix/urgent-fix

# 4. Create PR and merge to main
gh pr create --head hotfix/urgent-fix --base main --fill
gh pr merge <pr-number> --squash --auto

# 5. Monitor automatic deployment
gh run list --repo korczis/prismatic-platform --limit 1 -v

# 6. Verify fix live
curl https://prismatic-reality-com.github.io/prismatic-promo/ | grep "fix content"
```

---

## Monitoring & Health Checks

### GitHub Actions Monitoring

```bash
# List recent runs
gh run list \
  --repo korczis/prismatic-platform \
  --workflow deploy-promo.yml \
  --limit 10

# Output format:
#   STATUS  TITLE              BRANCH  EVENT  ELAPSED
#   ✓       Deploy Promo...    main    push   6m32s
#   ✓       Deploy Promo...    main    push   5m48s
#   ✗       Deploy Promo...    main    push   2m19s
```

### Build Timing Trends

```bash
# Download timing reports from last 10 builds
for i in {1..10}; do
  gh run download \
    --repo korczis/prismatic-platform \
    --dir "timing-$i" \
    --pattern "promo-build-timing-*" 2>/dev/null || true
done

# Analyze timing JSON
jq '.summary.total_duration_seconds' timing-*/promo-build-timing-*.json | sort -n
```

### Live Site Monitoring

```bash
# Automated health check
bash sites/promo/scripts/deployment-validation.sh

# Manual verification
# 1. Homepage loads
curl -I https://prismatic-reality-com.github.io/prismatic-promo/

# 2. Critical pages respond
for page in "/" "/about/" "/lab/" "/architecture/"; do
  curl -s -o /dev/null -w "[$page] %{http_code}\n" \
    "https://prismatic-reality-com.github.io/prismatic-promo$page"
done

# 3. Assets load
curl -s https://prismatic-reality-com.github.io/prismatic-promo/ | \
  grep -oP '(src|href)="\K[^"]+' | \
  head -5
```

### Uptime Monitoring Setup

Consider setting up automated monitoring:

**Option 1: UptimeRobot (Free Tier)**
```
Check URL: https://prismatic-reality-com.github.io/prismatic-promo/
Interval: 5 minutes
Alert email: ops@example.com
```

**Option 2: GitHub Status Check**
```bash
# Create scheduled workflow to check uptime
.github/workflows/site-uptime-check.yml

on:
  schedule:
    - cron: '*/5 * * * *'  # Every 5 minutes

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - name: Check site
        run: |
          curl -f https://prismatic-reality-com.github.io/prismatic-promo/ || exit 1
```

---

## Incident Response

### SEP 1: Site Down / 404 Errors

**Severity**: P1 - Critical

**Detection**: Automated uptime monitor OR manual report

**Immediate Actions** (0-5 min):

```bash
# 1. Verify problem
curl -I https://prismatic-reality-com.github.io/prismatic-promo/
# Expected: HTTP 200

# 2. Check GitHub Pages status
# https://www.githubstatus.com/

# 3. Check recent deployments
gh run list --repo korczis/prismatic-platform --limit 3
```

**If recent deployment failed**:

```bash
# 4. View failure logs
gh run view <failed-run-id> --log

# 5. Identify failure stage (see logs)
# Common issues:
#   - "Verify deploy secret" → Missing PROMO_DEPLOY_PAT/SSH_KEY
#   - "Zola check failed" → Broken internal links
#   - "Subpath verification failed" → base_url mismatch
#   - Timeout → CDN propagation delay (wait 5 min, retry)
```

**Rollback if Needed** (5-10 min):

```bash
# 1. SSH to deploy repo
cd /tmp/prismatic-promo-deploy
git clone git@github.com:prismatic-reality-com/prismatic-promo.git

# 2. Find last known-good commit
git log --oneline | grep "deploy:" | head -5

# 3. Reset to previous version
git reset --hard <previous-sha>
git push origin main --force-with-lease

# 4. Verify
curl -I https://prismatic-reality-com.github.io/prismatic-promo/
# Should return 200 within 2-5 minutes
```

**Root Cause Analysis** (After incident):

```bash
# 1. Review deployment logs
gh run view <failed-run-id> --log > incident.log

# 2. Check source repo state at time of failure
git log --oneline -5

# 3. Identify what changed
git diff <last-good-sha> <failed-sha>

# 4. File incident report
# Include: timestamp, error messages, resolution, prevention measures
```

### SEP 2: Broken Links After Deployment

**Severity**: P2 - High

**Detection**: Manual report OR link checker

**Actions**:

```bash
# 1. Identify broken links
# Run Zola link check locally
cd sites/promo
zola check --skip-external-links

# 2. Fix broken references in content
# Common issues:
#   - Using /section/slug/ instead of @/section/slug.md
#   - Stale links to deleted pages
#   - Typos in anchor IDs

# 3. Commit fix
git commit -m "fix(promo): correct broken internal links"
git push origin main

# 4. Verify deployment
gh run list --limit 1
```

### SEP 3: Performance Degradation

**Severity**: P3 - Medium

**Symptoms**: Load time > 5 seconds, high CPU/memory

**Causes & Fixes**:

```bash
# 1. Check build timing
cat sites/promo/scripts/last_build_timing.json | jq '.'

# Expected ranges:
#   asset-build: 15-30s
#   static-site-build: 90-150s
#   deploy-publish: 20-30s
#   total: 350-450s

# 2. If asset build slow: check TailwindCSS
cd sites/promo
time npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify

# 3. If Zola build slow: check file count
find content -name "*.md" | wc -l  # Target: < 5000

# 4. Check for large assets
du -sh public/

# 5. Identify problem and file issue
# Usually: network slowness, runner load, or content explosion
```

---

## Maintenance Tasks

### Weekly Tasks

**Monday 9 AM UTC**:

```bash
# 1. Review build metrics
echo "Reviewing last week's builds..."
gh run list \
  --repo korczis/prismatic-platform \
  --workflow deploy-promo.yml \
  --limit 20 \
  --json status,conclusion,createdAt,durationMinutes

# 2. Check for failed deployments
# (automated workflow does this too)

# 3. Review any GitHub issues
gh issue list --repo korczis/prismatic-platform --label "promo"

# 4. Verify uptime monitor is operational
# (manual check of UptimeRobot / monitoring service)
```

**Wednesday 2 PM UTC**:

```bash
# Run comprehensive validation
bash sites/promo/scripts/deployment-validation.sh

# Check external links (if link checker available)
# linkchecker --timeout=10 https://prismatic-reality-com.github.io/prismatic-promo/
```

### Monthly Tasks

**First Monday of month**:

```bash
# 1. Audit GitHub Pages settings
# Visit: https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
# Verify:
#   - Build source: Deploy from a branch
#   - Branch: main
#   - Folder: / (root)
#   - HTTPS: Enforced
#   - Domain: prismatic-platform.com

# 2. Review deployment secrets
gh secret list --repo korczis/prismatic-platform | grep PROMO
# Should show:
#   PROMO_DEPLOY_PAT or PROMO_DEPLOY_SSH_KEY

# 3. Check PAT expiration
# Log in to GitHub Settings → Personal access tokens
# Verify PROMO_DEPLOY_PAT expires > 30 days away
# If < 30 days, create new PAT and update secret

# 4. Review content statistics
gh api repos/korczis/prismatic-platform/stats/code_frequency | jq '.'

# 5. Audit unused workflows
ls .github/workflows/ | wc -l
```

### Content Updates

When updating content:

```bash
# 1. Create feature branch
git checkout -b feat/promo-content-update

# 2. Edit content
vim sites/promo/content/section/page.md

# 3. Test locally
cd sites/promo
./scripts/build.sh

# 4. Browse locally
npx serve public

# 5. Commit changes
git commit -m "feat(promo): update content"

# 6. Create PR
git push origin feat/promo-content-update
gh pr create --fill

# 7. Automatic deployment on merge
# (workflow triggers automatically)
```

---

## Troubleshooting Guide

### Build Fails: "Verify deploy secret configured"

```bash
# 1. Check secret exists
gh secret list --repo korczis/prismatic-platform | grep PROMO_DEPLOY

# 2. If missing, create new PAT
# https://github.com/settings/personal-access-tokens/new
# Select: prismatic-platform repo, Contents read+write

# 3. Add secret
gh secret set PROMO_DEPLOY_PAT \
  --repo korczis/prismatic-platform \
  <<< "github_pat_xxx..."

# 4. Retry deployment
gh workflow run deploy-promo.yml --repo korczis/prismatic-platform
```

### Build Fails: "Zola check - broken internal links"

```bash
# 1. Run zola check locally
cd sites/promo
zola check --skip-external-links

# 2. Review output for specific broken links
# Example output:
#   Error: Invalid internal link: /section/slug/
#   Found in: content/other/page.md

# 3. Fix links (use @/section/slug.md format)
vim content/other/page.md
# Change: [Link](/section/slug/)
# To:     [Link](@/section/slug.md)

# 4. Verify fix
zola check --skip-external-links

# 5. Commit and push
git commit -m "fix(promo): correct internal links"
git push origin main
```

### Deploy Completes but Site Shows 404

```bash
# 1. Wait 5 minutes (CDN propagation)
sleep 300

# 2. Verify site responds
curl -I https://prismatic-reality-com.github.io/prismatic-promo/

# 3. Check GitHub Pages settings
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages

# 4. Verify CNAME record
dig prismatic-reality-com.github.io
dig prismatic-platform.com

# 5. Clear browser cache
# Hard refresh: Ctrl+Shift+R (Windows) or Cmd+Shift+R (Mac)

# 6. If still broken, check deploy repo
git clone git@github.com:prismatic-reality-com/prismatic-promo.git
ls -la index.html  # Should exist
```

### Site Loads but Styling Broken

```bash
# 1. Check CSS file size
curl -I https://prismatic-reality-com.github.io/prismatic-promo/css/tailwind.css
# Expected: ~139 KB

# 2. Verify TailwindCSS built correctly
cd sites/promo
npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify

# 3. Check for CSS errors
tail static/css/tailwind.css | head -20

# 4. Rebuild and redeploy
git commit -m "fix(promo): rebuild CSS"
git push origin main

# 5. If using custom config:
# Check postcss.config.js and tailwind.config.js
```

### Slow Build Times

```bash
# 1. Check runner resources
# (visible in GitHub Actions logs)

# 2. Identify slow stage
cat sites/promo/scripts/last_build_timing.json | jq '.stages'

# 3. If Zola slow:
#    - Check RAYON_NUM_THREADS (reduce if OOM)
#    - Check content file count
#    - Look for large images in content

# 4. If npm install slow:
#    - Use --prefer-offline flag (already in workflow)
#    - Consider using npm ci with lockfile

# 5. If TailwindCSS slow:
#    - Reduce content glob patterns
#    - Check for unused plugins
```

### GitHub Pages Not Updating

```bash
# 1. Verify commit was pushed
git -C /path/to/deploy-repo log --oneline | head -3

# 2. Check deploy repo branch
git -C /path/to/deploy-repo branch -vv

# 3. Verify GitHub Pages configuration
# https://github.com/prismatic-reality-com/prismatic-promo/settings/pages
# Should show: "Your site is published at..."

# 4. Force rebuild
git -C /path/to/deploy-repo commit --allow-empty -m "trigger rebuild"
git -C /path/to/deploy-repo push origin main

# 5. Check for rate limiting
# If many force pushes in short time, GitHub may throttle

# 6. As last resort: touch and recommit
touch index.html
git add .
git commit -m "rebuild"
git push origin main --force-with-lease
```

---

## Emergency Procedures

### Complete Site Rollback

For severe issues requiring immediate rollback:

```bash
# 1. Identify last known-good commit
git -C deploy-repo log --oneline | grep "deploy:" | head -1
# Take the SHA from this commit

# 2. Reset to previous version
git -C deploy-repo reset --hard <previous-sha>
git -C deploy-repo push origin main --force-with-lease

# 3. Verify immediately
curl -I https://prismatic-reality-com.github.io/prismatic-promo/

# 4. File incident report
# Include: issue description, rollback time, next steps

# 5. Create hotfix branch
git checkout -b hotfix/rollback-recovery
# (implement permanent fix here)

# 6. Test and redeploy
git push origin hotfix/rollback-recovery
# ... merge to main
```

### DNS Failover (If Custom Domain)

```bash
# 1. Update DNS to use GitHub Pages IP
# https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site

# Standard GitHub Pages IPs:
#   185.199.108.153
#   185.199.109.153
#   185.199.110.153
#   185.199.111.153

# 2. Or fallback to github.io subdomain
# https://prismatic-reality-com.github.io/prismatic-promo/

# 3. Update base_url if needed
# In deploy workflow or config.toml
```

---

## Contact & Escalation

**Primary Contact**: DevOps Team
- Slack: #deployments
- Email: ops@example.com

**Escalation Path**:
1. Try troubleshooting steps in this runbook
2. Check GitHub status (https://www.githubstatus.com/)
3. File issue in GitHub (include runbook step you reached)
4. Contact primary team member on call
5. Escalate to team lead if needed

**Status Page**: https://www.githubstatus.com/

---

**Version**: 1.0.0 | **Last Updated**: 2026-06-15 | **Maintainer**: Prismatic Platform DevOps
