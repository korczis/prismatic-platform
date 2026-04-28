# Modul agentů — Hub (Agents Module Hub)

## 🇨🇿 Manažerské shrnutí

Tento modul je vstupním rozcestníkem pro celý agentní ekosystém Prismatic Platform. 552 specializovaných AIAD agentů je organizováno do několika domén, každá doména má vlastní detailní modul. Tento hub poskytuje overview a navigation, detaily žijí v doménových modulech.

V praxi: pokud chcete najít konkrétního agenta nebo skupinu agentů pro úkol, začnete tady. Hub-modul obsahuje high-level přehled — jaké domény existují, jaké jsou orchestrační commands pro každou doménu, jaké jsou typické use-cases. Z hub-modulu pak proklikáte do specifického domain modulu (specialized-agents, agent-infrastructure, color-team-agents), kde najdete detail.

## Original English content

This is the top-level agents module. For detailed information, see the domain-specific modules:

- [Agent Coordination](domains/agents/agent-coordination.md) - Ecosystem overview, routing, hierarchy
- [Specialized Agents](domains/agents/specialized-agents.md) - 16 domains, quick access commands
- [Agent Infrastructure](domains/agents/agent-infrastructure.md) - Architecture, creation, patterns
- [Color-Team Agents](domains/agents/color-team-agents.md) - 6 security teams, 20 agents

## Quick Reference
- **552 AIAD agents** across all domains
- **228 AIAD commands** for agent interaction
- **Generation 18** with 0.999 apex fitness
- Start with `/orchestrate "task"` for 95% of needs
- Use `/archer-supreme "mission"` for impossible tasks only
