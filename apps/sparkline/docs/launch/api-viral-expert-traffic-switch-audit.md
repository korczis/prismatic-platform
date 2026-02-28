# API.VIRAL.EXPERT TRAFFIC SWITCH AUDIT REPORT

**Date**: 2026-01-21
**Auditor**: Strategic Command
**Environment**: sparkline-staging (Fly.io)

---

## EXECUTIVE SUMMARY

### Current State
- **api.viral.expert** is permanently routed to **sparkline-staging** via DNS CNAME
- **NO traffic switch exists** - it's a static DNS configuration
- Production app (sparkline) has **NO certificate** for api.viral.expert
- Staging app (sparkline-staging) **owns the certificate** for api.viral.expert

### Key Finding
**There is no traffic switch mechanism**. The domain api.viral.expert is hardcoded to staging through DNS and certificate ownership. Any "switching" would require DNS changes with TTL delays.

---

## A) DNS ANALYSIS

### Current DNS Configuration

```bash
# DNS Records for api.viral.expert
CNAME: api.viral.expert → sparkline-staging.fly.dev (TTL: 3575 seconds / ~1 hour)
A:     66.241.125.144 (shared IPv4 for sparkline-staging)
AAAA:  2a09:8280:1::c3:7393:0 (dedicated IPv6 for sparkline-staging)
```

### DNS Provider
- **Provider**: GoDaddy (ns37.domaincontrol.com, ns38.domaincontrol.com)
- **Parent Domain**: viral.expert
- **SOA Serial**: 2026011404
- **Minimum TTL**: 600 seconds (10 minutes)

### Evidence
```bash
$ dig api.viral.expert +noall +answer
api.viral.expert.       3575    IN      CNAME   sparkline-staging.fly.dev.
sparkline-staging.fly.dev. 5   IN      A       66.241.125.144

$ dig viral.expert NS +short
ns37.domaincontrol.com.
ns38.domaincontrol.com.
```

---

## B) FLY APP CONFIGURATION

### Certificate Ownership

#### Staging App (sparkline-staging)
```bash
$ fly certs list -a sparkline-staging
Host Name                 Added                Status
api.viral.expert          1 week ago           Ready    # ✅ OWNS CERTIFICATE
```

#### Production App (sparkline)
```bash
$ fly certs list -a sparkline
Host Name                 Added                Status
# NO api.viral.expert certificate - Cannot serve this domain
```

### IP Address Assignments

#### Staging (sparkline-staging)
```bash
IPv4: 66.241.125.144 (shared)        # Matches DNS A record
IPv6: 2a09:8280:1::c3:7393:0        # Matches DNS AAAA record
```

#### Production (sparkline)
```bash
IPv4: 66.241.125.86 (shared)         # Different IP
IPv6: 2a09:8280:1::c0:8fd4:0        # Different IP
```

### Configuration Files

#### fly.staging.toml (Line 39)
```toml
PHX_HOST = 'api.viral.expert'        # Configured for api.viral.expert
ENVIRONMENT = 'staging'               # Explicit staging marker
STAGING_ENV = 'true'
```

#### fly.toml (Line 28)
```toml
PHX_HOST = 'sparkline.fly.dev'      # NO reference to api.viral.expert
# No staging markers
```

---

## C) BACKEND VERIFICATION

### Response Headers Comparison

All three endpoints return identical headers, making it impossible to distinguish backends through headers alone:

```bash
# api.viral.expert
x-release-sha: 0.1.0
server: Fly/e2aa94fbe (2026-01-20)

# sparkline-staging.fly.dev
x-release-sha: 0.1.0
server: Fly/e2aa94fbe (2026-01-20)

# sparkline.fly.dev
x-release-sha: 0.1.0
server: Fly/e2aa94fbe (2026-01-20)
```

### Backend Detection Methods

#### Method 1: Environment Variables (Most Reliable)
```bash
# Staging has these unique env vars:
ENVIRONMENT = 'staging'
STAGING_ENV = 'true'
STAGING_TEST_AUTH = 'true'
STAGING_TEST_API_KEY = '***REMOVED***'
```

#### Method 2: Deployment Version
```bash
# Check Fly deployment versions
$ fly status -a sparkline-staging
Image: sparkline-staging:deployment-01KFENKWNE7WC8RQW19Q92AQP8
Machine Version: 114

$ fly status -a sparkline
Image: sparkline:deployment-01KFGBFH11ZZJE0W15T59G455W
Machine Version: 153
```

#### Method 3: Test Authentication
Staging accepts test API keys that production would reject:
- `***REMOVED***`
- `sk_test_staging_swagger`

---

## D) SWITCH MECHANISM ANALYSIS

### Finding: NO SWITCH EXISTS

After comprehensive analysis:
1. ❌ **No blue/green deployment** configuration found
2. ❌ **No proxy layer** between DNS and apps
3. ❌ **No traffic management** in Fly configuration
4. ❌ **No canary deployment** features
5. ❌ **No environment variables** for switching

### Current "Switch" is DNS-Based

The only way to route api.viral.expert to production:
1. Change DNS CNAME from `sparkline-staging.fly.dev` to `sparkline.fly.dev`
2. Wait for DNS TTL propagation (10-60 minutes)
3. Add certificate to production app
4. Update PHX_HOST in production

---

## E) IMPLEMENTATION OPTIONS

### Option 1: DNS CNAME Switch (RECOMMENDED)

**How it works**:
- Change CNAME in GoDaddy DNS panel
- TTL-based propagation

**Pros**:
- ✅ Simple, no code changes
- ✅ Industry standard approach
- ✅ Rollback is just another DNS change
- ✅ Zero downtime if certificate pre-installed

**Cons**:
- ❌ DNS propagation delay (10-60 minutes)
- ❌ No instant rollback
- ❌ Some users might cache old DNS

**Implementation Steps**:
```bash
# 1. Add certificate to production (pre-stage)
fly certs create api.viral.expert -a sparkline

# 2. Update DNS in GoDaddy
api.viral.expert CNAME sparkline.fly.dev

# 3. Monitor propagation
watch -n 5 'dig api.viral.expert +short'

# 4. Rollback if needed (change DNS back)
api.viral.expert CNAME sparkline-staging.fly.dev
```

### Option 2: Fly.io Domain Migration

**How it works**:
- Transfer certificate ownership between apps
- Use Fly's internal routing

**Pros**:
- ✅ Faster than DNS (minutes vs hours)
- ✅ No DNS provider dependency

**Cons**:
- ❌ Requires certificate regeneration
- ❌ Brief downtime during transfer
- ❌ More complex rollback

**Implementation Steps**:
```bash
# 1. Remove from staging
fly certs delete api.viral.expert -a sparkline-staging

# 2. Add to production (causes brief downtime)
fly certs create api.viral.expert -a sparkline

# 3. Rollback if needed
fly certs delete api.viral.expert -a sparkline
fly certs create api.viral.expert -a sparkline-staging
```

### Option 3: Reverse Proxy Implementation

**How it works**:
- Deploy a proxy app that routes based on headers/cookies
- Both backends stay active

**Pros**:
- ✅ Instant switching
- ✅ A/B testing capability
- ✅ Granular control

**Cons**:
- ❌ Additional infrastructure
- ❌ Extra latency (proxy hop)
- ❌ Complexity overhead
- ❌ Another point of failure

**Not recommended** due to complexity for this use case.

---

## VERIFICATION COMMANDS

### Check Current Backend
```bash
# Method 1: DNS lookup
dig api.viral.expert CNAME +short
# Expected: sparkline-staging.fly.dev

# Method 2: Certificate check
fly certs list -a sparkline-staging | grep api.viral.expert
# Expected: api.viral.expert listed

fly certs list -a sparkline | grep api.viral.expert
# Expected: No results

# Method 3: Test with staging API key
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "X-API-Key: ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"text": "test"}'
# Expected: Works only if staging
```

### Monitor DNS Propagation
```bash
# Check from multiple DNS servers
for ns in 8.8.8.8 1.1.1.1 9.9.9.9; do
  echo "Checking $ns:"
  dig @$ns api.viral.expert CNAME +short
done

# Check TTL countdown
watch -n 5 'dig api.viral.expert +noall +answer'
```

---

## RECOMMENDATIONS

### Immediate Action
1. **Document current state** - Ensure team knows api.viral.expert = staging only
2. **Prepare production** - Pre-install certificate on production app
3. **Create runbook** - Document exact DNS switch procedure

### For Production Switch
1. **Use DNS CNAME approach** - Simplest and safest
2. **Pre-stage certificate** - Add to production before DNS change
3. **Plan maintenance window** - Account for DNS propagation time
4. **Have rollback ready** - Document exact rollback steps

### Long-term Improvements
1. **Consider subdomain separation**:
   - `staging-api.viral.expert` for staging
   - `api.viral.expert` for production

2. **Implement health endpoints** that clearly identify environment:
   ```json
   GET /api/health
   {
     "environment": "staging|production",
     "version": "deployment-hash",
     "app": "sparkline|sparkline-staging"
   }
   ```

3. **Add monitoring** for accidental production traffic to staging

---

## CONCLUSION

**No traffic switch currently exists**. The domain api.viral.expert is statically configured to route to staging through:
1. DNS CNAME record pointing to sparkline-staging.fly.dev
2. SSL certificate owned by sparkline-staging app
3. PHX_HOST configuration in staging environment

To switch traffic to production, a DNS change is required with the associated propagation delay. The recommended approach is to use DNS CNAME switching after pre-staging the certificate on the production app.

---

**Status**: Audit Complete
**Risk Level**: Low (clear separation, no accidental switching possible)
**Next Steps**: Create switching runbook if production routing needed

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
