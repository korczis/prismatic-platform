# DNS Setup - Prismatic Platform

**Last Updated**: 2026-02-01
**Domain**: `prismatic-platform.com`

---

## Overview

Tato konfigurace nastaví:
1. **API Subdomain**: `api.prismatic-platform.com` → Prismatic API (Fly.io)
2. **Root Domain**: `prismatic-platform.com` → Promo Site (GitHub Pages)

---

## DNS Configuration

### Option A: Cloudflare (Recommended)

Cloudflare podporuje ALIAS záznamy pro apex domain.

#### 1. API Subdomain (CNAME)

| Type | Name | Target | Proxy | TTL |
|------|------|--------|-------|-----|
| **CNAME** | `api` | `prismatic-api.fly.dev` | ❌ DNS only | Auto |

**Cloudflare UI:**
```
DNS → Add record
Type: CNAME
Name: api
Target: prismatic-api.fly.dev
Proxy status: DNS only (gray cloud icon)
TTL: Auto
```

#### 2. Root Domain (ALIAS/CNAME Flattening)

| Type | Name | Target | Proxy | TTL |
|------|------|--------|-------|-----|
| **CNAME** | `@` | `korczis.github.io` | ✅ Proxied | Auto |

**Cloudflare UI:**
```
DNS → Add record
Type: CNAME
Name: @ (root)
Target: korczis.github.io
Proxy status: Proxied (orange cloud icon)
TTL: Auto
```

**Important**: Cloudflare automatically flattens CNAME at root to A records.

---

### Option B: Standard DNS Provider (Route53, Namecheap, etc.)

Standard DNS providers **cannot** use CNAME for apex domain. Musíte použít A records.

#### 1. API Subdomain (CNAME)

| Type | Name | Target | TTL |
|------|------|--------|-----|
| **CNAME** | `api` | `prismatic-api.fly.dev` | 3600 |

**Example for Namecheap:**
```
Host: api
Type: CNAME Record
Value: prismatic-api.fly.dev
TTL: Automatic
```

**Example for Route53:**
```
Record name: api
Record type: CNAME
Value: prismatic-api.fly.dev
TTL: 300
```

#### 2. Root Domain (A Records for GitHub Pages)

GitHub Pages vyžaduje **4 A záznamy** pro apex domain:

| Type | Name | Target | TTL |
|------|------|--------|-----|
| **A** | `@` | `185.199.108.153` | 3600 |
| **A** | `@` | `185.199.109.153` | 3600 |
| **A** | `@` | `185.199.110.153` | 3600 |
| **A** | `@` | `185.199.111.153` | 3600 |

**Example for Namecheap:**
```
Host: @
Type: A Record
Value: 185.199.108.153
TTL: Automatic

(Repeat for all 4 IP addresses)
```

**Example for Route53:**
```
Record name: (leave blank for root)
Record type: A
Value: 185.199.108.153
TTL: 300

(Repeat for all 4 IP addresses)
```

---

## GitHub Pages Configuration

### 1. Add CNAME File to Repository

V repozitáři `korczis/prismatic-promo`:

```bash
echo "prismatic-platform.com" > CNAME
git add CNAME
git commit -m "Add custom domain CNAME"
git push
```

### 2. Configure Custom Domain in GitHub

1. Otevři https://github.com/korczis/prismatic-promo/settings/pages
2. V sekci **Custom domain** zadej: `prismatic-platform.com`
3. Klikni **Save**
4. Počkej ~5 minut na DNS propagaci
5. Zaškrtni **Enforce HTTPS** (po úspěšné DNS verifikaci)

---

## Fly.io SSL Certificate Setup

### API Subdomain

Po nastavení DNS záznamu:

```bash
# Create SSL certificate for API subdomain
fly certs create api.prismatic-platform.com --app prismatic-api

# Check certificate status
fly certs show api.prismatic-platform.com --app prismatic-api

# Wait for "Ready" status (can take 1-5 minutes)
```

**Expected output:**
```
The certificate for api.prismatic-platform.com has been issued.

Hostname                      = api.prismatic-platform.com
DNS Provider                  = cloudflare
Certificate Authority         = Let's Encrypt
Issued                        = <timestamp>
Status                        = Ready
```

---

## Verification Steps

### 1. Verify DNS Propagation

```bash
# Check API CNAME
dig api.prismatic-platform.com CNAME +short
# Expected: prismatic-api.fly.dev

# Check root domain (Cloudflare CNAME)
dig prismatic-platform.com CNAME +short
# Expected: korczis.github.io (if Cloudflare)

# Check root domain (Standard DNS A records)
dig prismatic-platform.com A +short
# Expected: 185.199.108.153, 185.199.109.153, 185.199.110.153, 185.199.111.153
```

### 2. Test API Endpoints

```bash
# Health check
curl https://api.prismatic-platform.com/api/v1/health

# Swagger UI (open in browser)
open https://api.prismatic-platform.com/api/swaggerui

# OpenAPI spec
curl https://api.prismatic-platform.com/api/openapi | jq '.openapi'
```

### 3. Test Promo Site

```bash
# Check root domain
curl -I https://prismatic-platform.com

# Should redirect to GitHub Pages
# Expected: HTTP 200 with GitHub Pages content
```

---

## Troubleshooting

### Issue: DNS not propagating

```bash
# Check DNS propagation globally
https://dnschecker.org/#A/prismatic-platform.com
https://dnschecker.org/#CNAME/api.prismatic-platform.com
```

### Issue: Fly.io certificate stuck

```bash
# Delete and recreate
fly certs delete api.prismatic-platform.com --app prismatic-api
fly certs create api.prismatic-platform.com --app prismatic-api
```

### Issue: GitHub Pages not working

1. Verify CNAME file exists in repository root
2. Check GitHub Pages settings: https://github.com/korczis/prismatic-promo/settings/pages
3. Wait 5-10 minutes for DNS propagation
4. Check GitHub Pages deployment logs

### Issue: Mixed content warnings

If promo site shows mixed content warnings:
1. Ensure all assets use HTTPS URLs
2. Enable "Enforce HTTPS" in GitHub Pages settings
3. Clear browser cache

---

## Complete Setup Checklist

### DNS Provider

- [ ] Add CNAME: `api` → `prismatic-api.fly.dev`
- [ ] Add A records for root domain (4x GitHub Pages IPs) **OR** CNAME `@` → `korczis.github.io` (Cloudflare only)

### GitHub Pages

- [ ] Add `CNAME` file to repository with `prismatic-platform.com`
- [ ] Configure custom domain in GitHub Pages settings
- [ ] Enable "Enforce HTTPS"

### Fly.io

- [ ] Run `fly certs create api.prismatic-platform.com --app prismatic-api`
- [ ] Verify certificate status is "Ready"

### Verification

- [ ] `dig api.prismatic-platform.com CNAME` returns `prismatic-api.fly.dev`
- [ ] `curl https://api.prismatic-platform.com/api/v1/health` works
- [ ] `https://api.prismatic-platform.com/api/swaggerui` loads in browser
- [ ] `https://prismatic-platform.com` loads promo site

---

## Production Deployment Flow

After DNS is configured:

```
Merge to main
    ↓
GitLab CI/CD runs
    ↓
deploy:api:staging (auto)
    - Deploys to prismatic-api-staging.fly.dev
    - Health checks pass
    ↓
deploy:api:production (auto)
    - Deploys to prismatic-api.fly.dev
    - Also accessible via api.prismatic-platform.com
    - SSL certificate auto-renews
```

---

## Reference

- **GitHub Pages IPs**: https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site#configuring-an-apex-domain
- **Fly.io Custom Domains**: https://fly.io/docs/networking/custom-domain/
- **Cloudflare CNAME Flattening**: https://developers.cloudflare.com/dns/cname-flattening/

---

**Generated**: 2026-02-01 | **By**: ARCHER SUPREME DNS Configuration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
