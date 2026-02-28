# Hawkeye Incident Response Plan

**Date**: 2025-12-25
**Version**: 1.0.0
**Classification**: Security Operations
**Status**: ACTIVE

---

## 1. Incident Classification

### 1.1 Severity Levels

| Level | Name | Description | Response Time | Examples |
|-------|------|-------------|---------------|----------|
| **P0** | Critical | Production down, data breach | 15 min | Data exfiltration, service outage |
| **P1** | High | Significant impact, security risk | 1 hour | Unauthorized access, DDoS |
| **P2** | Medium | Limited impact, degraded service | 4 hours | Rate limit abuse, config error |
| **P3** | Low | Minimal impact, security advisory | 24 hours | Failed login attempts, minor bugs |
| **P4** | Info | No immediate impact | 72 hours | Security recommendations |

### 1.2 Incident Types

| Type | Code | Description |
|------|------|-------------|
| Data Breach | DB | Unauthorized data access/exfiltration |
| Service Outage | SO | System unavailability |
| Unauthorized Access | UA | Credential compromise, privilege escalation |
| Denial of Service | DOS | DDoS, resource exhaustion |
| Malware/Intrusion | MI | Code injection, backdoor |
| Policy Violation | PV | Compliance breach, misuse |
| Data Loss | DL | Accidental deletion, corruption |

---

## 2. Response Team

### 2.1 Incident Response Team (IRT)

| Role | Responsibility | Contact |
|------|----------------|---------|
| Incident Commander | Overall coordination, decisions | On-call rotation |
| Security Lead | Technical security assessment | Security team |
| Engineering Lead | System remediation | Engineering team |
| Communications Lead | Internal/external messaging | Management |
| Legal/Compliance | Regulatory notification | Legal team |

### 2.2 Escalation Matrix

```
┌─────────────────────────────────────────────────────────────┐
│                    ESCALATION PATH                          │
├─────────────────────────────────────────────────────────────┤
│  P4/P3: On-call Engineer → Team Lead                        │
│  P2: On-call Engineer → Team Lead → Engineering Manager     │
│  P1: On-call → Security Lead → Engineering Director         │
│  P0: All hands → Security Lead → CTO → CEO                  │
└─────────────────────────────────────────────────────────────┘
```

### 2.3 Contact Information

```yaml
# Stored securely, not in code
incident_contacts:
  primary_oncall: "https://pagerduty.example.com/hawkeye"
  security_team: "security@example.com"
  engineering: "engineering@example.com"
  legal: "legal@example.com"
  communications: "comms@example.com"
```

---

## 3. Detection & Alerting

### 3.1 Monitoring Sources

| Source | Type | Alerts |
|--------|------|--------|
| Application Logs | Elixir Logger | Error patterns, security events |
| Infrastructure | Fly.io Metrics | Health checks, resource usage |
| Database | PostgreSQL | Query anomalies, connection issues |
| Network | Traffic analysis | DDoS, unusual patterns |
| Security Tools | WAF, IDS | Attack signatures |

### 3.2 Alert Rules

```elixir
# lib/hawkeye/security/alert_rules.ex
defmodule Hawkeye.Security.AlertRules do
  @moduledoc """
  Security alert rule definitions.
  """

  @rules [
    # Authentication failures
    %{
      name: "auth_brute_force",
      condition: "failed_auth_count > 5 in 1 minute from same IP",
      severity: :p2,
      action: [:alert, :block_ip_temporary]
    },

    # Unusual data access
    %{
      name: "bulk_data_access",
      condition: "visitor_records_accessed > 1000 in 5 minutes",
      severity: :p1,
      action: [:alert, :log_details, :notify_security]
    },

    # Service health
    %{
      name: "service_degradation",
      condition: "error_rate > 5% for 5 minutes",
      severity: :p2,
      action: [:alert, :page_oncall]
    },

    # Suspicious patterns
    %{
      name: "sql_injection_attempt",
      condition: "request contains SQL injection pattern",
      severity: :p1,
      action: [:block, :alert, :log_forensics]
    }
  ]

  def evaluate_all(event) do
    Enum.filter(@rules, fn rule ->
      matches_condition?(event, rule.condition)
    end)
    |> Enum.each(&execute_actions/1)
  end
end
```

### 3.3 Automated Response

```elixir
defmodule Hawkeye.Security.AutoResponse do
  @moduledoc """
  Automated incident response actions.
  """

  def execute(:block_ip_temporary, %{ip: ip}) do
    # Block IP for 1 hour
    Hawkeye.Firewall.block_ip(ip, duration: :timer.hours(1))
    log_action(:block_ip, ip)
  end

  def execute(:rate_limit_increase, %{site_id: site_id}) do
    # Increase rate limiting temporarily
    Hawkeye.RateLimiter.set_limit(site_id, :strict)
    schedule_limit_reset(site_id, :timer.hours(1))
  end

  def execute(:enable_captcha, %{site_id: site_id}) do
    # Enable CAPTCHA for suspicious traffic
    Hawkeye.Config.set(site_id, :captcha_enabled, true)
  end

  def execute(:isolate_session, %{session_id: session_id}) do
    # Terminate suspicious session
    Hawkeye.Sessions.terminate(session_id)
    Hawkeye.Sessions.blacklist(session_id)
  end
end
```

---

## 4. Response Procedures

### 4.1 Initial Response (First 15 Minutes)

```
┌─────────────────────────────────────────────────────────────┐
│                  INITIAL RESPONSE                            │
├─────────────────────────────────────────────────────────────┤
│ 1. ACKNOWLEDGE                                               │
│    □ Acknowledge alert in monitoring system                  │
│    □ Join incident channel                                   │
│    □ Confirm severity level                                  │
│                                                              │
│ 2. ASSESS                                                    │
│    □ Identify affected systems                               │
│    □ Determine blast radius                                  │
│    □ Check for ongoing attack                                │
│                                                              │
│ 3. CONTAIN                                                   │
│    □ Implement immediate containment                         │
│    □ Preserve evidence                                       │
│    □ Document actions taken                                  │
│                                                              │
│ 4. ESCALATE                                                  │
│    □ Notify appropriate stakeholders                         │
│    □ Assemble response team                                  │
│    □ Begin incident log                                      │
└─────────────────────────────────────────────────────────────┘
```

### 4.2 Containment Actions

| Incident Type | Immediate Actions |
|---------------|-------------------|
| **Data Breach** | Revoke compromised credentials, isolate affected systems, preserve logs |
| **DDoS** | Enable aggressive rate limiting, engage Fly.io support, scale resources |
| **Unauthorized Access** | Force logout all sessions, rotate credentials, audit access logs |
| **Malware** | Isolate affected instances, snapshot for forensics, redeploy clean |
| **Service Outage** | Failover to backup, scale resources, engage on-call |

### 4.3 Containment Commands

```bash
# Emergency containment commands

# 1. Enable maintenance mode
fly secrets set MAINTENANCE_MODE=true -a hawkeye

# 2. Force all users to logout
fly ssh console -a hawkeye -C "bin/hawkeye rpc 'Hawkeye.Sessions.terminate_all()'"

# 3. Block specific IP range
fly ssh console -a hawkeye -C "bin/hawkeye rpc 'Hawkeye.Firewall.block_cidr(\"1.2.3.0/24\")'"

# 4. Rotate secrets
fly secrets set SECRET_KEY_BASE="$(mix phx.gen.secret)" -a hawkeye
fly secrets set SESSION_SIGNING_SALT="$(mix phx.gen.secret 32)" -a hawkeye

# 5. Scale down (if needed to stop attack)
fly scale count 0 -a hawkeye

# 6. Redeploy from known-good state
fly deploy --image hawkeye:last-known-good -a hawkeye
```

---

## 5. Investigation Procedures

### 5.1 Evidence Collection

```elixir
defmodule Hawkeye.Forensics do
  @moduledoc """
  Forensic evidence collection for incident investigation.
  """

  def collect_evidence(incident_id, opts \\ []) do
    time_range = Keyword.get(opts, :time_range, last_24_hours())

    %{
      incident_id: incident_id,
      collected_at: DateTime.utc_now(),
      evidence: %{
        application_logs: collect_app_logs(time_range),
        access_logs: collect_access_logs(time_range),
        database_logs: collect_db_logs(time_range),
        audit_trail: collect_audit_trail(time_range),
        system_state: capture_system_state(),
        network_captures: collect_network_data(time_range)
      }
    }
    |> encrypt_and_store()
  end

  defp collect_app_logs(time_range) do
    # Collect application logs from all instances
    Hawkeye.Logs.query(
      level: [:warning, :error],
      time_range: time_range,
      include_metadata: true
    )
  end

  defp capture_system_state do
    %{
      processes: :erlang.processes() |> length(),
      memory: :erlang.memory(),
      ports: :erlang.ports() |> length(),
      ets_tables: :ets.all() |> length(),
      connected_nodes: Node.list()
    }
  end
end
```

### 5.2 Investigation Checklist

```
□ Timeline Construction
  □ Identify first indicator of compromise
  □ Map attack progression
  □ Identify affected assets
  □ Document attacker actions

□ Root Cause Analysis
  □ Identify vulnerability exploited
  □ Determine attack vector
  □ Assess security control failures
  □ Identify contributing factors

□ Impact Assessment
  □ Data accessed/exfiltrated
  □ Systems compromised
  □ Users affected
  □ Business impact

□ Evidence Preservation
  □ Logs secured and hashed
  □ System snapshots taken
  □ Memory dumps (if applicable)
  □ Network captures preserved
```

### 5.3 Forensic Queries

```sql
-- Find suspicious access patterns
SELECT
  ip_address,
  COUNT(*) as request_count,
  COUNT(DISTINCT site_id) as sites_accessed,
  MIN(created_at) as first_seen,
  MAX(created_at) as last_seen
FROM access_logs
WHERE created_at > NOW() - INTERVAL '24 hours'
GROUP BY ip_address
HAVING COUNT(*) > 1000
ORDER BY request_count DESC;

-- Find failed authentication attempts
SELECT
  ip_address,
  user_agent,
  COUNT(*) as failed_attempts,
  array_agg(DISTINCT attempted_user) as users_tried
FROM auth_logs
WHERE success = false
  AND created_at > NOW() - INTERVAL '1 hour'
GROUP BY ip_address, user_agent
HAVING COUNT(*) > 5
ORDER BY failed_attempts DESC;

-- Find data access anomalies
SELECT
  user_id,
  COUNT(*) as records_accessed,
  COUNT(DISTINCT visitor_id) as unique_visitors
FROM data_access_logs
WHERE created_at > NOW() - INTERVAL '1 hour'
GROUP BY user_id
HAVING COUNT(*) > 100
ORDER BY records_accessed DESC;
```

---

## 6. Recovery Procedures

### 6.1 Recovery Steps

```
┌─────────────────────────────────────────────────────────────┐
│                   RECOVERY PROCEDURE                         │
├─────────────────────────────────────────────────────────────┤
│ 1. VERIFY CONTAINMENT                                        │
│    □ Confirm threat neutralized                              │
│    □ Validate no ongoing attack                              │
│    □ Review all containment measures                         │
│                                                              │
│ 2. REMEDIATE                                                 │
│    □ Patch vulnerable systems                                │
│    □ Update security controls                                │
│    □ Rotate all credentials                                  │
│    □ Update firewall rules                                   │
│                                                              │
│ 3. RESTORE                                                   │
│    □ Restore from clean backups                              │
│    □ Verify data integrity                                   │
│    □ Gradually restore services                              │
│    □ Monitor closely for recurrence                          │
│                                                              │
│ 4. VALIDATE                                                  │
│    □ Run security scans                                      │
│    □ Verify all controls operational                         │
│    □ Confirm monitoring active                               │
│    □ Test incident detection                                 │
└─────────────────────────────────────────────────────────────┘
```

### 6.2 Service Restoration

```bash
# Recovery commands

# 1. Deploy patched version
git checkout -b hotfix/incident-$(date +%Y%m%d)
# Apply fixes...
fly deploy -a hawkeye

# 2. Verify deployment
fly status -a hawkeye
fly logs -a hawkeye

# 3. Gradually restore traffic
fly scale count 1 -a hawkeye
# Monitor...
fly scale count 2 -a hawkeye
# Monitor...
fly scale count 4 -a hawkeye

# 4. Disable maintenance mode
fly secrets unset MAINTENANCE_MODE -a hawkeye

# 5. Run verification tests
mix test test/integration/ --only security
```

---

## 7. Communication

### 7.1 Internal Communication

| Audience | When | Channel | Content |
|----------|------|---------|---------|
| Response Team | Immediately | Slack #incident | Technical details |
| Engineering | 15 min | Slack #engineering | Impact, actions needed |
| Management | 30 min | Email + call | Summary, business impact |
| All Staff | 1 hour | Email | High-level notification |

### 7.2 External Communication

| Audience | When | Channel | Content |
|----------|------|---------|---------|
| Affected Customers | Within 24h | Email | Impact, actions, support |
| All Customers | Within 48h | Status page | Incident summary |
| Regulators | Per requirement | Official channels | Compliance notification |
| Public | As needed | Blog/Press | Transparent disclosure |

### 7.3 Communication Templates

```markdown
# Internal Incident Notification

**Incident ID**: INC-YYYY-MMDD-XXX
**Severity**: P[0-4]
**Status**: [Investigating | Contained | Resolved]

**Summary**: [One-line description]

**Impact**:
- Systems affected: [list]
- Users affected: [count/scope]
- Data affected: [description]

**Current Actions**:
- [Action 1]
- [Action 2]

**Next Update**: [time]

---

# Customer Notification

Subject: Security Incident Notification - [Date]

Dear Customer,

We are writing to inform you of a security incident that occurred on [date].

**What Happened**:
[Clear, factual description]

**What Information Was Involved**:
[Specific data types]

**What We Are Doing**:
[Remediation steps]

**What You Can Do**:
[Customer actions]

**For More Information**:
[Contact details]

We sincerely apologize for this incident.
```

---

## 8. Post-Incident

### 8.1 Post-Incident Review

```
┌─────────────────────────────────────────────────────────────┐
│               POST-INCIDENT REVIEW (PIR)                     │
├─────────────────────────────────────────────────────────────┤
│ Schedule: Within 72 hours of resolution                      │
│ Attendees: All IRT members + stakeholders                   │
│ Duration: 60-90 minutes                                      │
├─────────────────────────────────────────────────────────────┤
│ Agenda:                                                      │
│ 1. Timeline review (15 min)                                  │
│ 2. Root cause analysis (20 min)                              │
│ 3. Response effectiveness (15 min)                           │
│ 4. Lessons learned (15 min)                                  │
│ 5. Action items (15 min)                                     │
└─────────────────────────────────────────────────────────────┘
```

### 8.2 PIR Template

```markdown
# Post-Incident Review

**Incident ID**: INC-YYYY-MMDD-XXX
**Date**: [Review date]
**Facilitator**: [Name]

## Timeline
| Time | Event | Actor |
|------|-------|-------|
| HH:MM | First indicator | System |
| HH:MM | Detection | Monitoring |
| ... | ... | ... |

## Root Cause
[Detailed root cause analysis]

## What Went Well
- [Item 1]
- [Item 2]

## What Could Be Improved
- [Item 1]
- [Item 2]

## Action Items
| Action | Owner | Due Date | Status |
|--------|-------|----------|--------|
| [Action] | [Name] | [Date] | Open |

## Metrics
- Time to detect: [duration]
- Time to contain: [duration]
- Time to resolve: [duration]
- Total downtime: [duration]
```

### 8.3 Improvement Tracking

```elixir
defmodule Hawkeye.Incidents.Improvements do
  @moduledoc """
  Track and implement post-incident improvements.
  """

  def create_action_item(incident_id, attrs) do
    %ActionItem{
      incident_id: incident_id,
      title: attrs.title,
      description: attrs.description,
      owner: attrs.owner,
      due_date: attrs.due_date,
      priority: attrs.priority,
      status: :open
    }
    |> Repo.insert!()
  end

  def get_open_items do
    ActionItem
    |> where([a], a.status == :open)
    |> order_by([a], [asc: a.due_date, desc: a.priority])
    |> Repo.all()
  end

  def track_progress do
    %{
      total: count_all(),
      open: count_by_status(:open),
      in_progress: count_by_status(:in_progress),
      completed: count_by_status(:completed),
      overdue: count_overdue()
    }
  end
end
```

---

## 9. Regulatory Notification

### 9.1 GDPR (EU)

| Requirement | Deadline | Recipient |
|-------------|----------|-----------|
| Supervisory Authority | 72 hours | Data Protection Authority |
| Affected Individuals | "Without undue delay" | Users with high risk |

### 9.2 CCPA (California)

| Requirement | Deadline | Recipient |
|-------------|----------|-----------|
| Attorney General | 30 days (500+ CA residents) | CA AG |
| Affected Individuals | "Expeditiously" | CA residents |

### 9.3 Notification Checklist

```
□ GDPR Notification
  □ Document decision not to notify (if applicable)
  □ Prepare supervisory authority notification
  □ Submit within 72 hours
  □ Prepare individual notifications (if high risk)
  □ Send individual notifications

□ CCPA Notification
  □ Determine if threshold met (500+ CA residents)
  □ Prepare AG notification
  □ Submit within 30 days
  □ Prepare individual notifications
  □ Send individual notifications

□ Documentation
  □ Record all decisions
  □ Preserve notification copies
  □ Document delivery confirmation
```

---

## 10. Appendix

### A. Quick Reference Card

```
┌─────────────────────────────────────────────────────────────┐
│            INCIDENT RESPONSE QUICK REFERENCE                 │
├─────────────────────────────────────────────────────────────┤
│ 1. DETECT → Acknowledge alert, assess severity              │
│ 2. CONTAIN → Stop the bleeding, preserve evidence           │
│ 3. INVESTIGATE → Determine scope and root cause             │
│ 4. REMEDIATE → Fix vulnerabilities, patch systems           │
│ 5. RECOVER → Restore services, validate security            │
│ 6. LEARN → PIR, implement improvements                       │
├─────────────────────────────────────────────────────────────┤
│ Emergency Contacts:                                          │
│ • On-call: [PagerDuty link]                                 │
│ • Security: security@example.com                            │
│ • Incident Channel: #incident-response                      │
└─────────────────────────────────────────────────────────────┘
```

### B. Tool Links

| Tool | Purpose | URL |
|------|---------|-----|
| PagerDuty | On-call | https://pagerduty.example.com |
| Grafana | Monitoring | https://grafana.example.com |
| Fly.io | Infrastructure | https://fly.io/apps/hawkeye |
| Logs | Application logs | https://logs.example.com |

---

**Document Owner**: ARCHER SUPREME Protocol
**Last Review**: 2025-12-25
**Next Review**: 2026-03-25
**Tested**: [Date of last drill]

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
