# DNS Setup Instructions - GoDaddy

**Domain**: `prismatic-reality.com`
**DNS Provider**: GoDaddy
**Date**: 2026-02-02

---

## Required DNS Records

### 1. API Subdomain (CNAME Record)

| Type | Name | Value | TTL |
|------|------|-------|-----|
| **CNAME** | `api` | `prismatic-api.fly.dev` | 600 |

**Instructions:**
1. Log into GoDaddy: https://dcc.godaddy.com/manage/prismatic-reality.com/dns
2. Click **Add** button
3. Select **Type**: CNAME
4. **Name**: `api`
5. **Value**: `prismatic-api.fly.dev`
6. **TTL**: 600 seconds (or Custom)
7. Click **Save**

### 2. Root Domain (AAAA Record for IPv6)

| Type | Name | Value | TTL |
|------|------|-------|-----|
| **AAAA** | `@` | `2a09:8280:1::ce:6af7:0` | 600 |

**Instructions:**
1. In GoDaddy DNS Management
2. Click **Add** button
3. Select **Type**: AAAA
4. **Name**: `@` (or leave blank for root)
5. **Value**: `2a09:8280:1::ce:6af7:0`
6. **TTL**: 600 seconds
7. Click **Save**

---

## Verification Commands

After adding DNS records, wait 5-10 minutes for propagation, then verify:

```bash
# Check CNAME record
dig api.prismatic-reality.com CNAME +short
# Expected: prismatic-api.fly.dev

# Check AAAA record
dig prismatic-reality.com AAAA +short
# Expected: 2a09:8280:1::ce:6af7:0
```

---

## SSL Certificate Status

After DNS propagation, check SSL certificate:

```bash
fly certs show api.prismatic-reality.com --app prismatic-api
# Should show Status: Ready
```

---

## Current DNS Configuration

**Nameservers:**
- ns37.domaincontrol.com
- ns38.domaincontrol.com

**Existing Records** (to preserve):
- Check current GoDaddy DNS records before adding new ones
- Don't delete existing A records for `@` unless migrating fully to Fly.io

---

## Troubleshooting

### DNS Not Propagating

```bash
# Check globally
https://dnschecker.org/#CNAME/api.prismatic-reality.com
https://dnschecker.org/#AAAA/prismatic-reality.com
```

### SSL Certificate Not Ready

```bash
# Delete and recreate
fly certs delete api.prismatic-reality.com --app prismatic-api
fly certs create api.prismatic-reality.com --app prismatic-api
```

---

## Links

- **GoDaddy DNS Management**: https://dcc.godaddy.com/manage/prismatic-reality.com/dns
- **Fly.io Dashboard**: https://fly.io/dashboard/personal/prismatic-api
- **SSL Certificate Status**: `fly certs show api.prismatic-reality.com --app prismatic-api`

---

**Generated**: 2026-02-02 | **By**: ARCHER SUPREME DNS Setup

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
