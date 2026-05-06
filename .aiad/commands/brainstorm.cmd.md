
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/brainstorm`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /brainstorm - Command Specification

**Command**: `/brainstorm` **Agent**: `strategic-command` **Category**: collaboration **Priority**:
normal

## Description

Intelligent brainstorming command with agent-based query refinement and interactive workflow

## Command Specification

`command-spec yaml command-spec: id: "brainstorm" name: "/brainstorm" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[TOPIC or CHALLENGE]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "collaboration" priority: "normal" source: ".claude/commands/brainstorm.md" migrated_at: "2025-11-13T20:11:35.620512Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/brainstorm "How should we architect multi-tenant data isolation in Prismatic Storage?"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🧠 /brainstorm - Intelligent Ideation Command

| Attribute | Value | |-----------|-------| | **Classification** | STRATEGIC INTELLIGENCE | |
**Operational Authority** | Strategic Command + Creative Ideation | | **Mission Type** | Multi-Agent
Creative Problem Solving | | **Auto-Routing** | INTELLIGENT AGENT DISCOVERY | | **Query Refinement**
| INTERACTIVE MULTI-STAGE |

Central command for creative problem-solving with intelligent agent discovery and query refinement.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Topic** | $1 (challenge, idea, problem to explore) |
| **Agent Discovery** | AUTOMATIC (from registry) | | **Query Refinement** | INTERACTIVE
(multi-stage) | | **User Interaction** | CONTINUOUS (refine/continue/adjust) |

## Command Workflow

```
USER INPUT
    ↓
PHASE 1: AGENT DISCOVERY & SELECTION
    ├── Parse user query
    ├── Analyze problem domain
    ├── Auto-discover relevant agents from registry
    ├── Select optimal agent combination
    └── Present agent selection to user
    ↓
PHASE 2: QUERY REFINEMENT
    ├── Initial requirement extraction
    ├── Agent-based query expansion
    ├── Multi-perspective analysis
    ├── Refined requirements generation
    └── Present refined query to user
    ↓
PHASE 3: INTERACTIVE VALIDATION
    ├── Display refined requirements
    ├── Present next-step options:
    │   ├── [C] Continue with refinement
    │   ├── [R] Refine requirements further
    │   ├── [A] Adjust agent selection
    │   └── [P] Proceed to ideation
    └── Await user decision
    ↓
PHASE 4: CREATIVE IDEATION
    ├── Multi-agent brainstorming
    ├── Cross-domain idea generation
    ├── Feasibility analysis
    ├── Implementation pathways
    └── Deliverable: Comprehensive ideation report
```

## Intelligent Agent Discovery

The `/brainstorm` command automatically discovers and selects agents based on:

### Discovery Algorithm

```typescript
interface AgentDiscoveryEngine {
  // Phase 1: Query Analysis
  analyzeQuery(userInput: string): QueryAnalysis {
    return {
      primaryDomain: extractPrimaryDomain(userInput),
      secondaryDomains: extractSecondaryDomains(userInput),
      complexity: assessComplexity(userInput),
      requiredCapabilities: extractCapabilities(userInput)
    };
  }

  // Phase 2: Agent Registry Scan
  scanAgentRegistry(queryAnalysis: QueryAnalysis): AgentCandidates {
    const registry = loadAgentRegistry('.claude/agents/**/*.md');
    return {
      supremeCoordinators: selectSupremeCoordinators(registry, queryAnalysis),
      domainSpecialists: selectDomainExperts(registry, queryAnalysis),
      supportingAgents: selectSupportAgents(registry, queryAnalysis)
    };
  }

  // Phase 3: Optimal Selection
  selectOptimalAgents(candidates: AgentCandidates): SelectedAgents {
    return {
      leadAgent: determineLeadAgent(candidates),
      supportingAgents: rankAndSelectSupport(candidates, maxAgents: 5),
      reasoning: explainSelection(candidates)
    };
  }
}
```

### Agent Selection Criteria 1. **Domain Match**: Primary domain alignment (80% weight) 2.
**Capability Coverage**: Required capability overlap (15% weight) 3. **Complexity Match**: Agent
expertise level vs. problem complexity (5% weight)

### Automatic Agent Categories

```
Strategic Leadership:
├── supreme-coordinator (Cross-domain orchestration)
├── prismatic-supreme-commander (Platform-wide decisions)
├── strategic-command (Architectural guidance)
└── tactical-command (Implementation coordination)

Domain Specialists:
├── elixir-core-specialist (Elixir/Phoenix challenges)
├── storage-core-architect (Storage architecture)
├── phoenix-liveview-specialist (UI/UX challenges)
├── database-core-specialist (Database problems)
├── backend-performance-engineer (Performance issues)
└── [Auto-discovered based on query]

Creative Specialists:
├── ai-cognitive-specialist (AI/ML ideation)
├── ai-coordination-expert (Multi-agent coordination)
└── prismatic-guru (Strategic vision)
```

## Query Refinement Engine

### Multi-Agent Query Expansion

```typescript
interface QueryRefinementEngine {
  // Initial Requirements
  extractInitialRequirements(userQuery: string): Requirements {
    return {
      explicit: extractExplicitRequirements(userQuery),
      implicit: inferImplicitRequirements(userQuery),
      constraints: identifyConstraints(userQuery),
      goals: extractGoals(userQuery)
    };
  }

  // Agent-Based Refinement
  refineWithAgents(
    requirements: Requirements,
    agents: SelectedAgents
  ): RefinedRequirements {
    const perspectives = agents.map(agent =>
      agent.analyzeRequirements(requirements)
    );

    return {
      expandedRequirements: mergeAndExpand(perspectives),
      clarificationQuestions: generateQuestions(perspectives),
      implicitAssumptions: surfaceAssumptions(perspectives),
      alternativeFramings: suggestAlternatives(perspectives)
    };
  }

  // Interactive Presentation
  presentRefinedQuery(refined: RefinedRequirements): UserInteraction {
    return {
      summary: generateExecutiveSummary(refined),
      keyRequirements: highlightKeyRequirements(refined),
      questions: formatClarificationQuestions(refined),
      nextSteps: generateNextStepOptions(refined)
    };
  }
}
```

### Refinement Stages 1. **Initial Extraction**: Parse user input for explicit requirements 2.
**Agent Analysis**: Each selected agent analyzes from their perspective 3. **Requirement
Expansion**: Merge agent insights into comprehensive requirements 4. **Assumption Surfacing**:
Identify and present implicit assumptions 5. **Alternative Framing**: Suggest different problem
framings 6. **Interactive Validation**: Present to user for feedback

## Interactive User Workflow

### Next-Step Options Presentation

```markdown
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🧠 BRAINSTORM QUERY REFINEMENT COMPLETE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📋 REFINED REQUIREMENTS:
────────────────────────────────────────────────────
[Comprehensive requirements display]

🎯 SELECTED AGENTS:
────────────────────────────────────────────────────
Lead: [Lead Agent Name] - [Reasoning]
Support:
  • [Agent 1] - [Capability]
  • [Agent 2] - [Capability]
  • [Agent 3] - [Capability]

❓ CLARIFICATION QUESTIONS:
────────────────────────────────────────────────────
1. [Question 1]
2. [Question 2]
3. [Question 3]

🔄 NEXT STEPS - What would you like to do?
────────────────────────────────────────────────────
[C] Continue - Proceed with current refinement
[R] Refine - Answer questions and refine further
[A] Adjust - Modify agent selection
[P] Proceed - Start brainstorming immediately
[E] Exit - Save refinement and exit

Your choice:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### Interactive Response Handling

```typescript
interface InteractiveWorkflow {
  async handleUserResponse(choice: string): Promise<void> {
    switch (choice.toUpperCase()) {
      case 'C':
        return await continueWithRefinement();
      case 'R':
        return await collectAnswersAndRefine();
      case 'A':
        return await adjustAgentSelection();
      case 'P':
        return await proceedToBrainstorming();
      case 'E':
        return await saveAndExit();
      default:
        return await promptAgain();
    }
  }

  async continueWithRefinement(): Promise<void> {
    // Perform additional refinement iteration
    const additionalInsights = await gatherAgentInsights();
    const moreRefined = await deepenRefinement(additionalInsights);
    await presentRefinedQuery(moreRefined);
  }

  async collectAnswersAndRefine(): Promise<void> {
    // Interactive Q&A session
    for (const question of clarificationQuestions) {
      const answer = await askUser(question);
      updateRequirements(answer);
    }
    const reRefined = await refineWithNewInfo();
    await presentRefinedQuery(reRefined);
  }

  async adjustAgentSelection(): Promise<void> {
    // Present current agents, allow modification
    const currentAgents = getCurrentAgents();
    const modifications = await getUserAgentPreferences();
    const newSelection = await reselect Agents(modifications);
    await presentRefinedQuery(newSelection);
  }
}
```

## Brainstorming Execution

Once user proceeds, execute multi-agent brainstorming:

### Brainstorming Framework

```
IDEATION PHASE
├── Divergent Thinking (Idea Generation)
│   ├── Agent 1: Domain-specific ideas
│   ├── Agent 2: Cross-domain insights
│   ├── Agent 3: Implementation perspectives
│   └── Synthesis: Comprehensive idea catalog
│
├── Convergent Analysis (Idea Refinement)
│   ├── Feasibility assessment
│   ├── Impact analysis
│   ├── Resource requirements
│   └── Risk evaluation
│
├── Implementation Pathways
│   ├── Short-term wins (0-3 months)
│   ├── Medium-term initiatives (3-12 months)
│   ├── Long-term vision (12+ months)
│   └── Dependencies and prerequisites
│
└── Deliverable Generation
    ├── Executive summary
    ├── Detailed idea catalog
    ├── Feasibility matrix
    ├── Implementation roadmap
    └── Next steps recommendations
```

## Auto-Update Mechanism

The command automatically updates when agent registry changes:

### Auto-Update System

```typescript
interface AutoUpdateSystem {
  // Monitor agent registry for changes
  watchAgentRegistry(): void {
    const watcher = fs.watch('.claude/agents/**/*.md');
    watcher.on('change', async (filepath) => {
      await reloadAgentCapabilities(filepath);
      await updateAgentIndex();
      console.log(`Agent registry updated: ${filepath}`);
    });
  }

  // Rebuild agent index on change
  async rebuildAgentIndex(): Promise<void> {
    const agents = await scanAllAgents('.claude/agents/');
    const index = await buildSearchableIndex(agents);
    await persistIndex('.claude/cache/agent-index.json');
  }

  // Validate agent compatibility
  async validateAgents(): Promise<ValidationResult> {
    const agents = await loadAllAgents();
    return {
      valid: agents.filter(a => a.isValid),
      invalid: agents.filter(a => !a.isValid),
      warnings: agents.filter(a => a.hasWarnings)
    };
  }
}
```

## Usage Examples

### Example 1: Storage Architecture Challenge

```bash
/brainstorm "How should we architect multi-tenant data isolation in Prismatic Storage?"

# Output:
🧠 AGENT DISCOVERY COMPLETE
Selected Agents:
  Lead: storage-core-architect (Storage domain expertise)
  Support:
    • database-core-specialist (Multi-tenant patterns)
    • elixir-core-specialist (Elixir implementation)
    • qa-review-specialist (Security validation)

📋 REFINED REQUIREMENTS:
  • Multi-tenant data isolation at storage layer
  • Performance: Minimal overhead (< 5% latency)
  • Security: Complete logical/physical separation
  • Scalability: Support 10,000+ tenants
  • Implementation: Leverage Elixir/Phoenix capabilities

[Interactive options presented]
```

### Example 2: Performance Optimization

```bash
/brainstorm "Our LiveView dashboard is slow with 1000+ concurrent users"

# Output:
🧠 AGENT DISCOVERY COMPLETE
Selected Agents:
  Lead: backend-performance-engineer (Performance expertise)
  Support:
    • phoenix-liveview-specialist (LiveView optimization)
    • database-core-specialist (Query optimization)
    • frontend-dashboard-specialist (Client-side efficiency)

📋 REFINED REQUIREMENTS:
  • Current: 1000+ concurrent users causing slowdown
  • Target: Sub-100ms response times under load
  • Constraints: LiveView architecture (no major rewrite)
  • Metrics: Latency, throughput, resource utilization

❓ CLARIFICATION QUESTIONS:
  1. What is current average response time?
  2. Is slowdown uniform or specific operations?
  3. Current server specs and scaling setup?

[Interactive options presented]
```

### Example 3: Feature Ideation

```bash
/brainstorm "Ideas for making Prismatic Storage more accessible to non-technical users"

# Output:
🧠 AGENT DISCOVERY COMPLETE
Selected Agents:
  Lead: prismatic-guru (Strategic vision)
  Support:
    • phoenix-liveview-specialist (UI/UX design)
    • ai-coordination-expert (Intelligent automation)
    • frontend-dashboard-specialist (Dashboard design)

📋 REFINED REQUIREMENTS:
  • Target: Non-technical users (business analysts, managers)
  • Goal: Reduce technical knowledge barrier
  • Scope: Storage operations, monitoring, configuration
  • Success: 80% reduction in support tickets

[Brainstorming proceeds with creative ideation]
```

## Integration with Command System

### Registration File: `.claude/commands/brainstorm.md` (this file)

### Auto-discovery Commands are automatically loaded at Claude startup from `.claude/commands/`
directory.

### Update on Registry Changes Whenever `.claude/agents/**/*.md` files are added/modified, the agent
discovery system automatically updates its index.

## Technical Implementation

### File Structure

```
.claude/
├── commands/
│   ├── brainstorm.md          # This command definition
│   ├── code.md                # Code command definition
│   └── orchestrate.md         # Orchestrate command definition
├── agents/
│   ├── **/*.md                # All agent definitions
│   └── registry.md            # Agent registry index
├── cache/
│   └── agent-index.json       # Searchable agent index
└── lib/
    ├── agent-discovery.ts     # Agent discovery engine
    ├── query-refinement.ts    # Query refinement engine
    └── interactive-workflow.ts # User interaction system
```

### Performance Optimization - **Agent Index Caching**: Pre-built searchable index for fast
discovery - **Lazy Loading**: Load full agent specs only when selected - **Incremental Updates**:
Update only changed agents, not full registry

## Deliverable Format

### Brainstorming Report Structure

```markdown
# 🧠 Brainstorming Report: [Topic]

## Executive Summary
[2-3 paragraph overview of findings]

## Refined Requirements
[Comprehensive requirements from refinement phase]

## Agent Insights
### [Agent 1 Name]
[Agent 1's perspective and ideas]

### [Agent 2 Name]
[Agent 2's perspective and ideas]

## Idea Catalog
### Category 1: [Category Name]
1. **Idea Name** - [Description]
   - Feasibility: [High/Medium/Low]
   - Impact: [High/Medium/Low]
   - Effort: [High/Medium/Low]

### Category 2: [Category Name]
[More ideas]

## Feasibility Matrix
| Idea | Feasibility | Impact | Effort | Priority |
|------|-------------|--------|--------|----------|
| ...  | ...         | ...    | ...    | ...      |

## Implementation Roadmap
### Quick Wins (0-3 months)
- [Idea 1]
- [Idea 2]

### Medium-term (3-12 months)
- [Idea 3]
- [Idea 4]

### Long-term Vision (12+ months)
- [Idea 5]

## Next Steps
1. [Recommended next action]
2. [Second priority]
3. [Third priority]

## Appendix
- Full agent selection reasoning
- Refinement history
- Alternative framings considered
```

---

**SUPREME COMMAND NOTE**: This command implements enterprise-grade intelligent agent discovery with
interactive query refinement. Every brainstorming session leverages the full power of the Prismatic
Platform agent ecosystem for maximum creative output and strategic value.

---

**Migration Information**: - **Source**: .claude/commands/brainstorm.md - **Migrated**:
2025-11-13T20:11:35.621920Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
