# Modul infrastruktury agentů (Agent Infrastructure Module)

## 🇨🇿 Manažerské shrnutí

Tento modul popisuje technickou infrastrukturu, na které agentní ekosystém Prismatic Platform běží. Agenti jsou definováni jako markdown soubory v `.aiad/agents/<doména>/<jméno>.agent.md` s YAML frontmatter, který deklaruje název, popis, role, capabilities a system prompt template. Auto-indexace probíhá při startu platformy přes mix task `mix aiad.index`, který scanuje filesystem, ověří validitu YAML a zaregistruje agenty do ETS registry pro sub-millisecond access.

Klíčové infrastrukturní komponenty: AIAD doménový jazyk (`.aiad/` adresářová struktura jako single source of truth), ETS registry (`PrismaticAiad.AgentRegistry` s read-concurrency), command dispatch (`PrismaticAiad.CommandRouter`), context management (`PrismaticAiad.ContextStore`), telemetry (`:telemetry.execute([:aiad, :agent, :invoke], ...)`), a session lifecycle (`PrismaticAiad.SessionLifecycle`).

V praxi vývojář přidá nového agenta vytvořením souboru `.aiad/agents/development/my-new-agent.agent.md`, runs `mix aiad.index --dry-run` pro validaci. Po commitu pre-commit hook ověří, že YAML frontmatter je validní, name je unikátní, system prompt template kompiluje. Při startu Prismatic platformy se agent automaticky zaregistruje a stane se dostupným přes `/orchestrate` routing.

Modul také popisuje agent invocation pipeline: orchestrator nejprve identifikuje vhodné agenty podle úkolu (matching capabilities + domain), poté volá agent s contextem, čeká na response, agreguje výsledky, předává zpět uživateli. Telemetry events pokrývají každý krok — `agent.selected`, `agent.invoked`, `agent.completed`, `agent.failed` — pro debugging a performance monitoring.

## Original English content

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
