# schema/agent/ - Agent Domain Schemas

Ecto schemas for agent registration, discovery, and execution tracking.

## Modules

| Module | Purpose |
|--------|---------|
| `registry.ex` | `PrismaticCore.Schema.Agent.Registry` -- agent registration with capabilities, domain, and status |
| `execution.ex` | `PrismaticCore.Schema.Agent.Execution` -- task execution records with timing, results, and error tracking |

## Registry Schema

Stores agent identity and capabilities:

- `name` -- Agent identifier
- `domain` -- Operational domain (osint, security, analytics, etc.)
- `capabilities` -- List of supported task types
- `status` -- Current status (active, idle, error)
- `metadata` -- Additional configuration

## Execution Schema

Tracks individual task executions:

- `agent_id` -- Which agent executed
- `task_id` -- External task reference
- `task_type` -- Classification (osint_analysis, security_scan, etc.)
- `params` -- Input parameters
- `result` -- Execution outcome
- `started_at` / `completed_at` -- Timing
- `status` -- pending, running, completed, failed
