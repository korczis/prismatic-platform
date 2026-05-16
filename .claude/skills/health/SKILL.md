---
"name": "health"
"description": "System health monitoring and diagnostic analysis with real-time dashboards and comprehensive health checks for proactive system maintenance"
"argument-hint": "[SYSTEM-COMPONENT] [CHECK-TYPE]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "system-monitoring"
"classification": "HEALTH_MONITORING"
"operational-authority": "Multi-Agent Health Assessment + Monitoring Specialists"
"mission-type": "Comprehensive System Health Monitoring with Diagnostic Analysis"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "HEALTH REPORT + DIAGNOSTIC ANALYSIS + MONITORING DASHBOARDS + ALERT CONFIGURATION + PREVENTIVE RECOMMENDATIONS"
"requires-user-input": "false"
"interactive": "false"
"estimated-duration": "5-20 minutes"
"success-metrics": "Health status determined, issues identified, monitoring configured, alerts established"
"quality-gates": "Health check accuracy, diagnostic completeness, monitoring coverage, alert relevance"
"agent-fallbacks": "storage-architecture-expert, backend-performance-engineer, database-core-specialist"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-health-issues-first"
"batch-processing": "true"
"parallel-execution": "true"
"model": "claude-sonnet-4-20250514"
---

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/health`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# 🏥 /health - System Health Monitoring Command

| Attribute | Value |
|-----------|-------|
| **Classification** | HEALTH MONITORING |
| **Operational Authority** | Multi-Agent Health Assessment |
| **Mission Type** | Comprehensive System Health Monitoring |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | HEALTH REPORT + MONITORING DASHBOARDS |

Comprehensive system health monitoring with real-time diagnostics, performance analysis, and proactive alerting.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **System Component** | $1 (storage\|database\|web\|api\|infrastructure\|all) |
| **Check Type** | $2 (comprehensive\|performance\|security\|availability) |
| **Agent Discovery** | AUTOMATIC (health + domain experts) |
| **Monitoring Scope** | REAL-TIME (continuous health assessment) |
| **Output Format** | Dashboards, reports, alerts, recommendations |

## Command Workflow

```
USER INPUT: /health "storage-adapters" "comprehensive"
    ↓
PHASE 1: HEALTH DISCOVERY
    ├── Identify system components
    ├── Map health check requirements
    ├── Assess monitoring capabilities
    ├── Define health criteria
    └── Plan health assessment
    ↓
PHASE 2: MONITORING TEAM ASSEMBLY
    ├── Discover health specialists
    ├── Select component experts
    ├── Include performance engineers
    ├── Add security monitors
    └── Assemble health assessment team
    ↓
PHASE 3: COMPREHENSIVE HEALTH CHECKS
    ├── System availability checks
    ├── Performance metrics analysis
    ├── Resource utilization assessment
    ├── Security posture evaluation
    └── Dependency health validation
    ↓
PHASE 4: DIAGNOSTIC ANALYSIS
    ├── Health trend analysis
    ├── Anomaly detection
    ├── Root cause investigation
    ├── Performance bottleneck identification
    └── Capacity planning assessment
    ↓
PHASE 5: MONITORING CONFIGURATION
    ├── Real-time dashboard setup
    ├── Alert threshold configuration
    ├── Notification routing setup
    ├── Health metric collection
    └── Automated response configuration
    ↓
PHASE 6: HEALTH REPORT GENERATION
    ├── Current health status
    ├── Diagnostic findings
    ├── Performance recommendations
    ├── Monitoring setup summary
    └── Deliverable: Complete health package
```

## Agent Discovery Algorithm

**Health Monitoring Team Selection**:

1. **Health Expertise** (40%):
   - Always include: backend-performance-engineer (lead)
   - System monitoring → devops-operations-engineer
   - Database health → database-core-specialist
   - Application health → qa-testing-specialist

2. **Component Matching** (35%):
   - "storage" → storage-architecture-expert, storage-core-architect
   - "database" → database-core-specialist
   - "web" → phoenix-liveview-specialist, frontend-dashboard-specialist
   - "api" → backend-performance-engineer

3. **Specialized Monitoring** (25%):
   - Security health → security specialists
   - Performance health → performance optimization experts
   - Infrastructure health → infrastructure specialists
   - Business health → analytics specialists

## Health Check Categories

### 1. System Availability Health

**Purpose**: Verify all system components are operational and accessible

```bash
/health "all" "availability"
```

**Health Checks**:

```elixir
defmodule PrismaticHealth.Availability do
  @moduledoc """
  System availability health checks
  """

  def comprehensive_availability_check do
    %{
      database: check_database_availability(),
      storage_adapters: check_storage_adapters_availability(),
      web_interface: check_web_interface_availability(),
      api_endpoints: check_api_endpoints_availability(),
      external_services: check_external_services_availability(),
      infrastructure: check_infrastructure_availability()
    }
  end

  def check_database_availability do
    try do
      case Ecto.Adapters.SQL.query(Repo, "SELECT 1", []) do
        {:ok, _} ->
          %{
            status: :healthy,
            response_time: measure_db_response_time(),
            active_connections: get_active_connections(),
            connection_pool_status: get_pool_status()
          }

        {:error, reason} ->
          %{
            status: :unhealthy,
            error: reason,
            last_successful_check: get_last_successful_db_check()
          }
      end
    rescue
      exception ->
        %{
          status: :critical,
          error: Exception.message(exception),
          stack_trace: Exception.format_stacktrace(__STACKTRACE__)
        }
    end
  end

  def check_storage_adapters_availability do
    adapters = [:ets, :ecto, :meilisearch, :kuzudb]

    Enum.map(adapters, fn adapter ->
      {adapter, check_adapter_health(adapter)}
    end)
    |> Enum.into(%{})
  end

  defp check_adapter_health(adapter) do
    try do
      # Basic connectivity test
      PrismaticStorage.ping(adapter)

      %{
        status: :healthy,
        response_time: measure_adapter_response_time(adapter),
        last_operation: get_last_operation_time(adapter),
        error_rate: calculate_error_rate(adapter)
      }
    rescue
      exception ->
        %{
          status: :unhealthy,
          error: Exception.message(exception),
          last_successful_operation: get_last_successful_operation(adapter)
        }
    end
  end
end
```

**Availability Dashboard**:
```
┌─ SYSTEM AVAILABILITY DASHBOARD ─────────────────────────────────┐
│                                                                 │
│ 🟢 Database           UP    (2ms response, 45/50 connections)   │
│ 🟢 ETS Storage        UP    (0.1ms response, 0% errors)         │
│ 🟢 Ecto Storage       UP    (5ms response, 2% errors)           │
│ 🟡 Meilisearch        SLOW  (150ms response, 0% errors)         │
│ 🔴 KuzuDB            DOWN   (timeout, last seen: 5min ago)      │
│ 🟢 Web Interface      UP    (25ms response, 0.1% errors)        │
│ 🟢 API Gateway        UP    (15ms response, 0.5% errors)        │
│                                                                 │
│ Overall System Health: 🟡 DEGRADED                             │
│ Issues: KuzuDB offline, Meilisearch slow response              │
└─────────────────────────────────────────────────────────────────┘
```

---

### 2. Performance Health

**Purpose**: Monitor system performance metrics and identify bottlenecks

```bash
/health "database-connections" "performance"
```

**Performance Monitoring**:

```elixir
defmodule PrismaticHealth.Performance do
  def comprehensive_performance_check do
    %{
      response_times: analyze_response_times(),
      throughput: analyze_throughput(),
      resource_utilization: analyze_resource_utilization(),
      bottlenecks: identify_bottlenecks(),
      capacity_analysis: analyze_capacity_trends()
    }
  end

  def analyze_response_times do
    metrics = gather_response_time_metrics()

    %{
      api_endpoints: %{
        p50: metrics.api.p50,
        p95: metrics.api.p95,
        p99: metrics.api.p99,
        max: metrics.api.max,
        status: classify_response_time_health(metrics.api)
      },
      database_queries: %{
        p50: metrics.db.p50,
        p95: metrics.db.p95,
        p99: metrics.db.p99,
        slow_query_count: metrics.db.slow_queries,
        status: classify_db_performance_health(metrics.db)
      },
      storage_operations: %{
        read_latency: metrics.storage.read_p95,
        write_latency: metrics.storage.write_p95,
        throughput: metrics.storage.ops_per_second,
        status: classify_storage_performance_health(metrics.storage)
      }
    }
  end

  def identify_bottlenecks do
    [
      check_cpu_bottlenecks(),
      check_memory_bottlenecks(),
      check_io_bottlenecks(),
      check_network_bottlenecks(),
      check_database_bottlenecks()
    ]
    |> Enum.filter(& &1.severity >= :medium)
    |> Enum.sort_by(& &1.severity, :desc)
  end

  defp check_database_bottlenecks do
    metrics = DatabaseMetrics.current()

    cond do
      metrics.cpu_usage > 90 ->
        %{
          type: :database_cpu,
          severity: :critical,
          description: "Database CPU usage at #{metrics.cpu_usage}%",
          recommendation: "Scale database resources or optimize queries",
          impact: "Query response times degraded by #{metrics.response_time_increase}%"
        }

      metrics.connection_pool_usage > 85 ->
        %{
          type: :connection_pool,
          severity: :high,
          description: "Connection pool #{metrics.connection_pool_usage}% utilized",
          recommendation: "Increase connection pool size or optimize connection usage",
          impact: "New connections being queued"
        }

      true ->
        %{type: :database, severity: :none, description: "Database performance healthy"}
    end
  end
end
```

**Performance Dashboard**:
```
┌─ PERFORMANCE HEALTH DASHBOARD ──────────────────────────────────┐
│                                                                 │
│ Response Times (last 1h)                                       │
│ ├─ API Endpoints    P50: 45ms   P95: 120ms   P99: 250ms   🟢   │
│ ├─ Database Queries P50: 15ms   P95: 80ms    P99: 180ms   🟢   │
│ └─ Storage Ops      P50: 5ms    P95: 25ms    P99: 60ms    🟢   │
│                                                                 │
│ Resource Utilization                                            │
│ ├─ CPU Usage        Current: 65%    Avg: 58%    Peak: 82%  🟢   │
│ ├─ Memory Usage     Current: 4.2GB  Avg: 3.8GB  Peak: 5.1GB 🟡  │
│ ├─ Disk I/O         Read: 150MB/s  Write: 80MB/s          🟢   │
│ └─ Network          In: 50MB/s     Out: 120MB/s           🟢   │
│                                                                 │
│ Bottlenecks Detected: 1 MEDIUM severity                        │
│ └─ Memory usage trending upward (↑15% over 24h)               │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

### 3. Security Health

**Purpose**: Monitor security posture and identify potential vulnerabilities

```bash
/health "api-endpoints" "security"
```

**Security Health Monitoring**:

```elixir
defmodule PrismaticHealth.Security do
  def comprehensive_security_check do
    %{
      authentication: check_authentication_health(),
      authorization: check_authorization_health(),
      data_protection: check_data_protection_health(),
      network_security: check_network_security_health(),
      dependency_security: check_dependency_security(),
      security_events: analyze_security_events()
    }
  end

  def check_authentication_health do
    metrics = AuthMetrics.current()

    %{
      failed_login_rate: metrics.failed_logins_per_hour,
      suspicious_activity: detect_suspicious_auth_patterns(),
      token_health: check_token_expiration_patterns(),
      mfa_adoption: calculate_mfa_adoption_rate(),
      account_security: check_account_security_issues(),
      status: classify_auth_health(metrics)
    }
  end

  def detect_suspicious_auth_patterns do
    recent_events = AuthEvents.last_24_hours()

    [
      detect_brute_force_attempts(recent_events),
      detect_credential_stuffing(recent_events),
      detect_account_takeover_attempts(recent_events),
      detect_unusual_login_patterns(recent_events)
    ]
    |> Enum.filter(& &1.severity >= :medium)
  end

  def check_dependency_security do
    # Check for known vulnerabilities in dependencies
    vulnerabilities = SecurityScanner.scan_dependencies()

    %{
      total_vulnerabilities: length(vulnerabilities),
      critical_vulnerabilities: count_by_severity(vulnerabilities, :critical),
      high_vulnerabilities: count_by_severity(vulnerabilities, :high),
      medium_vulnerabilities: count_by_severity(vulnerabilities, :medium),
      outdated_dependencies: find_outdated_dependencies(),
      security_advisories: get_active_security_advisories()
    }
  end
end
```

**Security Dashboard**:
```
┌─ SECURITY HEALTH DASHBOARD ─────────────────────────────────────┐
│                                                                 │
│ Authentication Health                                           │
│ ├─ Failed Login Rate    12/hour (normal baseline: 8/hour)  🟡   │
│ ├─ Suspicious Activity  2 patterns detected                🟡   │
│ ├─ MFA Adoption        87% (target: 95%)                   🟡   │
│ └─ Token Health        98.5% valid tokens                  🟢   │
│                                                                 │
│ Vulnerability Status                                            │
│ ├─ Critical CVEs       0 (last scan: 2h ago)               🟢   │
│ ├─ High Severity       2 (Phoenix 1.6.15 → 1.7.x)         🟡   │
│ ├─ Medium Severity     5 (various dependencies)            🟡   │
│ └─ Outdated Deps       8 packages need updates             🟡   │
│                                                                 │
│ Security Events (24h)                                           │
│ ├─ Brute Force Attempts  3 (blocked by rate limiting)      🟢   │
│ ├─ Unusual Login Patterns 1 (geographic anomaly)           🟡   │
│ └─ Data Access Violations 0                                🟢   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

### 4. Infrastructure Health

**Purpose**: Monitor underlying infrastructure and system resources

```bash
/health "infrastructure" "comprehensive"
```

**Infrastructure Monitoring**:

```elixir
defmodule PrismaticHealth.Infrastructure do
  def comprehensive_infrastructure_check do
    %{
      server_health: check_server_health(),
      storage_health: check_storage_health(),
      network_health: check_network_health(),
      service_health: check_service_health(),
      backup_health: check_backup_health(),
      monitoring_health: check_monitoring_health()
    }
  end

  def check_server_health do
    servers = InfrastructureManager.list_servers()

    Enum.map(servers, fn server ->
      {server.name, %{
        status: server.status,
        uptime: server.uptime,
        cpu_usage: server.cpu_usage,
        memory_usage: server.memory_usage,
        disk_usage: server.disk_usage,
        load_average: server.load_average,
        health_score: calculate_server_health_score(server)
      }}
    end)
    |> Enum.into(%{})
  end

  def check_storage_health do
    %{
      disk_usage: check_disk_usage(),
      disk_performance: check_disk_performance(),
      backup_status: check_backup_status(),
      replication_status: check_replication_status(),
      data_integrity: check_data_integrity()
    }
  end

  defp check_disk_usage do
    disks = SystemInfo.disk_usage()

    Enum.map(disks, fn {mount_point, usage} ->
      status = cond do
        usage.percentage > 90 -> :critical
        usage.percentage > 80 -> :warning
        true -> :healthy
      end

      {mount_point, %{
        total: usage.total,
        used: usage.used,
        available: usage.available,
        percentage: usage.percentage,
        status: status
      }}
    end)
    |> Enum.into(%{})
  end
end
```

## Health Monitoring Dashboards

### Real-Time Health Dashboard

```javascript
// Real-time health monitoring with Chart.js
class HealthDashboard {
  constructor() {
    this.charts = {};
    this.setupCharts();
    this.startRealTimeUpdates();
  }

  setupCharts() {
    // Response time chart
    this.charts.responseTime = new Chart(
      document.getElementById('responseTimeChart'),
      {
        type: 'line',
        data: {
          labels: [],
          datasets: [
            {
              label: 'API Response Time (P95)',
              data: [],
              borderColor: 'rgb(75, 192, 192)',
              backgroundColor: 'rgba(75, 192, 192, 0.2)'
            },
            {
              label: 'Database Response Time (P95)',
              data: [],
              borderColor: 'rgb(255, 99, 132)',
              backgroundColor: 'rgba(255, 99, 132, 0.2)'
            }
          ]
        },
        options: {
          responsive: true,
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Response Time (ms)'
              }
            }
          },
          plugins: {
            title: {
              display: true,
              text: 'Real-Time Response Times'
            }
          }
        }
      }
    );

    // Resource utilization chart
    this.charts.resources = new Chart(
      document.getElementById('resourceChart'),
      {
        type: 'doughnut',
        data: {
          labels: ['CPU', 'Memory', 'Disk', 'Network'],
          datasets: [{
            data: [0, 0, 0, 0],
            backgroundColor: [
              'rgba(255, 99, 132, 0.8)',
              'rgba(54, 162, 235, 0.8)',
              'rgba(255, 205, 86, 0.8)',
              'rgba(75, 192, 192, 0.8)'
            ]
          }]
        },
        options: {
          responsive: true,
          plugins: {
            title: {
              display: true,
              text: 'Resource Utilization'
            }
          }
        }
      }
    );
  }

  startRealTimeUpdates() {
    // Update charts every 30 seconds
    setInterval(() => {
      this.updateHealthMetrics();
    }, 30000);

    // Initial update
    this.updateHealthMetrics();
  }

  async updateHealthMetrics() {
    try {
      const response = await fetch('/api/health/metrics');
      const metrics = await response.json();

      this.updateResponseTimeChart(metrics.response_times);
      this.updateResourceChart(metrics.resource_utilization);
      this.updateHealthStatus(metrics.overall_health);
    } catch (error) {
      console.error('Failed to update health metrics:', error);
      this.showHealthError();
    }
  }

  updateHealthStatus(healthStatus) {
    const statusElement = document.getElementById('overall-health-status');
    const statusMap = {
      healthy: { color: 'green', icon: '🟢', text: 'HEALTHY' },
      degraded: { color: 'yellow', icon: '🟡', text: 'DEGRADED' },
      unhealthy: { color: 'red', icon: '🔴', text: 'UNHEALTHY' }
    };

    const status = statusMap[healthStatus.status];
    statusElement.innerHTML = `
      ${status.icon} System Health: ${status.text}
      <div class="health-details">
        ${healthStatus.issues.map(issue => `<div>• ${issue}</div>`).join('')}
      </div>
    `;
  }
}

// Initialize dashboard when page loads
document.addEventListener('DOMContentLoaded', () => {
  new HealthDashboard();
});
```

## Alert Configuration

### Health Alert Rules

```elixir
defmodule PrismaticHealth.Alerts do
  @moduledoc """
  Health monitoring alert configuration and management
  """

  def default_alert_rules do
    [
      # Critical alerts (immediate notification)
      %{
        name: "System Down",
        condition: "availability < 50%",
        severity: :critical,
        notification: [:sms, :email, :slack],
        escalation_time: 0
      },
      %{
        name: "Database Connection Failure",
        condition: "database_availability == false",
        severity: :critical,
        notification: [:sms, :email, :slack],
        escalation_time: 0
      },

      # High severity alerts (5 minute escalation)
      %{
        name: "High Response Time",
        condition: "api_response_time_p95 > 1000",
        severity: :high,
        notification: [:email, :slack],
        escalation_time: 300
      },
      %{
        name: "High Error Rate",
        condition: "error_rate > 5%",
        severity: :high,
        notification: [:email, :slack],
        escalation_time: 300
      },

      # Warning alerts (15 minute escalation)
      %{
        name: "High Resource Usage",
        condition: "cpu_usage > 80% OR memory_usage > 85%",
        severity: :warning,
        notification: [:slack],
        escalation_time: 900
      },
      %{
        name: "Storage Space Low",
        condition: "disk_usage > 80%",
        severity: :warning,
        notification: [:slack],
        escalation_time: 900
      }
    ]
  end

  def configure_alert_channels do
    %{
      slack: %{
        webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
        channel: "#alerts",
        mention_on_critical: true
      },
      email: %{
        smtp_server: System.get_env("SMTP_SERVER"),
        from_address: "alerts@prismatic.com",
        critical_recipients: ["oncall@company.com"],
        high_recipients: ["engineering@company.com"]
      },
      sms: %{
        provider: "twilio",
        critical_numbers: ["+1234567890"]
      }
    }
  end
end
```

## Quality Gates

```
GATE 1: HEALTH CHECK ACCURACY
├── All system components assessed
├── Health metrics accurately measured
├── Status classifications correct
├── Response time measurements valid
└── PASS/FAIL

GATE 2: DIAGNOSTIC COMPLETENESS
├── Root cause analysis thorough
├── Performance bottlenecks identified
├── Security issues detected
├── Capacity trends analyzed
└── PASS/FAIL

GATE 3: MONITORING COVERAGE
├── All critical components monitored
├── Alert thresholds appropriate
├── Notification routing configured
├── Dashboard visibility adequate
└── PASS/FAIL

GATE 4: ALERT RELEVANCE
├── Alert rules appropriate for severity
├── Escalation procedures defined
├── False positive rate acceptable
├── Response procedures documented
└── PASS/FAIL
```

## Deliverable Structure

```
health-monitoring-[component]-[timestamp]/
├── health-summary.md
├── availability-report/
│   ├── component-availability.md
│   ├── uptime-analysis.md
│   ├── service-dependencies.md
│   └── availability-trends.md
├── performance-analysis/
│   ├── response-time-analysis.md
│   ├── throughput-analysis.md
│   ├── resource-utilization.md
│   └── bottleneck-analysis.md
├── security-assessment/
│   ├── security-posture.md
│   ├── vulnerability-scan.md
│   ├── threat-analysis.md
│   └── compliance-status.md
├── monitoring-setup/
│   ├── dashboard-configuration.md
│   ├── alert-rules.md
│   ├── notification-setup.md
│   └── monitoring-coverage.md
└── HEALTH-MONITORING-SUMMARY.md
```

## Performance Metrics

- **Health Check Execution**: 30-180s (depending on scope)
- **Agent Discovery**: <500ms
- **Diagnostic Analysis**: 2-5 minutes
- **Dashboard Setup**: 1-3 minutes
- **Alert Configuration**: 1-2 minutes
- **Total**: 5-20 minutes

## Related Commands

- `/health` → `/emergency` (escalate critical health issues)
- `/health` → `/optimize` (address performance issues)
- `/health` → `/fix` (resolve identified problems)
- `/health` → `/architect` (architectural health improvements)

## Configuration

```bash
/health "component" "check-type" --monitoring-setup --alert-config --dashboard
```

**Flags**:
- `--monitoring-setup` - Configure ongoing monitoring
- `--alert-config` - Set up alerting rules
- `--dashboard` - Create real-time dashboard
- `--historical` - Include historical trend analysis
- `--security-scan` - Include comprehensive security assessment

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
