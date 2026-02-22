# DNS Switch Runbook: api.viral.expert

**Date**: 2026-01-21
**Domain**: api.viral.expert
**Target**: Production (sparkline.fly.dev)
**Current**: Staging (sparkline-staging.fly.dev)

## Executive Summary

This runbook provides the exact procedures for switching api.viral.expert from staging to production with zero downtime. The switch will be executed via DNS CNAME record update with monitoring and rollback procedures.

## Pre-Switch Requirements ⚠️

### ✅ Completed Requirements
1. Production running identical codebase as staging
2. Both environments on same Docker image digest

### 🔄 Pending Requirements
1. Production PHX_HOST configured as api.viral.expert
2. TLS certificate for api.viral.expert on production
3. Production verification with Host header testing

## Phase 1: Pre-Switch Preparation

### 1.1 Production Configuration

```bash
# REQUIRED: Set production PHX_HOST
fly secrets set PHX_HOST=api.viral.expert --app sparkline

# Deploy to apply secret
fly deploy --app sparkline

# Verify deployment
fly status --app sparkline
```

### 1.2 Certificate Configuration

```bash
# Add api.viral.expert certificate to production
fly certs add api.viral.expert --app sparkline

# Verify certificate status
fly certs show api.viral.expert --app sparkline

# Check certificate readiness
fly certs check api.viral.expert --app sparkline
```

### 1.3 Pre-Switch Verification

```bash
# Test production with api.viral.expert Host header
curl -H "Host: api.viral.expert" https://sparkline.fly.dev/webhooks/health

# Compare responses between staging and production
diff <(curl -s https://api.viral.expert/webhooks/health) \
     <(curl -s -H "Host: api.viral.expert" https://sparkline.fly.dev/webhooks/health)

# Test JWT endpoints
curl -H "Host: api.viral.expert" \
     -X POST https://sparkline.fly.dev/api/v2/auth/register \
     -H "Content-Type: application/json" \
     -d '{"email":"test@example.com","password":"test123"}'
```

## Phase 2: DNS Switch Procedure

### 2.1 Current DNS Configuration

```
api.viral.expert. 300 IN CNAME sparkline-staging.fly.dev.
```

### 2.2 Target DNS Configuration

```
api.viral.expert. 300 IN CNAME sparkline.fly.dev.
```

### 2.3 DNS Update Commands

#### Option A: Using Cloudflare (if applicable)

```bash
# Get current record ID
curl -X GET "https://api.cloudflare.com/client/v4/zones/ZONE_ID/dns_records?name=api.viral.expert" \
     -H "Authorization: Bearer API_TOKEN" \
     -H "Content-Type: application/json"

# Update CNAME record
curl -X PUT "https://api.cloudflare.com/client/v4/zones/ZONE_ID/dns_records/RECORD_ID" \
     -H "Authorization: Bearer API_TOKEN" \
     -H "Content-Type: application/json" \
     --data '{
       "type":"CNAME",
       "name":"api.viral.expert",
       "content":"sparkline.fly.dev",
       "ttl":300,
       "proxied":false
     }'
```

#### Option B: Using Route53 (if applicable)

```bash
# Create change batch file
cat > change-batch.json <<EOF
{
  "Changes": [{
    "Action": "UPSERT",
    "ResourceRecordSet": {
      "Name": "api.viral.expert.",
      "Type": "CNAME",
      "TTL": 300,
      "ResourceRecords": [{"Value": "sparkline.fly.dev"}]
    }
  }]
}
EOF

# Apply change
aws route53 change-resource-record-sets \
  --hosted-zone-id ZONE_ID \
  --change-batch file://change-batch.json
```

#### Option C: Manual DNS Provider Update

1. Log into DNS provider control panel
2. Navigate to DNS records for viral.expert
3. Find CNAME record for `api` subdomain
4. Update value from `sparkline-staging.fly.dev` to `sparkline.fly.dev`
5. Set TTL to 300 seconds (5 minutes)
6. Save changes

### 2.4 TTL Behavior

| TTL Value | Propagation Time | Risk Level |
|-----------|------------------|------------|
| 300s (5 min) | 5-10 minutes | Low - Quick rollback |
| 3600s (1 hr) | 1-2 hours | Medium - Slower rollback |
| 86400s (24 hr) | 24-48 hours | High - Very slow rollback |

**Recommendation**: Use 300 second TTL for initial switch

## Phase 3: Verification Procedure

### 3.1 DNS Propagation Check

```bash
# Check DNS resolution
dig api.viral.expert +short

# Check from multiple DNS servers
dig @8.8.8.8 api.viral.expert +short      # Google DNS
dig @1.1.1.1 api.viral.expert +short      # Cloudflare DNS
dig @208.67.222.222 api.viral.expert +short # OpenDNS

# Monitor propagation
watch -n 5 'dig api.viral.expert +short'
```

### 3.2 Endpoint Verification

```bash
# Health check
curl -v https://api.viral.expert/webhooks/health

# API endpoints
curl https://api.viral.expert/api/v2/packages
curl https://api.viral.expert/api/v2/credits/rules

# Swagger UI
curl https://api.viral.expert/api/v2/swagger

# Test authentication
curl -X POST https://api.viral.expert/api/v2/auth/login \
     -H "Content-Type: application/json" \
     -d '{"email":"test@viral.expert","password":"test"}'
```

### 3.3 Monitoring Checklist

- [ ] DNS resolves to sparkline.fly.dev
- [ ] HTTPS certificate valid
- [ ] Health endpoint returns 200
- [ ] JWT endpoints functional
- [ ] Package catalog accessible
- [ ] Credit rules correct
- [ ] Swagger UI loads
- [ ] No 5xx errors in logs
- [ ] Response times normal
- [ ] Database connections stable

## Phase 4: Rollback Procedure

### 4.1 Immediate Rollback (DNS)

```bash
# Revert DNS to staging
# Update CNAME from sparkline.fly.dev to sparkline-staging.fly.dev

# Cloudflare
curl -X PUT "https://api.cloudflare.com/client/v4/zones/ZONE_ID/dns_records/RECORD_ID" \
     -H "Authorization: Bearer API_TOKEN" \
     -H "Content-Type: application/json" \
     --data '{
       "type":"CNAME",
       "name":"api.viral.expert",
       "content":"sparkline-staging.fly.dev",
       "ttl":300
     }'

# Verify rollback
dig api.viral.expert +short
curl https://api.viral.expert/webhooks/health
```

### 4.2 Application Rollback (if needed)

```bash
# If production has issues, revert PHX_HOST
fly secrets set PHX_HOST=sparkline.fly.dev --app sparkline

# Redeploy
fly deploy --app sparkline

# Or scale down/up to force restart
fly scale count 0 --app sparkline
fly scale count 1 --app sparkline
```

## Phase 5: Post-Switch Tasks

### 5.1 Monitoring (First 24 Hours)

```bash
# Monitor application logs
fly logs --app sparkline --tail

# Check metrics
fly metrics --app sparkline

# Monitor error rates
fly logs --app sparkline | grep -E "ERROR|5[0-9]{2}"

# Check database connections
fly ssh console --app sparkline
> /app/bin/sparkline remote
> :observer.start()
```

### 5.2 Performance Validation

```bash
# Response time check
for i in {1..10}; do
  time curl -s https://api.viral.expert/webhooks/health > /dev/null
done

# Load test (careful in production)
ab -n 100 -c 10 https://api.viral.expert/webhooks/health
```

### 5.3 Update Documentation

- [ ] Update API documentation with production URL
- [ ] Update client configurations
- [ ] Notify team of successful switch
- [ ] Update monitoring dashboards
- [ ] Archive staging environment (optional)

## Emergency Contacts

| Role | Contact | When to Contact |
|------|---------|-----------------|
| DNS Administrator | (DNS provider support) | DNS propagation issues |
| Fly.io Support | support@fly.io | Infrastructure issues |
| On-Call Engineer | (Team contact) | Application errors |

## Timeline Estimation

| Phase | Duration | Notes |
|-------|----------|--------|
| Pre-switch preparation | 30 minutes | Certificate and config setup |
| DNS update | 5 minutes | Actual record change |
| DNS propagation | 5-15 minutes | With 300s TTL |
| Verification | 15 minutes | Full test suite |
| **Total** | **~1 hour** | For smooth transition |

## Risk Assessment

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| DNS propagation delay | Low | Low | Use low TTL (300s) |
| Certificate issues | Low | High | Pre-validate with fly certs |
| Config mismatch | Low | Medium | Host header pre-testing |
| Traffic spike | Medium | Low | Auto-scaling configured |
| Database issues | Low | High | Connection pool monitoring |

## Final Checklist

### Before DNS Switch
- [ ] Production has PHX_HOST=api.viral.expert
- [ ] Certificate for api.viral.expert active
- [ ] Host header testing successful
- [ ] Staging and production responses match
- [ ] Rollback procedure reviewed

### During DNS Switch
- [ ] DNS record updated
- [ ] Propagation monitored
- [ ] Endpoints verified
- [ ] Logs monitored
- [ ] Error rates checked

### After DNS Switch
- [ ] All endpoints functional
- [ ] Performance acceptable
- [ ] No error spikes
- [ ] Documentation updated
- [ ] Team notified

## Appendix: Quick Commands

```bash
# Check everything is ready
./scripts/verify-dns-readiness.sh

# Execute switch
./scripts/execute-dns-switch.sh

# Monitor switch
./scripts/monitor-dns-switch.sh

# Emergency rollback
./scripts/emergency-rollback.sh
```

## Notes

1. **TTL Consideration**: The 300-second TTL means maximum 5-minute propagation time
2. **Certificate Validation**: Fly.io automatically provisions Let's Encrypt certificates
3. **Zero Downtime**: Both staging and production remain operational during switch
4. **Gradual Migration**: DNS TTL allows gradual traffic migration
5. **Testing Window**: Best performed during low-traffic period

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
