+++
title = "SIEM"
weight = 52
[extra]
category = "security"
description = "Security Information and Event Management for centralized threat detection"
related_terms = ["observability", "structured-logging", "threat-intelligence", "incident-response", "telemetry", "osint"]
+++

## Definition and Overview

SIEM (Security Information and Event Management) is a security technology platform that aggregates, normalizes, correlates, and analyzes log data and security events from across an organization's entire infrastructure to detect threats, anomalies, and compliance violations in real time. SIEM systems combine two historically distinct capabilities: Security Information Management (SIM) for long-term log collection, storage, and compliance reporting, and Security Event Management (SEM) for real-time event correlation, alerting, and incident response. The convergence of these capabilities provides a centralized security operations center (SOC) with a unified view of the organization's security posture.

The fundamental value proposition of SIEM is correlation. Individual log entries from firewalls, servers, applications, and network devices are usually benign in isolation. However, when correlated across time, source, and context, they can reveal multi-step attack patterns, insider threats, lateral movement, and data exfiltration that no single log source would detect independently. A SIEM system applies rules, statistical models, and increasingly machine learning algorithms to identify these correlated patterns and generate alerts for security analysts to investigate.

Modern SIEM platforms have evolved significantly from their origins as log aggregation tools. Contemporary systems incorporate User and Entity Behavior Analytics (UEBA), Security Orchestration Automation and Response (SOAR), and threat intelligence integration. They process billions of events per day, store petabytes of historical data, and provide sub-second query performance for forensic investigation. Cloud-native SIEM platforms have further transformed the landscape by offering elastic scaling, managed infrastructure, and integration with cloud service provider security services.

The Prismatic Platform generates structured telemetry events across all 90 umbrella applications that are designed for SIEM consumption. The platform's approach to security event generation follows the principle that security observability should be built into the application rather than bolted on through external agents.

## Technical Deep Dive

### SIEM Architecture Components

A SIEM system consists of several core components working in concert:

| Component | Function | Prismatic Integration |
|-----------|----------|----------------------|
| Log Collectors | Gather events from diverse sources | Telemetry event emission across all apps |
| Normalization Engine | Convert diverse formats to common schema | Structured JSON logging with consistent schemas |
| Correlation Engine | Detect patterns across multiple events | Blue Team signal aggregator performs internal correlation |
| Rule Engine | Apply detection rules to normalized events | Color Team policies define detection logic |
| Alert Manager | Prioritize and route security alerts | Telemetry events with severity classification |
| Storage Backend | Index and retain events for compliance | TimescaleDB for time-series security data |
| Dashboard/UI | Visualize security posture and incidents | LiveView dashboards at `/perimeter` |
| Forensic Search | Investigate historical events | Meilisearch for full-text log search |

### Structured Event Generation

The Prismatic Platform generates SIEM-compatible events through its Telemetry infrastructure:

```elixir
defmodule Prismatic.Security.EventEmitter do
  @moduledoc """
  Emits structured security events compatible with SIEM ingestion.
  Events follow a consistent schema across all umbrella applications.
  """

  @type security_event :: %{
    event_id: String.t(),
    timestamp: DateTime.t(),
    source: String.t(),
    category: event_category(),
    severity: severity_level(),
    actor: String.t() | nil,
    action: String.t(),
    target: String.t() | nil,
    outcome: :success | :failure | :unknown,
    metadata: map()
  }

  @type event_category ::
    :authentication
    | :authorization
    | :data_access
    | :configuration_change
    | :system_event
    | :security_alert
    | :compliance_event

  @type severity_level :: :critical | :high | :medium | :low | :informational

  @spec emit(event_category(), String.t(), keyword()) :: :ok
  def emit(category, action, opts \\ []) do
    event = %{
      event_id: generate_event_id(),
      timestamp: DateTime.utc_now(),
      source: Keyword.get(opts, :source, node_name()),
      category: category,
      severity: Keyword.get(opts, :severity, :informational),
      actor: Keyword.get(opts, :actor),
      action: action,
      target: Keyword.get(opts, :target),
      outcome: Keyword.get(opts, :outcome, :success),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    :telemetry.execute(
      [:prismatic, :security, :event],
      %{count: 1},
      event
    )
  end

  @spec emit_auth_event(String.t(), String.t(), :success | :failure) :: :ok
  def emit_auth_event(actor, action, outcome) do
    emit(:authentication, action,
      actor: actor,
      outcome: outcome,
      severity: if(outcome == :failure, do: :medium, else: :informational)
    )
  end
end
```

### SIEM Integration Patterns

The platform supports multiple SIEM integration patterns:

```elixir
defmodule Prismatic.Security.SIEMAdapter do
  @moduledoc """
  Adapts Prismatic security events to various SIEM platform formats.
  Supports Splunk, Elastic SIEM, Microsoft Sentinel, and generic syslog.
  """

  @type siem_format :: :splunk_hec | :elastic_ecs | :sentinel | :syslog | :generic_json

  @spec format_event(security_event(), siem_format()) :: String.t()
  def format_event(event, :splunk_hec) do
    %{
      time: DateTime.to_unix(event.timestamp),
      host: event.source,
      source: "prismatic",
      sourcetype: "prismatic:security:#{event.category}",
      event: Map.from_struct(event)
    }
    |> Jason.encode!()
  end

  def format_event(event, :elastic_ecs) do
    %{
      "@timestamp" => DateTime.to_iso8601(event.timestamp),
      "event.id" => event.event_id,
      "event.category" => to_string(event.category),
      "event.action" => event.action,
      "event.outcome" => to_string(event.outcome),
      "event.severity" => severity_to_numeric(event.severity),
      "source.address" => event.source,
      "user.name" => event.actor
    }
    |> Jason.encode!()
  end

  def format_event(event, :syslog) do
    priority = syslog_priority(event.severity)
    timestamp = Calendar.strftime(event.timestamp, "%b %d %H:%M:%S")
    "#{priority}#{timestamp} #{event.source} prismatic[#{event.event_id}]: #{event.action} #{event.outcome}"
  end

  defp severity_to_numeric(:critical), do: 1
  defp severity_to_numeric(:high), do: 2
  defp severity_to_numeric(:medium), do: 3
  defp severity_to_numeric(:low), do: 4
  defp severity_to_numeric(:informational), do: 5
end
```

### Correlation Rule Examples

SIEM systems apply correlation rules to detect attack patterns. The following examples show how Prismatic events feed into SIEM correlation:

```elixir
defmodule Prismatic.Security.CorrelationPatterns do
  @moduledoc """
  Defines security correlation patterns that SIEM systems use
  to detect attack scenarios from Prismatic telemetry events.
  """

  @correlation_rules [
    %{
      name: "brute_force_detection",
      description: "Multiple failed auth attempts from same IP within 5 minutes",
      events: [{:authentication, :failure, min_count: 5}],
      window: :timer.minutes(5),
      group_by: [:actor, :source_ip],
      severity: :high
    },
    %{
      name: "privilege_escalation",
      description: "Authorization failure followed by success with elevated privileges",
      events: [
        {:authorization, :failure, role: :admin},
        {:authorization, :success, role: :admin}
      ],
      window: :timer.minutes(15),
      group_by: [:actor],
      severity: :critical
    },
    %{
      name: "security_rating_degradation",
      description: "Security rating drops by more than one grade in 24 hours",
      events: [{:security_alert, :rating_change, grade_drop: 1}],
      window: :timer.hours(24),
      group_by: [:target],
      severity: :high
    },
    %{
      name: "compliance_drift",
      description: "NIS2 or ZKB compliance score drops below threshold",
      events: [{:compliance_event, :score_change, below_threshold: true}],
      window: :timer.hours(1),
      group_by: [:framework],
      severity: :high
    }
  ]
end
```

## Architecture and Implementation

### Blue Team as Internal SIEM

The Prismatic Platform's Blue Team performs SIEM-like functions internally through the `blue-signal-aggregator` agent:

| SIEM Function | Blue Team Implementation |
|--------------|------------------------|
| Log Aggregation | Telemetry event collection across all apps |
| Event Correlation | Cross-domain signal correlation with NABLA plurality |
| Threat Detection | Drift detection, anomaly identification |
| Compliance Monitoring | NIS2/ZKB posture assessment |
| Alert Generation | Structured evidence production for Purple synthesis |

### Event Pipeline Architecture

```
Application Events → Telemetry → Structured JSON → SIEM Adapter
        |                                                |
        v                                                v
Blue Team Aggregator                        External SIEM Platform
        |                                    (Splunk/Elastic/Sentinel)
        v
Purple Team Synthesis
        |
        v
Closure Decisions
```

### Compliance Reporting

SIEM systems generate compliance reports required by regulatory frameworks. The Prismatic Platform pre-formats events for common compliance requirements:

| Framework | Event Requirements | Prismatic Coverage |
|-----------|-------------------|-------------------|
| NIS2 | Incident notification within 24 hours | Security alert events with timestamps |
| ZKB | Security measure documentation | Configuration change events |
| SOC 2 | Audit trail for all access | Authentication and authorization events |
| GDPR | Data access logging | Data access events with actor tracking |
| ISO 27001 | Information security event logging | Full security event taxonomy |

## Usage in Prismatic Platform

### Configuring SIEM Export

```elixir
# config/config.exs - SIEM integration configuration
config :prismatic, :siem,
  enabled: true,
  format: :elastic_ecs,
  endpoint: System.get_env("SIEM_ENDPOINT"),
  batch_size: 100,
  flush_interval: :timer.seconds(10),
  include_categories: [
    :authentication,
    :authorization,
    :security_alert,
    :compliance_event
  ]
```

### Generating Security Events

```elixir
# Authentication event
Prismatic.Security.EventEmitter.emit_auth_event(
  "user@example.com",
  "login",
  :success
)

# Security alert
Prismatic.Security.EventEmitter.emit(
  :security_alert,
  "rating_degradation",
  target: "example.com",
  severity: :high,
  metadata: %{from_grade: :B, to_grade: :C}
)

# Compliance event
Prismatic.Security.EventEmitter.emit(
  :compliance_event,
  "nis2_assessment_complete",
  target: "example.com",
  severity: :informational,
  metadata: %{score: 85, framework: :nis2}
)
```

## Best Practices

1. **Normalize event schemas before SIEM ingestion**. Inconsistent schemas across applications create parsing failures and correlation gaps. Use the centralized EventEmitter for all security events.

2. **Set appropriate retention periods**. Compliance frameworks specify minimum retention. NIS2 requires incident logs for at least 18 months. Configure SIEM storage accordingly.

3. **Tune correlation rules to reduce false positives**. An overwhelming number of false alerts causes alert fatigue and missed real threats. Start with high-confidence rules and refine.

4. **Integrate threat intelligence feeds**. SIEM correlation rules enriched with current threat intelligence detect known attack patterns more effectively.

5. **Test incident detection regularly**. Run simulated security scenarios (via Red Team) and verify that SIEM correctly detects and alerts on them.

## Common Pitfalls

- **Collecting everything without filtering**: Ingesting all application logs into SIEM creates noise and increases storage costs without improving detection. Focus on security-relevant events.

- **Ignoring event normalization**: Raw log formats from different applications are difficult to correlate. Invest in normalization before ingestion.

- **Not correlating across time windows**: Single-event detection misses multi-step attacks. Configure correlation rules with appropriate time windows.

- **Treating SIEM as set-and-forget**: SIEM rules require continuous tuning as the application evolves. New features introduce new event types that need corresponding detection rules.

## Related Concepts

- [Observability](@/glossary/observability.md) -- Broader monitoring practice that SIEM specializes for security
- [Structured Logging](@/glossary/structured-logging.md) -- JSON log format enabling SIEM ingestion
- [Threat Intelligence](@/glossary/threat-intelligence.md) -- External feeds enriching SIEM correlation rules
- [Telemetry](@/glossary/telemetry.md) -- Event system producing data consumed by SIEM platforms
- [Blue Team](@/glossary/blue-team.md) -- Internal SIEM-like signal aggregation and correlation
- [NIS2 Directive](@/glossary/nis2.md) -- Compliance framework requiring SIEM-level logging
- [Incident Response](@/glossary/incident-response.md) -- Workflow triggered by SIEM alerts

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)