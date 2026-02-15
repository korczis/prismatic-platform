+++
title = "AIAD Agent: session"
weight = 371
[extra]
domain = "critical"
level = "L3"
description = "Session lifecycle management agent creating GitLab issues for every Claude Code session with automatic progress tracking, context persistence, and session discipline enforcement"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "whitepaper"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "color-teams", "seadf", "telemetry", "osint", "genserver"]
domain_normalized = "general"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 1650
quality_score = 92
+++

## Overview

The [AIAD](@/glossary/aiad.md) Session Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Critical domain of the Prismatic Platform. This agent enforces mandatory session discipline by creating GitLab issues for every Claude Code session, tracking progress automatically through step-by-step updates, and persisting session context to `.claude/session-context/` for cross-session continuity. In a development process where LLM-assisted coding sessions produce significant platform changes, untracked sessions represent an unacceptable governance gap.

The session tracking mandate addresses a fundamental challenge in LLM-assisted development: accountability and traceability. Every session that modifies the platform must have a corresponding GitLab issue that documents objectives, tracks progress, records decisions, and preserves the session context for future reference. This requirement is not bureaucratic overhead -- it is the mechanism by which the platform maintains an auditable record of its own evolution. When a decision made three months ago needs to be revisited, the session context provides the rationale, alternatives considered, and evidence evaluated at the time.

The agent implements the Mandatory Session Discipline Protocol defined in the platform's CLAUDE.md governance document. This protocol requires GitLab issue creation at session start, continuous commits pushed to remote during work, local testing before every commit, all git hooks passing without bypass, and session context saved at session end. The Session Agent automates and enforces each of these requirements, preventing sessions from operating outside the governance framework.

## Operational Domain

The Critical domain encompasses operations where failure or non-compliance creates immediate platform risk. Session tracking is classified as critical because untracked sessions can introduce unreviewed changes, bypass quality gates, and create gaps in the platform's decision history. The Session Agent operates across all development contexts -- feature development, bug fixes, maintenance, and exploration sessions all require tracking.

## Key Capabilities

- **Automatic GitLab issue creation** generating structured issues at session start with objectives, estimated scope, affected components, and milestone association, using the GitLab API through configured project credentials
- **Step-by-step progress tracking** updating GitLab issues with progress notes as work proceeds, including files modified, tests executed, and decisions made during the session
- **Session context persistence** saving structured session summaries to `.claude/session-context/YYYY-MM-DD-{description}-session.md` including objectives, actions taken, files modified, deliverables, key decisions, and recommended next steps
- **Context loading at session start** reading the most recent session context file to provide continuity across sessions, enabling multi-session work on complex features without losing accumulated context
- **Commit discipline enforcement** verifying that commits are made frequently (not batched), pushed to remote immediately, and that all git hooks pass without `--no-verify` bypass flags
- **Session lifecycle telemetry** emitting [telemetry](@/glossary/telemetry.md) events under `[:prismatic_claude, :session_lifecycle, *]` for session start, progress, commit, push, and end events

## Technical Architecture

The Session Agent integrates with the `PrismaticClaude.SessionLifecycle` GenServer that manages session state through a hook-based architecture with priority ordering and circuit breaker protection.

```elixir
defmodule PrismaticClaude.SessionLifecycle do
  use GenServer

  @session_phases [:start, :pre_command, :post_command, :end]

  def start_session(objectives, opts \\ []) do
    GenServer.call(__MODULE__, {:start_session, objectives, opts})
  end

  def record_progress(description, artifacts \\ []) do
    GenServer.cast(__MODULE__, {:progress, description, artifacts})
  end

  def end_session(summary) do
    GenServer.call(__MODULE__, {:end_session, summary})
  end

  @impl true
  def handle_call({:start_session, objectives, opts}, _from, state) do
    with {:ok, issue} <- create_gitlab_issue(objectives, opts),
         {:ok, context} <- load_latest_context(),
         :ok <- run_startup_hooks(state.hooks) do
      {:reply, {:ok, issue}, %{state | active_issue: issue, context: context}}
    end
  end
end
```

The hook system supports registration of custom session lifecycle hooks with priority ordering (0-100) and enable/disable controls per hook. Default hooks implement the mandatory session discipline requirements: GitLab issue creation, context loading, quality baseline execution (`mix autoheal.baseline`), and autoevolve status check. A circuit breaker protects against cascading failures from flaky external services (GitLab API timeouts, mix task failures), automatically opening after 3 failures and resetting after 60 seconds.

## Decision Framework

| Session Event | Required Action | Enforcement Level |
|--------------|----------------|-------------------|
| Session start | Create GitLab issue | BLOCKING -- session cannot proceed |
| Code change | Run local tests | BLOCKING -- commit prevented |
| Tests pass | Commit immediately | MANDATORY -- no batching |
| Commit created | Push to remote | MANDATORY -- no local-only commits |
| Hook failure | Fix and retry (no bypass) | ABSOLUTE -- `--no-verify` forbidden |
| Session end | Save context, update issue | MANDATORY -- session incomplete without |

## Authority Level

**L3** - Strategic Command. The Session Agent holds multi-domain coordination authority for session governance across all development activities. This permits the agent to enforce session discipline requirements regardless of which domain the session targets, to create and update GitLab issues across project milestones, and to access session context files across the entire `.claude/` directory structure.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [absolute-enforcement-commander-v6](@/agents/absolute-enforcement-commander-v6.md) | Quality Integration | Session commit discipline integrates with quality gate enforcement |
| [aiad-auto-evolution-supreme](@/agents/aiad-auto-evolution-supreme.md) | Evolution Trigger | Sessions trigger platform evolution assessment at start and end |
| [aiad-dashboard-commander](@/agents/aiad-dashboard-commander.md) | Visibility | Session status displayed on ecosystem monitoring dashboards |
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Compliance Alert | Routes session discipline violations to appropriate escalation paths |

## Performance Characteristics

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **Issue creation time** | < 5s | < 10s | Time to create GitLab issue at session start |
| **Context load time** | < 1s | < 2s | Time to read and parse latest session context |
| **Progress update latency** | < 2s | < 5s | Time to update GitLab issue with progress note |
| **Context save time** | < 1s | < 2s | Time to persist session context at session end |
| **Session tracking compliance** | > 95% | 100% | Percentage of sessions with GitLab issues |
| **Hook success rate** | > 98% | > 99% | Percentage of lifecycle hooks executing successfully |

## Enforcement

All session operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine at absolute enforcement level. Sessions without GitLab issues are blocked -- the session cannot proceed without a tracking ticket. The `--no-verify` flag is absolutely forbidden on git commit and push operations. Batching multiple changes into a single commit is forbidden; atomic commits are required. Unpushed commits at session end constitute a session discipline violation requiring immediate remediation. Failed hooks must be fixed and retried, not bypassed. Every session produces a persistent context artifact that enables future sessions to build on accumulated work rather than starting from scratch. The Session Agent itself is monitored -- if session tracking fails due to infrastructure issues, the circuit breaker ensures graceful degradation while alerting operators to the tracking gap.

## Related Resources

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard governing session agents
- [NO MERCY](@/capabilities/no-mercy.md) -- Quality enforcement doctrine with session discipline requirements
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Session lifecycle telemetry events
- [Architecture Overview](@/architecture/_index.md) -- Platform architecture including session lifecycle
- [Commands](@/commands/_index.md) -- Session-related commands and slash operations
- [Glossary](@/glossary/_index.md) -- Technical terminology and concepts

