+++
title = "Prismatic Detection Engine"
weight = 46
[extra]
icon = "magnifying-glass-circle"
color = "amber"
description = "Rule-based and ML detection engine for threats, anomalies, and policy violations"
category = "Security"
files = "250"
status = "Production"
+++

## Overview

Prismatic Detection Engine combines rule-based and statistical detection methods to identify threats, anomalies, and policy violations across all platform intelligence streams. It processes events from [OSINT](@/glossary/osint.md) collection, security scans, and system monitoring to generate actionable findings with severity scores, evidence links, and recommended response actions.

The engine supports two complementary detection paradigms. Rule-based detection uses YAML-defined rules with Sigma compatibility for precise, deterministic matching against known threat patterns. Statistical detection employs time-series anomaly scoring, behavioral baseline deviation, and clustering algorithms to surface previously unknown threats that evade signature-based approaches. Both paradigms feed findings into a unified management layer that handles deduplication, correlation, and MITRE ATT&CK technique mapping.

Detection rules are version-controlled and support A/B testing, allowing security teams to evaluate new detection logic against historical data before promoting rules to production. The engine integrates tightly with [Prismatic Signals](@/apps/prismatic-signals.md) for real-time event ingestion and with [Prismatic Traits](@/apps/prismatic-traits.md) for behavioral baseline computation.

## Architecture

```
Event Sources → Ingestion Layer → Detection Pipeline → Finding Store
      ↓               ↓                  ↓                  ↓
  OSINT Data      Normalization     Rule Engine         Deduplication
  Scan Results    Schema Mapping    Anomaly Detector    Correlation
  System Events   Enrichment        Pattern Matcher     ATT&CK Mapping
                                         ↓
                                  Alert Generation
```

The pipeline is built on [GenStage](@/glossary/genstage.md) for [backpressure](@/glossary/backpressure.md)-aware processing. Each detection stage runs as a supervised [OTP](@/glossary/otp.md) process, enabling independent scaling of rule evaluation and statistical computation based on load.

## Key Features

### Rule Engine
- YAML-defined detection rules with multi-condition logic
- Sigma rule compatibility for industry-standard threat detection
- Temporal operators for sequence-based and time-windowed rules
- Rule versioning, A/B testing, and effectiveness scoring

### Statistical Detection
- Time-series anomaly detection using z-score and CUSUM algorithms
- Behavioral baseline computation with configurable training windows
- Clustering for pattern discovery across entity populations
- Predictive models for emerging threat trajectory analysis

### Finding Management
- Severity-scored findings with linked evidence artifacts
- Automatic deduplication across detection methods and time windows
- False positive management with feedback-driven tuning
- MITRE ATT&CK technique mapping for standardized threat classification

## Usage

```elixir
# Evaluate an event against all active detection rules
{:ok, findings} = PrismaticDetectionEngine.evaluate(event)

# Load detection rules from YAML directory
{:ok, loaded} = PrismaticDetectionEngine.load_rules("rules/network/*.yaml")
# => %{loaded: 47, valid: 45, errors: 2}

# Compute anomaly score for entity metrics
{:ok, score} = PrismaticDetectionEngine.anomaly_score(entity, metrics)
# => %{score: 3.2, baseline: 1.1, deviation: :high}

# Query findings for a specific entity
{:ok, findings} = PrismaticDetectionEngine.findings(
  entity: "example.com",
  severity: [:high, :critical],
  from: ~U[2026-01-01 00:00:00Z]
)
```

## Integration Points

- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Real-time event stream ingestion for detection processing
- **[Prismatic Traits](@/apps/prismatic-traits.md)** -- Behavioral baselines for anomaly detection thresholds
- **[Prismatic IR PVM](@/apps/prismatic-ir-pvm.md)** -- Finding escalation triggers incident creation
- **[Prismatic OSINT Monitoring](@/apps/prismatic-osint-monitoring.md)** -- OSINT change events as detection inputs

## Related Components

- [Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md) -- [Security rating](@/glossary/security-rating.md) adjustments based on detection findings
- [Prismatic Safety](@/apps/prismatic-safety.md) -- Safety constraints on automated detection responses
- [Prismatic Hawkeye](@/apps/prismatic-hawkeye.md) -- Visitor behavior detection for web threat analysis

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Configures detection rule alerting thresholds, finding severity routing, and false positive management workflows
- [GitLab Security Specialist Agent](@/agents/gitlab-security-specialist-agent.md) -- Reviews detection rule logic for security coverage gaps and validates MITRE ATT&CK technique mapping accuracy
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes detection rule effectiveness scores and recommends A/B testing strategies for rule optimization

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Correlates detection findings across rule-based and statistical methods into unified threat assessments
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Provides real-time event ingestion and detection pipeline monitoring through GenStage backpressure-aware processing
- [Color Teams](@/capabilities/color-teams.md) -- Red Team attack patterns feed detection rule development while Blue Team validates detection coverage
