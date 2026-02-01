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

Prismatic Detection Engine combines rule-based and statistical detection methods to identify threats, anomalies, and policy violations across platform data. It processes events from OSINT collection, security scans, and system monitoring to generate actionable findings with severity scores and recommended responses.

## Key Features

### Rule Engine
- YAML-defined detection rules
- Sigma rule compatibility for threat detection
- Multi-condition logic with temporal operators
- Rule versioning and A/B testing

### Statistical Detection
- Time-series anomaly detection
- Behavioral baseline and deviation scoring
- Clustering for pattern discovery
- Predictive models for emerging threats

### Finding Management
- Severity-scored findings with evidence
- Automatic deduplication and correlation
- False positive management and tuning
- MITRE ATT&CK technique mapping

## Usage

```elixir
# Evaluate event against rules
{:ok, findings} = PrismaticDetectionEngine.evaluate(event)

# Load detection rules
{:ok, _} = PrismaticDetectionEngine.load_rules("rules/network/*.yaml")

# Check anomaly score
{:ok, score} = PrismaticDetectionEngine.anomaly_score(entity, metrics)

# Get findings for entity
{:ok, findings} = PrismaticDetectionEngine.findings(
  entity: "example.com", severity: [:high, :critical])
```
