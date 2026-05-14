+++
title = "Agent Registry Hub"
description = "Interactive registry of 552 AIAD agents across 16 operational domains with live status, deployment monitoring, command execution, and per-agent telemetry."
weight = 10
redirect_url = "/hub/agents"

[extra]
category = "platform-redirect"
tags = ["agents", "registry", "interactive", "live-data", "aiad", "supervisor", "otp", "command-execution"]
platform_path = "/hub/agents"
static_equivalent = "/agents/"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-05-04"
keywords = ["Agent", "Registry", "Hub", "AIAD", "OTP supervisor", "GenServer", "command execution", "live status", "Prismatic Platform", "agent levels", "domain classification"]
quality_score = 90
see_also = ["agents/_index", "commands/_index", "capabilities/_index", "academy/_index"]
glossary_terms = ["aiad", "agent", "supervisor", "genserver", "otp", "command", "domain", "telemetry", "process-tree", "restart-strategy"]
image = "/images/sections/hub.png"
image_alt = "Agent Registry Hub - Interactive view of 552 AIAD agents"

[taxonomies]
categories = ["platform"]
tags = ["agents", "registry", "interactive", "aiad"]
+++

# Agent Registry Hub

The **Agent Registry Hub** is the live, interactive view of every AIAD (AI-Assisted Development) agent supervised by the Prismatic Platform. While the static **[Agent Documentation](@/agents/_index.md)** describes what each agent is for, the Hub shows what each agent is *doing right now* — current state, recent activity, command queue depth, and per-agent telemetry pulled directly from the OTP supervision tree.

## What You Get From the Hub

The Hub is a Phoenix LiveView mount that subscribes to the platform's `:agent_registry` PubSub topic. Every state transition — agent started, agent crashed, command dispatched, command completed — propagates over WebSockets to all connected operators within milliseconds. There is no polling and no refresh cadence; the UI reflects platform reality at the moment you observe it.

This live view exposes detail that static docs cannot:

- **Process state**: which agents are currently `:active` (handling a request), `:idle` (waiting for work), `:busy` (queue saturated), or `:crashed` (awaiting supervisor restart). The state badge is color-coded and ARIA-announced for screen readers.
- **Restart count**: how many times an agent has been restarted by its supervisor since boot. A high restart count usually indicates a flaky external dependency (a third-party API that the agent calls), a malformed input pattern that the agent does not yet handle, or an unintended side-effect interaction between the agent and the OTP scheduler.
- **Mailbox depth**: number of messages queued in the agent's mailbox. Sustained mailbox growth means the agent is producing slower than callers are dispatching; investigate via the linked telemetry chart before it backs the system up.
- **Recent latency distribution**: p50, p95, p99 over a rolling 5-minute window. Useful for catching gradual regressions before they trigger threshold alerts.
- **Currently-executing command**: if the agent is `:active`, which command (`/orchestrate`, `/investigate`, `/code`, etc.) it is currently running and how long that execution has been pending.

## 🚀 Interactive Features

**[→ Access Live Agent Registry](#platform-access)**

- **Live agent status** — real-time deployment and health monitoring via Phoenix PubSub
- **Interactive search & filter** — narrow by domain, level, command, capability, or status
- **Direct command execution** — dispatch commands from the UI to specific agents, with streamed output
- **Restart history** — full crash log per agent with stacktrace, timestamp, and restart reason
- **Mailbox inspector** — peek at queued messages without consuming them
- **Telemetry charts** — Chart.js-rendered latency, throughput, and error-rate panels
- **Domain map** — visual graph of which agents collaborate on which workflows

## 📋 What You'll Find

The platform supervises **552 AIAD agents** across **16 operational domains**. Each agent has:

- **Domain classification**: Intelligence, Development, Quality, Security, OSINT, Due Diligence, Perimeter, Healing, Telemetry, Architecture, Compliance, Coordination, M&A, Pre-Sales, Operations, Meta. Color-coded in the UI for quick visual filtering.
- **Authority level (L1–L5)**: capability matrix governing what tooling and data the agent may access. L1 is read-only diagnostics; L5 is destructive write authority (production deployment, schema migrations, credential rotation). Level requirements are enforced at the supervisor boundary, not the agent boundary, so an L3 agent cannot escalate by calling an L5 agent — the supervisor blocks the call.
- **Command coverage**: which `/commands` (228 total) the agent is responsible for. Some commands map to a single agent (`/security-audit` → `security-auditor`); others fan out to a coordination agent that orchestrates multiple subordinates.
- **Specialization tags**: Czech-language, OSINT-Czech-jurisdiction, M&A-due-diligence, EASM, NIS2-compliance, etc. Used by the Hub's filter to narrow agent lists for jurisdiction-specific work.

## 🔄 Hub vs Static Documentation

| Hub | Static Documentation |
|-----|---------------------|
| **Live agent status** (active/idle/busy/crashed) | **Agent specifications** (purpose, capabilities) |
| **Real-time metrics** (latency, throughput, errors) | **Command documentation** (231 commands cataloged) |
| **Direct execution** (dispatch + stream output) | **Reference materials** (architecture, workflows) |
| **Crash log + restart history** | **Domain classification rules** |
| **Mailbox inspector** | **Authority-level matrix** (L1–L5 capabilities) |
| **Per-agent telemetry charts** | **Static domain index** |

Use the Hub when you are operating the platform — running an investigation, dispatching a command, triaging a stuck agent, or planning capacity. Use the **[static documentation](@/agents/_index.md)** when you are designing, onboarding new operators, or deciding which agent best fits a new use case.

## Workflow: Dispatching a Command from the Hub

1. Open the Agent Registry: `{platform}/hub/agents`
2. Filter by domain or specialization tag (e.g., `osint-czech` for Czech-language OSINT work)
3. Inspect the candidate agent's recent latency and restart history
4. Click **Run command** → select the command (`/investigate`, `/osint-engines`, etc.)
5. Provide command arguments in the modal form
6. Watch the streamed output panel as the command executes; the Hub renders log lines, evidence-chain hashes, and intermediate results in real time
7. On completion, the result is persisted to the agent's command history and (if applicable) to the calling investigation case file

## 🚀 Platform Access {#platform-access}

The interactive Agent Registry runs at `/hub/agents` on your configured Prismatic Platform deployment. See **[Hub overview](@/hub/_index.md)** for environment configuration and authentication setup.

Need static reference material instead? Visit **[Agent Documentation](@/agents/_index.md)** — every agent is cataloged with its purpose, command coverage, authority level, and dependencies. Looking for a specific command? See **[Commands](@/commands/_index.md)** for the full 228-command catalog.

---

**See also**: **[Hub Overview](@/hub/_index.md)** · **[Agent Documentation](@/agents/_index.md)** · **[Commands Catalog](@/commands/_index.md)** · **[Capabilities](@/capabilities/_index.md)**
