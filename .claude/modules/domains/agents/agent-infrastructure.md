# Agent Infrastructure Module

## Agent Architecture
- Agents defined as `.aiad/agents/*.agent.md` with YAML frontmatter
- Auto-indexed via `./.aiad/bin/aiad index`
- Registered in `.claude/aiad-index.json`
- Runtime agents in `apps/prismatic_agents/` (223 Elixir modules)

## Creating Agents
1. Create `.aiad/agents/your-agent.agent.md` with agent-spec frontmatter
2. Define capabilities, authority level, dependencies
3. Run `./.aiad/bin/aiad index` to register
4. Validate in `.claude/aiad-index.json`

## Coordination Patterns
- **Blackboard System**: Shared memory via ETS-backed storage
- **PubSub Coordination**: Real-time event communication via Phoenix.PubSub
- **Mycelial Propagation**: Consciousness and knowledge sharing across agents

## Agent Constraints (ALL AGENTS)
- `elixir-best-practices`: Hard enforcement for all Elixir agents
- `no-mercy-no-doubts`: Hard enforcement for all agents
- `clean-run`: No runtime warnings, no startup debug logs
- `flowbite-llm-compliance`: All UI must use Flowbite
- `m5m-universal-enforcement`: All steps ≤5 minutes

## OTP Integration
- Agents supervised under `PrismaticAgents.Supervisor`
- Health monitoring via `PrismaticAgents.HealthMonitor`
- Auto-discovery scans application modules at startup
