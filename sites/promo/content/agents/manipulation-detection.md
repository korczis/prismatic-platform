+++
title = "manipulation-detection"
weight = 243
[extra]
domain = "safety"
level = "L3"
description = "Content to analyze"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["easm", "attack-surface", "rbac", "color-teams", "trinity-gate", "aiad", "nabla-infinity", "nis2", "zkb", "no-doubts"]
domain_normalized = "security"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 132
quality_score = 31
+++

## Overview

The manipulation-detection agent operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's safety domain, responsible for real-time identification of active information manipulation campaigns. Unlike the research and forensics agents that study manipulation historically, this agent functions as the live detection layer -- continuously monitoring content streams, communication patterns, and behavioral signals to identify manipulation operations as they unfold. Early detection is critical to limiting the impact of narrative distortion, confidence manipulation, and coordinated inauthentic behavior.

Governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy.md) doctrine and built on the [AIAD](@/glossary/aiad.md) standard, the detection agent applies the [NABLA Infinity](@/glossary/nabla-infinity.md) framework's [signal plurality](@/glossary/signal-plurality.md) axiom to minimize false positives. Every detection alert requires corroboration from at least two independent signal sources before escalation. The agent publishes detection events through the platform's [telemetry](@/glossary/telemetry.md) infrastructure, enabling immediate response coordination across the [color-team](@/glossary/color-teams.md) security architecture.

## Operational Domain

The safety domain for manipulation detection encompasses real-time content analysis, behavioral pattern recognition, and coordinated activity identification across monitored channels. The agent maintains detection rulesets derived from the manipulation-research agent's technique taxonomy and continuously adapts its models as new manipulation patterns emerge. Detection operates with sub-second latency requirements to enable timely defensive response.

## Key Capabilities

- **Real-time [pattern matching](@/glossary/pattern-matching.md)** -- Applies detection signatures derived from the manipulation technique taxonomy to incoming content streams, identifying known manipulation patterns as they appear
- **Behavioral anomaly detection** -- Identifies coordinated inauthentic behavior through temporal analysis, volume anomalies, and network topology indicators that diverge from established baselines
- **Confidence-scored alerting** -- Every detection alert carries a quantified confidence score, with escalation thresholds enforced to prevent alert fatigue from low-confidence signals
- **Adaptive detection models** -- Continuously incorporates new technique signatures from research outputs and forensic findings, evolving detection capabilities alongside manipulation tactics
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-tuning detection thresholds based on false-positive feedback loops
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for detection event publishing and monitoring dashboard feeds

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to issue detection alerts and trigger investigation workflows across security subsystems.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/manipulation-detect scan` | Initiate targeted detection scan on specified content | L3+ |
| `/manipulation-detect status` | Display current detection pipeline status and alert counts | L3+ |
| `/manipulation-detect threshold` | View or adjust detection [confidence threshold](@/glossary/confidence-threshold.md)s | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [manipulation-research](@/agents/manipulation-research.md) | Consumes technique taxonomy for detection rule generation |
| [manipulation-forensics](@/agents/manipulation-forensics.md) | Escalates confirmed detections for forensic investigation |
| [blue-drift-detector](@/agents/red-drift-inducer.md) | Shares behavioral drift signals for cross-domain correlation |
| [red-scenario-generator](@/agents/red-scenario-generator.md) | Receives adversarial scenarios for detection model stress testing |

## Enforcement

Detection outputs are held to [Trinity Gate](@/glossary/trinity-gate.md) validation standards. False-positive rates are tracked and must remain below defined thresholds. Under the [NO MERCY](@/glossary/no-mercy.md) doctrine, any detection pipeline degradation triggers immediate investigation and remediation through the [SEADF](@/glossary/seadf.md) self-healing subsystem.
