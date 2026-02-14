+++
title = "session-debrief-specialist"
weight = 370
[extra]
domain = "p0-critical"
level = "L3"
description = "Autonomous AIAD agent for p0-critical operations"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 135
quality_score = 31
+++

## Overview

The session-debrief-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's P0-critical operational domain, responsible for capturing, structuring, and persisting the knowledge artifacts generated during each Claude development session. Every session produces decisions, code changes, architectural insights, and contextual understanding that would be lost without systematic debriefing. This agent ensures that session intelligence is preserved in structured formats that enable cross-session continuity and prevent knowledge regression.

Governed by the [AIAD](@/glossary/aiad.md) standard and the platform's Mandatory [Session Discipline](@/glossary/session-discipline.md) [Protocol](@/glossary/protocol.md), the session-debrief-specialist enforces the requirement that every session produces a persistent context record stored in `.claude/session-context/`. The [NO MERCY](@/glossary/no-mercy.md) doctrine applies to session documentation: no session ends without a debrief artifact, no debrief is accepted without covering objectives, actions, files modified, decisions made, and recommended next steps.

## Operational Domain

The P0-critical session management domain covers the complete session lifecycle: context loading at session start, progressive knowledge capture during the session, and structured debrief generation at session end. The agent interacts with the Stack-Based Conversation Mode infrastructure to extract frame-level decision records and the Session Lifecycle [GenServer](@/glossary/genserver.md) to trigger mandatory debriefing workflows. Session context files follow standardized naming (`YYYY-MM-DD-{description}-session.md`) and format conventions.

## Key Capabilities

- **Automated context extraction** -- Analyzes session activity to extract key decisions, file modifications, architectural changes, and unresolved questions without requiring manual summarization
- **Structured debrief generation** -- Produces session debrief documents with standardized sections: objectives, actions taken, files modified, deliverables, key decisions, open questions, and recommended next steps
- **Cross-session continuity** -- Loads and integrates previous session contexts to maintain knowledge continuity, preventing redundant investigation and decision reversal
- **[Quality DNA](@/glossary/quality-dna.md) updates** -- Propagates session outcomes into the platform's Quality DNA persistence layer at `.claude/quality-dna/current-state.json`
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with triggered debrief workflows at session lifecycle boundaries
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** publishing session lifecycle events under `:prismatic_claude, :session_lifecycle` namespace

## Authority Level

**L3** - Strategic Command - P0-critical authority to enforce mandatory session debriefing and block session termination without proper context persistence.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/session debrief` | Generate session debrief for the current session | L3+ |
| `/session context` | Load and display the most recent session context | L3+ |
| `/session history` | List available session context files with summaries | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [osint-quality-feedback-coordinator](@/agents/osint-quality-feedback-coordinator.md) | Receives quality pattern observations for session-level propagation |
| [code-quality-commander](@/agents/code-quality-commander.md) | Session outcomes inform quality posture updates |
| [Mycelial Genetic Evolver Agent](@/agents/mycelial-genetic-evolver-agent.md) | Session learning feeds into evolutionary adaptation cycles |

## Enforcement

Session debriefing is P0 mandatory under the Session Discipline Protocol. The [NO MERCY](@/glossary/no-mercy.md) doctrine enforces that no session concludes without a persisted debrief artifact. Sessions without proper context saves are flagged as L2 violations. All debrief content must include traceable provenance per [NABLA Infinity](@/glossary/nabla-infinity.md) requirements.
