+++
title = "Prismatic Manipulation"
weight = 56
[extra]
icon = "exclamation-triangle"
color = "red"
description = "Manipulation detection and social engineering analysis for defensive operations"
category = "Security"
files = "110"
status = "Development"
+++

## Overview

Prismatic Manipulation provides defensive analysis capabilities for detecting social engineering attempts, manipulation tactics, and deceptive communication patterns. It analyzes communication content for manipulation indicators, scoring the likelihood of deceptive intent for security awareness and [incident response](@/glossary/incident-response.md). While [Prismatic Influence](@/apps/prismatic-influence.md) operates at the strategic level of coordinated campaigns, Manipulation focuses on the tactical level -- individual communications, specific phishing attempts, and targeted social engineering against personnel.

The module implements a multi-layered detection framework based on established influence psychology research, including Cialdini's six principles of persuasion (reciprocity, commitment, social proof, authority, liking, scarcity). Each incoming communication is analyzed for the presence and intensity of these manipulation vectors, producing a structured score that security teams can use for triage. A message scoring high on authority impersonation and urgency pressure, for example, is flagged with higher confidence than one exhibiting only mild scarcity language.

Beyond detection, Manipulation serves a training function. It generates realistic but safe social engineering examples that organizations can use for security awareness training. These examples are parameterized by tactic type, sophistication level, and industry context, allowing training programs to evolve alongside the actual threat landscape rather than relying on static, easily-recognized examples.

## Architecture

The module is built around a **Detection Pipeline** and a **Training Generator**. The Detection Pipeline accepts raw communication content (emails, messages, documents), applies NLP preprocessing, extracts manipulation features using a configurable feature extractor, and scores the result using a weighted model trained on labeled social engineering datasets. The Training Generator inverts this pipeline -- given a tactic specification and difficulty level, it produces synthetic communications that exhibit those tactics for training purposes.

Both components run as supervised GenServers with the Detection Pipeline accepting async submissions through a [Broadway](@/glossary/broadway.md)-backed queue for high-throughput email scanning.

## Key Features

### Detection Capabilities
- Phishing email analysis scoring based on sender authenticity, URL analysis, and content patterns
- Social engineering tactic identification mapping communications to specific influence techniques
- Pretexting pattern recognition detecting false identity claims and fabricated scenarios
- Urgency and pressure manipulation detection identifying artificial deadline and consequence framing

### Analysis Framework
- Cialdini's six influence principles mapping with per-principle intensity scoring
- Communication authenticity scoring comparing linguistic patterns against sender baselines
- Sender reputation assessment using historical communication patterns and domain intelligence
- Historical pattern comparison identifying recurring social engineering campaigns against the organization

### Defensive Response
- Automated phishing alert generation with structured triage information for security teams
- Security awareness training content generation parameterized by tactic and difficulty level
- Incident classification support categorizing detected manipulation by severity and technique
- Threat actor profiling from observed tactics, techniques, and procedures (TTPs)

## Usage

```elixir
# Analyze a communication for manipulation indicators
{:ok, analysis} = PrismaticManipulation.analyze(email_content,
  context: %{sender: sender_address, subject: subject_line})
# => %{manipulation_score: 0.82,
#      tactics: [:urgency, :authority_impersonation],
#      phishing: true,
#      confidence: 0.91,
#      cialdini_scores: %{authority: 0.9, scarcity: 0.7, reciprocity: 0.1}}

# Batch scan an email inbox for social engineering
{:ok, results} = PrismaticManipulation.scan_inbox(
  mailbox: "security@example.com",
  period: :last_24h,
  threshold: 0.6)

# Assess sender reputation from historical patterns
{:ok, reputation} = PrismaticManipulation.sender_reputation(email_address,
  factors: [:domain_age, :authentication, :historical_scores])

# Generate training material for security awareness
{:ok, example} = PrismaticManipulation.training_example(
  tactic: :pretexting,
  difficulty: :advanced,
  industry: :financial_services)
```

## Integration Points

Manipulation detection complements [Prismatic Influence](@/apps/prismatic-influence.md) strategic campaign analysis with tactical communication-level assessment. Detected social engineering attempts are logged in [Prismatic CER](@/apps/prismatic-cer.md) as security incidents for compliance reporting. The [Prismatic Deduction](@/apps/prismatic-deduction.md) rules engine evaluates manipulation scores as inputs to entity risk classification. Alert volume is managed through [Prismatic Suppression](@/apps/prismatic-suppression.md) to prevent analyst fatigue from high-volume email scanning.

## Related Components

- [Prismatic Influence](@/apps/prismatic-influence.md) -- Strategic influence operation detection complementing tactical manipulation analysis
- [Prismatic CER](@/apps/prismatic-cer.md) -- Security incident logging for detected social engineering attempts
- [Prismatic Deduction](@/apps/prismatic-deduction.md) -- Rule-based risk classification using manipulation scores
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Alert noise management for high-volume communication scanning

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures manipulation detection claims are backed by verifiable evidence chains
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alert lifecycle for detected social engineering attempts
- [GitLab Security Specialist](@/agents/gitlab-security-specialist-agent.md) -- Security posture assessment complementing manipulation detection

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-domain intelligence fusion for correlating manipulation indicators across sources
- [Color Teams](@/capabilities/color-teams.md) -- Adversarial simulation validating manipulation detection effectiveness
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous monitoring of communication channels for manipulation patterns
