
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 2
  max_agents: 4
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/agents`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (2) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 2 and 4 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /agents - Agent Registry Browser

**Category**: Development **Priority**: High **Authority**: Strategic Command

Browse and discover all 186+ specialized agents in the Prismatic Platform agent ecosystem.

## Synopsis

```bash
/agents [OPTIONS]
```

## Description

The `/agents` command provides comprehensive access to the Prismatic Platform's agent registry,
enabling discovery, filtering, and detailed inspection of all available agents. This command
interfaces with the MCP Agent Discovery API to provide real-time access to the complete agent
ecosystem.

## Agent Ecosystem Overview

The Prismatic Platform features **186+ specialized agents** organized into:

- **Supreme Command** (3 agents) - Ultimate authority coordination
- **Strategic Command** (5 agents) - Strategic planning and oversight
- **Tactical Command** (8 agents) - Tactical execution coordination
- **Domain Specialists** (120+ agents) - Specialized domain experts
- **Elite Commandos** (15+ squads) - Rapid response teams
- **OSINT Operations** (35+ agents) - Intelligence gathering specialists

## Options

### Filtering Options

- `--classification <type>` - Filter by agent classification
  - `supreme` - Ultimate authority agents
  - `strategic` - Strategic command level
  - `tactical` - Tactical command level
  - `specialist` - Domain specialists
  - `domain` - Domain-specific agents
  - `czech-intel` - Czech intelligence operations
- `--domain <domain>` - Filter by operational domain
  - `osint` - OSINT and intelligence gathering
  - `llm` - LLM and AI operations
  - `storage` - Storage architecture and database
  - `web` - Web interface and UI/UX
  - `analytics` - Analytics and business intelligence
  - `security` - Security and compliance
  - `crawler` - Web crawling and data extraction
  - `agent-coordination` - Agent coordination and orchestration
- `--authority <level>` - Filter by authority level
  - `supreme` - Supreme command authority
  - `high` - High authority level
  - `medium` - Medium authority level
  - `standard` - Standard authority level

### Search Options

- `--search <query>` - Search agents by name, capability, or description
- `--id <agent_id>` - Get specific agent details by ID

### Discovery Options

- `--discover <task>` - AI-powered agent discovery for specific task
- `--max <n>` - Limit discovery results (default: 8)

### Display Options

- `--stats` - Show comprehensive registry statistics
- `--json` - Output in JSON format
- `--detailed` - Show detailed agent information

## Examples

### List all agents

```bash
/agents
```

**Output**:

```
🤖 Prismatic Agent Registry
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 Total Agents: 186

Supreme Command (3):
  • prismatic-supreme-commander - Ultimate platform authority
  • archer-supreme - Impossible mission commander
  • supreme-coordinator - Supreme-level coordination

Strategic Command (5):
  • strategic-command - Strategic planning authority
  • consolidation-architect - Architecture consolidation expert
  • prismatic-guru - Platform wisdom and guidance
  ... (2 more)

Tactical Command (8):
  • tactical-command - Tactical execution coordinator
  • alpha-squad-critical-ops - Critical operations specialist
  • qa-testing-review-commander - Quality assurance authority
  ... (5 more)

Domain Specialists (120+):
  [Showing first 10 of 120]
  • czech-legal-intelligence-operative - Czech legal intelligence
  • osint-intelligence-specialist - OSINT operations expert
  • phoenix-liveview-specialist - Phoenix LiveView expert
  ... (110 more)

Use /agents --classification <type> to filter by classification
Use /agents --discover "<task>" to find agents for specific tasks
Use /agents --id <agent_id> for detailed information
```

### Filter OSINT specialists

```bash
/agents --domain osint --classification specialist
```

**Output**:

```
🔍 OSINT Domain Specialists (35 agents)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1. osint-intelligence-specialist
   Authority: High | Status: Active
   Capabilities: Intelligence gathering, data correlation, threat analysis

2. czech-legal-intelligence-operative
   Authority: High | Status: Active
   Capabilities: Czech legal research, court case analysis, company investigations

3. email-intelligence-specialist
   Authority: Medium | Status: Active
   Capabilities: Email analysis, social profile discovery, OSINT mesh expansion

... (32 more)

Total: 35 OSINT specialists available
```

### Search for Czech intelligence agents

```bash
/agents --search czech
```

**Output**:

```
🔎 Search Results for "czech" (8 agents found)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1. czech-legal-intelligence-operative (Classification: czech-intel)
   Czech legal intelligence operations and court case analysis

2. czech-business-intelligence-specialist (Classification: specialist)
   Czech business intelligence and company analysis

3. czech-financial-forensics-expert (Classification: specialist)
   Czech financial forensics and transaction analysis

... (5 more)
```

### Discover agents for specific task

```bash
/agents --discover "Investigate Czech company registration and court cases"
```

**Output**:

```
🎯 AI-Powered Agent Discovery
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Task: "Investigate Czech company registration and court cases"

Recommended Agents (ranked by relevance):

1. czech-legal-intelligence-operative (Match: 98%)
   ✓ Czech legal research expertise
   ✓ Court case analysis capabilities
   ✓ Company investigation experience

2. czech-business-intelligence-specialist (Match: 92%)
   ✓ Company registration analysis
   ✓ Business intelligence gathering
   ✓ Czech market expertise

3. osint-intelligence-specialist (Match: 85%)
   ✓ General intelligence gathering
   ✓ Data correlation capabilities
   ✓ Multi-source intelligence fusion

... (5 more)

💡 Recommended Coordination:
   Primary: czech-legal-intelligence-operative
   Support: czech-business-intelligence-specialist, osint-intelligence-specialist
```

### Get specific agent details

```bash
/agents --id czech-legal-intelligence-operative
```

**Output**:

```
🤖 Agent Details: czech-legal-intelligence-operative
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Classification: czech-intel
Authority Level: High
Status: Active
Version: 1.2.0
Last Updated: 2025-10-31

Description:
Elite operative specializing in Czech legal intelligence operations, including
court case analysis, company investigations, and legal entity research across
Czech Republic legal systems.

Capabilities:
• Czech court case analysis (Supreme, Regional, District courts)
• Company registration investigation (Obchodní rejstřík)
• Insolvency case research (ISIR integration)
• Legal entity relationship mapping
• Czech legal system navigation
• Multi-source intelligence correlation

Primary Domains:
• Czech legal intelligence
• OSINT operations
• Company investigations

Tools Available:
Read, Write, Edit, Bash, Grep, Glob, WebFetch, Task

Coordinates With:
• czech-business-intelligence-specialist
• osint-intelligence-specialist
• business-corporate-intelligence-coordinator

Escalates To:
• strategic-command
• intelligence-operations-commander

Usage Examples:
1. Investigate company in Czech commercial register
2. Analyze court cases for specific entity
3. Research insolvency proceedings
4. Map corporate entity relationships
5. Extract legal intelligence from Czech sources

Documentation:
📄 .claude/agents/czech-legal-intelligence-operative.md
```

### Show registry statistics

```bash
/agents --stats
```

**Output**:

```
📊 Prismatic Agent Registry Statistics
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Total Agents: 186

By Classification:
  supreme:      3 agents  (1.6%)
  strategic:    5 agents  (2.7%)
  tactical:     8 agents  (4.3%)
  specialist: 120 agents (64.5%)
  domain:      45 agents (24.2%)
  czech-intel:  5 agents  (2.7%)

By Domain:
  osint:              45 agents
  llm:                25 agents
  web:                22 agents
  storage:            18 agents
  analytics:          15 agents
  security:           12 agents
  crawler:             8 agents
  agent-coordination: 41 agents

By Authority Level:
  supreme:    3 agents
  high:      35 agents
  medium:    98 agents
  standard:  50 agents

By Status:
  active:   186 agents (100%)
  inactive:   0 agents (0%)

Top 5 Most Coordinated Agents:
1. strategic-command (coordinates with 45 agents)
2. osint-intelligence-specialist (coordinates with 32 agents)
3. phoenix-liveview-specialist (coordinates with 28 agents)
4. database-core-specialist (coordinates with 25 agents)
5. consolidation-architect (coordinates with 22 agents)

Recent Updates:
• 170 agents updated on 2025-10-31 (frontmatter standardization)
• 8 new agents added in October 2025
• 3 agents promoted to higher authority levels

Agent Source Locations:
• .claude/agents/*.md: 150 agents
• .claude/coordinators/*.md: 20 agents
• .claude/commandos/*.md: 16 agents

Total Lines of Agent Documentation: ~248,000 LOC
```

## Integration

The `/agents` command integrates with:

1. **MCP Agent Discovery API** - Primary data source
  - Real-time agent loading from `.claude/agents/` directory
  - AI-powered semantic matching for discovery
  - Comprehensive filtering and search
1. **Runtime Agent Registry** - Live process tracking
  - Active agent process monitoring
  - Health status and performance metrics
  - Real-time availability
1. **Web Interface** - Visual browsing at `/agents`
  - Interactive agent explorer
  - OSINT category management
  - Agent statistics dashboard

## Implementation

The `/agents` command is implemented via:

```elixir
# Primary API
Prismatic.MCP.Claude.Agents.list(%{
  classification: "specialist",
  domain: "osint"
})

# AI-powered discovery
Prismatic.MCP.Claude.Agents.discover(%{
  task_description: "Investigate Czech court cases",
  max_agents: 8
})

# Get agent details
Prismatic.MCP.Claude.Agents.get("czech-legal-intelligence-operative")

# Get statistics
Prismatic.MCP.Claude.Agents.get_stats()
```

## Notes

- Agent definitions automatically loaded from `.claude/agents/**/*.md`
- ETS caching with 5-minute TTL for performance
- AI-powered discovery uses semantic similarity matching
- All 186+ agents immediately available after platform startup
- Agent coordination graph automatically generated from frontmatter

## See Also

- `/investigate` - Launch OSINT investigation with agent coordination
- `/code` - Intelligent code generation with agent selection
- `/refactor` - Safe refactoring with multi-agent analysis
- `/review` - Comprehensive code review with specialized agents

## Version History

- **1.0.0** (2025-11-04) - Initial implementation with complete agent registry
  - 186+ agents registered
  - AI-powered discovery
  - Comprehensive filtering and search
  - Integration with MCP Agent Discovery API

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
