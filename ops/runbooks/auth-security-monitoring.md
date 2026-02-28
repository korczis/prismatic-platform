# Authentication Security Monitoring Runbook

**Version**: 1.0
**Last Updated**: 2025-10-11
**Owner**: Platform Security Team

## Overview

This runbook provides operational procedures for monitoring and responding to authentication security alerts in the Prismatic platform.

## Quick Reference

- **Health Endpoint**: `GET /api/auth/health`
- **Grafana Dashboard**: https://grafana.example.com/d/auth-security
- **LiveDashboard**: https://prismatic.example.com/dashboard/auth_security
- **PagerDuty**: #auth-security-alerts

## Monitoring Architecture

### Components

1. **Telemetry Handler**: `PrismaticWeb.Telemetry.AuthMetrics`
   - Tracks real-time metrics
   - Updates every 10 seconds
   - ETS-backed state storage

2. **Alert Engine**: `PrismaticWeb.Alerts.AuthAlerts`
   - Evaluates conditions every 1 minute
   - Publishes to PubSub: `auth:alerts`
   - Maintains alert history (last 100)

3. **Health Checks**: `PrismaticWeb.AuthHealthController`
   - HTTP endpoints for external monitoring
   - Returns 200 (healthy) or 503 (degraded)

4. **Prometheus Exporter**: Metrics at `/metrics`
   - Scraped every 15 seconds
   - Powers Grafana dashboards

### Alert Severity Levels

- **Critical**: Immediate action required, potential security incident
- **Warning**: Degraded performance, investigate within 15 minutes
- **Info**: Informational, review during business hours

## Alert Response Procedures

### 1. Cache Hit Rate Low

**Alert**: `cache_hit_rate < 90%`
**Severity**: Warning

#### Symptoms
- Cache hit rate below 90%
- Increased database query load
- Slower login response times

#### Investigation Steps

1. Check current hit rate:
   ```bash
   curl https://prismatic.example.com/api/auth/health/cache | jq '.metrics.hit_rate_percent'
   ```

2. Review cache stats in LiveDashboard:
   - Navigate to `/dashboard/auth_security` → Cache tab
   - Check memory usage and entry count

3. Check for cache invalidation patterns:
   ```elixir
   # In IEx console
   PrismaticWeb.Telemetry.AuthMetrics.get_stats().cache
   ```

#### Remediation

**If hit rate 80-90%** (Degraded):
- Review cache TTL configuration
- Check for frequent user updates causing invalidations
- Monitor for 30 minutes before escalating

**If hit rate < 80%** (Critical):
- Increase cache TTL from 1 hour to 2 hours:
  ```elixir
  # In config/runtime.exs
  config :prismatic_web, PrismaticWeb.Accounts.UserCache,
    ttl: :timer.hours(2)
  ```
- Restart application to apply changes
- Monitor hit rate recovery

**If hit rate < 50%** (Emergency):
- Check for cache corruption or ETS table issues
- Restart UserCache GenServer:
  ```elixir
  # In IEx console
  Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Accounts.UserCache)
  ```

---

### 2. Cache Memory High

**Alert**: `cache_memory_bytes > 100MB`
**Severity**: Warning

#### Symptoms
- Cache memory usage exceeds 100MB
- Risk of OOM if unchecked
- Potential memory leak

#### Investigation Steps

1. Check current memory usage:
   ```bash
   curl https://prismatic.example.com/api/auth/health/cache | jq '.metrics.memory_mb'
   ```

2. Check cache size (entry count):
   ```elixir
   PrismaticWeb.Accounts.UserCache.stats()
   ```

3. Review per-entry memory usage:
   ```elixir
   stats = PrismaticWeb.Accounts.UserCache.stats()
   avg_bytes_per_entry = stats.memory_bytes / stats.size
   IO.puts("Average: #{avg_bytes_per_entry} bytes/entry")
   ```

#### Remediation

**If 100-150MB** (Warning):
- Reduce cache TTL to decrease retention:
  ```elixir
  config :prismatic_web, PrismaticWeb.Accounts.UserCache,
    ttl: :timer.minutes(30)
  ```
- Monitor memory usage for 1 hour

**If 150-200MB** (Critical):
- Enable aggressive eviction:
  ```elixir
  # Clear cache manually
  PrismaticWeb.Accounts.UserCache.clear()
  ```
- Investigate user record sizes (possible data bloat)

**If > 200MB** (Emergency):
- Immediately clear cache to prevent OOM:
  ```elixir
  PrismaticWeb.Accounts.UserCache.clear()
  ```
- Review user schema for unnecessary data in cache
- Consider implementing LRU eviction policy

---

### 3. Token Cleanup Failed

**Alert**: `token_cleanup.last_run > 25 hours ago`
**Severity**: Critical

#### Symptoms
- Token cleanup hasn't run for > 25 hours
- Expired tokens accumulating in database
- Potential database bloat

#### Investigation Steps

1. Check cleanup status:
   ```bash
   curl https://prismatic.example.com/api/auth/health/cleanup | jq '.'
   ```

2. Check TokenCleanup GenServer status:
   ```elixir
   # In IEx console
   Process.whereis(PrismaticWeb.Accounts.TokenCleanup)
   |> Process.info()
   ```

3. Review cleanup logs:
   ```bash
   grep "TokenCleanup" /var/log/prismatic/app.log | tail -50
   ```

#### Remediation

**If process exists but not running**:
1. Trigger manual cleanup:
   ```elixir
   send(Process.whereis(PrismaticWeb.Accounts.TokenCleanup), :run_cleanup)
   ```

2. Check for errors in response

**If process crashed**:
1. Restart TokenCleanup:
   ```elixir
   Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Accounts.TokenCleanup)
   ```

2. Verify restart successful:
   ```elixir
   Process.whereis(PrismaticWeb.Accounts.TokenCleanup) != nil
   ```

**If database connection issues**:
1. Check database connectivity:
   ```elixir
   Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT 1", [])
   ```

2. Review database connection pool:
   ```elixir
   :sys.get_state(PrismaticWeb.Repo)
   ```

---

### 4. Brute Force Attack

**Alert**: `rate_limit.blocked.count > 100 in 5 minutes`
**Severity**: Critical

#### Symptoms
- High rate of login attempts from single/multiple IPs
- Many rate limit blocks triggered
- Possible coordinated attack

#### Investigation Steps

1. Check blocked IPs:
   ```bash
   curl https://prismatic.example.com/api/auth/health/rate-limit | \
     jq '.metrics.top_blocked_ips'
   ```

2. Review attack pattern in Grafana:
   - Open "Authentication Security" dashboard
   - Check "Brute-Force Attempts" heatmap
   - Identify IP patterns (distributed vs. single source)

3. Check failed login reasons:
   ```elixir
   # Query last 100 failed logins
   PrismaticWeb.Repo.all(
     from l in "login_attempts",
     where: l.inserted_at > ago(1, "hour") and l.success == false,
     select: {l.ip_address, l.email, l.reason},
     limit: 100
   )
   ```

#### Remediation

**Single IP Attack** (< 10 IPs):
1. Add to firewall blocklist:
   ```bash
   # Example for iptables
   iptables -A INPUT -s 203.0.113.50 -j DROP
   ```

2. Review attack logs for targeted accounts

3. Consider notifying affected users

**Distributed Attack** (> 10 IPs):
1. Enable stricter rate limiting:
   ```elixir
   config :prismatic_web, :rate_limiting,
     login_limit: {3, :per_minute},  # Reduce from 5
     lockout_duration: :timer.minutes(30)  # Increase from 15
   ```

2. Implement CAPTCHA on login form:
   - Deploy frontend change to add hCaptcha/reCAPTCHA
   - Monitor attack mitigation

3. Consider enabling geo-blocking if attack from single country

**Credential Stuffing** (many different emails):
1. Force password reset for targeted accounts:
   ```elixir
   # Get list of targeted emails
   targeted_emails = [...]

   Enum.each(targeted_emails, fn email ->
     PrismaticWeb.Accounts.force_password_reset(email)
   end)
   ```

2. Notify users via email

3. Implement breach detection integration (HaveIBeenPwned API)

---

### 5. Mass Account Lockout

**Alert**: `account_lockout.triggered > 50 in 1 hour`
**Severity**: Critical

#### Symptoms
- Large number of accounts locked simultaneously
- Possible credential stuffing attack
- User impact: legitimate users locked out

#### Investigation Steps

1. Check lockout statistics:
   ```bash
   curl https://prismatic.example.com/api/auth/health/lockout | jq '.'
   ```

2. Identify locked accounts:
   ```elixir
   locked_users = PrismaticWeb.Repo.all(
     from u in PrismaticWeb.Accounts.User,
     where: u.locked_at > ago(1, "hour"),
     select: {u.id, u.email, u.locked_at}
   )
   ```

3. Check for common patterns:
   - Same IP attacking multiple accounts?
   - Sequential user IDs (enumeration attack)?
   - Common email domains?

#### Remediation

**Legitimate Attack** (credential stuffing confirmed):
1. Send mass notification to affected users:
   ```elixir
   # Use background job to send emails
   PrismaticWeb.Accounts.notify_locked_users(locked_users)
   ```

2. Provide self-service unlock with additional verification:
   - Email verification link
   - SMS OTP
   - Security questions

3. Enable additional security measures:
   - Mandatory 2FA for affected accounts
   - Force password reset
   - Monitor for continued attacks

**False Positive** (misconfiguration):
1. Review lockout threshold:
   ```elixir
   # Check current config
   Application.get_env(:prismatic_web, :account_security)
   ```

2. Adjust if too aggressive:
   ```elixir
   config :prismatic_web, :account_security,
     max_failed_attempts: 10,  # Increase from 5
     lockout_duration: :timer.minutes(15)
   ```

3. Bulk unlock affected accounts:
   ```elixir
   PrismaticWeb.Accounts.bulk_unlock(locked_user_ids)
   ```

---

## Grafana Dashboard Guide

### Panels Overview

1. **Cache Performance** (Top Row)
   - Hit Rate: Line graph, target ≥ 90%
   - Lookup Latency: p50/p95/p99 percentiles
   - Memory Usage: Current MB with thresholds
   - Cache Size: Entry count over time

2. **Token Cleanup** (Second Row)
   - Tokens Deleted: Per-run bar chart by type
   - Cleanup Duration: Histogram of run times
   - Last Cleanup: Singlestat with color thresholds
   - Total Runs: Counter

3. **Rate Limiting** (Third Row)
   - Blocked IPs: Time series by IP prefix
   - Active Lockouts: Gauge with thresholds
   - Brute-Force Heatmap: IP activity over time

4. **Account Security** (Bottom Row)
   - Locked Accounts: Current count with alerts
   - Failed Logins: Failed vs. successful ratio
   - Top Targeted Accounts: Table of most attacked emails

### Alert Configuration

All panels with thresholds trigger PagerDuty alerts:

- **Cache Hit Rate < 90%**: Warning after 5 minutes
- **Memory > 100MB**: Warning after 2 minutes
- **Memory > 200MB**: Critical immediately
- **Cleanup Delay > 25 hours**: Critical immediately
- **Locked Accounts > 50**: Critical immediately

## Health Check Integration

### External Monitoring Setup

Configure your monitoring system (DataDog, New Relic, etc.):

```yaml
# Example: DataDog HTTP check
init_config:

instances:
  - name: auth_health
    url: https://prismatic.example.com/api/auth/health
    method: GET
    timeout: 5
    http_response_status_code: 200
    tags:
      - service:prismatic
      - component:auth
```

### Health Endpoints

1. **Overall Health**: `/api/auth/health`
   - Returns 200 if all subsystems healthy
   - Returns 503 if any subsystem degraded/critical

2. **Cache Health**: `/api/auth/health/cache`
   - Specific cache metrics and status

3. **Cleanup Health**: `/api/auth/health/cleanup`
   - Token cleanup status and last run

4. **Rate Limit Health**: `/api/auth/health/rate-limit`
   - Current blocks and active lockouts

5. **Lockout Health**: `/api/auth/health/lockout`
   - Account lockout statistics

### Response Format

```json
{
  "status": 200,
  "health": "healthy",
  "details": {
    "cache": {
      "status": "healthy",
      "hit_rate": 0.95,
      "memory_mb": 45.2
    },
    "token_cleanup": {
      "status": "healthy",
      "last_run_hours_ago": 12.3
    },
    "rate_limiting": {
      "status": "healthy",
      "total_blocks": 15,
      "active_lockouts": 3
    },
    "lockout": {
      "status": "healthy",
      "currently_locked": 8
    }
  },
  "timestamp": "2025-10-11T12:00:00Z"
}
```

## Escalation Procedures

### Level 1: On-Call Engineer
- **Response Time**: 15 minutes
- **Scope**: Warning alerts, degraded performance
- **Actions**: Investigate, apply standard remediation
- **Escalate If**: Unable to resolve in 30 minutes

### Level 2: Senior Platform Engineer
- **Response Time**: 30 minutes
- **Scope**: Critical alerts, active attacks
- **Actions**: Advanced troubleshooting, configuration changes
- **Escalate If**: Security incident confirmed

### Level 3: Security Team + CTO
- **Response Time**: 1 hour
- **Scope**: Confirmed security breaches, data exposure
- **Actions**: Incident response, external communication
- **Escalate If**: Legal/regulatory implications

## Common Issues and Solutions

### Issue: Cache Constantly Invalidating

**Symptoms**: Hit rate drops to < 50%, high churn

**Root Cause**: Frequent user updates (last_seen, preferences, etc.)

**Solution**:
1. Separate frequently-updated fields from cached data
2. Implement partial cache updates
3. Use separate cache for volatile data

### Issue: Token Cleanup Taking Too Long

**Symptoms**: Cleanup duration > 30 seconds, timeouts

**Root Cause**: Large number of expired tokens, slow DELETE queries

**Solution**:
1. Add index to `user_tokens.inserted_at`:
   ```sql
   CREATE INDEX idx_user_tokens_inserted_at ON user_tokens(inserted_at);
   ```

2. Batch deletions in smaller chunks:
   ```elixir
   config :prismatic_web, PrismaticWeb.Accounts.TokenCleanup,
     batch_size: 1000  # Reduce from 10000
   ```

### Issue: Rate Limiting Blocking Legitimate Users

**Symptoms**: High block count, user complaints, no attack pattern

**Root Cause**: Rate limits too aggressive, shared IPs (corporate NAT)

**Solution**:
1. Whitelist corporate IP ranges:
   ```elixir
   config :prismatic_web, :rate_limiting,
     whitelist_ips: ["203.0.113.0/24"]
   ```

2. Implement user-agent fingerprinting for better identification

3. Adjust limits for known good actors

## Maintenance Windows

### Weekly Maintenance
- **When**: Sundays 02:00-04:00 UTC
- **Tasks**:
  - Review alert history
  - Analyze attack patterns
  - Update IP blocklists
  - Performance tuning

### Monthly Maintenance
- **When**: First Sunday of month, 02:00-06:00 UTC
- **Tasks**:
  - Metric retention cleanup
  - Alert rule optimization
  - Security posture review
  - Capacity planning

## Contacts

- **On-Call Engineer**: PagerDuty rotation
- **Security Team**: security@prismatic.example.com
- **Platform Lead**: platform-lead@prismatic.example.com
- **Emergency**: +1-555-0123 (24/7 hotline)

## Related Documentation

- [Authentication System Architecture](../docs/auth-architecture.md)
- [Rate Limiting Configuration](../docs/rate-limiting.md)
- [Security Incident Response Plan](../docs/incident-response.md)
- [Grafana Dashboard Setup](./grafana-setup.md)

---

**Document Control**

| Version | Date       | Author         | Changes                    |
|---------|------------|----------------|----------------------------|
| 1.0     | 2025-10-11 | Platform Team  | Initial version            |

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
