# ADR-0011: Ideas System Architecture - Innovation Management for Multi-Agent Development

## Metadata

- **Status**: Accepted
- **Date**: 2024-12-19
- **Tags**: architecture, innovation, ideas, multi-agent, workflow, documentation
- **Version**: 1.0.0
- **Impact Level**: High
- **Supersedes**: None
- **Related ADRs**:
  - [ADR-0001](adr-0001-core-system-instructions.md) - Core System Instructions (evidence-based approach)
  - [ADR-0002](adr-0002-project-instructions-and-workflow.md) - Project Instructions & Workflow (alpine methodology)
  - [ADR-0008](adr-0008-garden-read-only-legacy-integration.md) - Garden Legacy Integration (inspired by Comtesse)
  - [ADR-0009](adr-0009-mix-task-architecture-dot-notation.md) - Mix Task Architecture (tooling integration)

## Summary

We adopt a comprehensive **Ideas System** for structured innovation management in the Sig project, enabling both human developers and LLM agents to capture, evaluate, and promote innovative concepts through a standardized lifecycle with evidence-based validation and seamless integration with our existing architectural decision-making processes.

## Context

### Current Innovation Management Challenges

1. **Informal Idea Capture**: Ideas are currently captured in ad-hoc formats (issues, comments, conversations) without structured evaluation or lifecycle management

2. **Agent Innovation Limitations**: LLM agents lack a formal mechanism to propose and track innovative concepts, limiting their contribution to system evolution

3. **Evidence Gap**: No systematic way to ensure innovative ideas are backed by observable problems and measurable success criteria

4. **Process Disconnection**: No clear path from innovative concepts to architectural decisions (ADRs) or implementation tasks

5. **Multi-Agent Coordination**: Need for structured innovation management that works seamlessly across human-agent collaborative workflows

### Garden Inspiration: Comtesse Ideas System

Analysis of the Comtesse project ([Garden Documentation](../garden/comtesse/capability-overview.md)) reveals a sophisticated Ideas system with:

- **Structured Format**: Dual markdown/JSON representation with schema validation
- **Lifecycle Management**: Clear progression from Draft → Promoted → Archived
- **Evidence-Based Approach**: Links to artifacts, commits, and documentation
- **Impact Assessment**: KPI effects with quantified expectations
- **Risk Management**: Explicit risk tracking and mitigation strategies
- **Context Preservation**: Snapshot of origination context

### Requirements for Sig

- **Agent Compatibility**: Must support both human and LLM agent workflows
- **Evidence-First**: Align with ADR-0001 non-fabrication principles
- **Integration-Native**: Seamless connection to ADRs, Mix tasks, and quality systems
- **Alpine-Compatible**: Support small, safe, sequential development methodology
- **Quality-Gated**: Validation and approval processes before implementation

## Decision

We implement a comprehensive **Ideas System** with the following architecture:

### Core Components

#### 1. Ideas Data Structure

**Dual Representation**:

- **Markdown Format**: Human-readable, git-friendly, agent-parseable
- **JSON Format**: Machine-readable, schema-validated, API-compatible

**Core Schema**:

```json
{
  "idea_id": "IDEA-NNNN",
  "title": "Descriptive title (3-140 characters)",
  "summary": "One-paragraph overview",
  "owner": "@username",
  "status": "Draft|In Brainstorm|Validated|Approved|In Development|Implemented|Archived",
  "created_at": "ISO-8601 datetime",
  "updated_at": "ISO-8601 datetime",
  "problem": "Observable problem statement",
  "hypothesis": "If <change>, then <impact> measured by <metrics>",
  "scope": {
    "in": ["included elements"],
    "out": ["excluded elements"]
  },
  "kpi_effects": [
    {
      "metric": "development_velocity|code_quality_score|test_coverage|...",
      "direction": "+|-|≈",
      "magnitude": "small|medium|large",
      "rationale": "explanation"
    }
  ],
  "risks": ["risk statements with mitigation strategies"],
  "tags": ["agent-behavior", "tooling", "architecture", "..."],
  "links": [
    {
      "type": "adr|issue|commit|doc|url",
      "value": "reference"
    }
  ],
  "agent_impact": {
    "affects_agents": ["development", "testing", "documentation", "..."],
    "compatibility": "human-only|agent-only|hybrid",
    "complexity": "low|medium|high"
  },
  "implementation_approach": "alpine-climbing methodology steps",
  "success_criteria": "measurable outcomes"
}
```

#### 2. Directory Structure

```
docs/
├── ideas/
│   └── IDEA-NNNN/
│       ├── IDEA-NNNN.md
│       └── IDEA-NNNN.json
├── templates/
│   ├── IDEA.md
│   └── IDEA.json
└── schemas/
    └── idea.schema.json
```

#### 3. Mix Task Integration (ADR-0009 Compliance)

**Dot Notation Tasks**:

- `mix ideas.create [title]` - Create new idea from template
- `mix ideas.list [--status] [--owner] [--tags]` - List and filter ideas
- `mix ideas.validate [idea-id]` - Validate idea format and links
- `mix ideas.promote IDEA-NNNN [--to=adr|issue|feature]` - Promote to next stage
- `mix ideas.archive IDEA-NNNN [--reason]` - Archive completed/obsolete ideas
- `mix ideas.stats` - Generate statistics and reports
- `mix ideas.sync` - Synchronize markdown/JSON representations

### Sig-Specific Metrics

**KPI Categories**:

- `development_velocity` - Sprint completion, feature delivery speed
- `code_quality_score` - Static analysis, review effectiveness
- `test_coverage` - Unit, integration, and system test coverage
- `documentation_completeness` - README sync, ADR coverage
- `pipeline_success_rate` - CI/CD reliability and efficiency
- `agent_effectiveness` - Agent task completion and quality
- `system_reliability` - Uptime, error rates, performance
- `innovation_throughput` - Ideas → implementation conversion

### Status Lifecycle

```
Draft → In Brainstorm → Validated → Approved → In Development → Implemented → Archived
```

**Status Definitions**:

- **Draft**: Initial idea capture, incomplete
- **In Brainstorm**: Active discussion and refinement
- **Validated**: Evidence-based validation complete, meets quality criteria
- **Approved**: Approved for implementation, resources allocated
- **In Development**: Active implementation in progress
- **Implemented**: Successfully implemented, measuring impact
- **Archived**: Completed, obsolete, or permanently shelved

### Agent Integration Patterns

#### Agent Idea Creation

```elixir
# Agent workflow for idea generation
def create_idea(agent_context, observed_problem, proposed_solution) do
  idea = %Idea{
    title: generate_title(proposed_solution),
    problem: format_problem_statement(observed_problem),
    hypothesis: generate_hypothesis(proposed_solution, expected_metrics),
    agent_impact: analyze_agent_impact(proposed_solution),
    owner: agent_context.agent_id
  }

  validate_and_save_idea(idea)
end
```

#### Human-Agent Collaboration

- Agents can create ideas autonomously based on observed patterns
- Humans can refine, validate, and approve agent-generated ideas
- Collaborative editing with change tracking and conflict resolution

### Quality Gates

#### Validation Requirements

- **Evidence Backing**: Every problem statement must cite observable evidence
- **Measurable Impact**: All KPI effects must be quantifiable and testable
- **Risk Assessment**: Comprehensive risk analysis with mitigation strategies
- **Scope Clarity**: Clear boundaries of what's included/excluded
- **Integration Compliance**: Proper links to related ADRs, issues, and documentation

#### Approval Criteria

- Validation requirements met
- Strategic alignment with project objectives
- Resource availability and timeline feasibility
- Risk assessment acceptable
- Success criteria clearly defined and measurable

## Consequences

### Positive Consequences

1. **Structured Innovation**: Systematic capture and evaluation of innovative ideas from both humans and agents

2. **Evidence-Based Decision Making**: All ideas backed by observable problems and measurable success criteria

3. **Improved Agent Contribution**: LLM agents can actively participate in innovation and system evolution

4. **Quality Assurance**: Validation and approval processes ensure only well-formed ideas proceed to implementation

5. **Process Integration**: Seamless flow from ideas to ADRs, issues, and features

6. **Knowledge Preservation**: Comprehensive documentation of innovation history and decision rationale

7. **Multi-Agent Coordination**: Structured approach to collaborative innovation across human-agent teams

8. **Measurable Impact**: Clear success criteria and KPI tracking for all innovations

### Negative Consequences

1. **Process Overhead**: Additional administrative burden for idea management

2. **Tool Complexity**: New Mix tasks and workflows to learn and maintain

3. **Storage Requirements**: Additional documentation and JSON files

4. **Validation Effort**: Time required for proper evidence gathering and validation

### Mitigation Strategies

1. **Automation**: Extensive automation through Mix tasks and agent integration
2. **Templates**: Comprehensive templates to minimize manual effort
3. **Integration**: Deep integration with existing tools and workflows
4. **Training**: Clear documentation and examples for efficient adoption

## Implementation Plan

### Phase 1: Foundation (Week 1)

- [ ] Create ADR-0011 (this document)
- [ ] Design and implement JSON schema
- [ ] Create markdown and JSON templates
- [ ] Establish directory structure

### Phase 2: Tooling (Week 2)

- [ ] Implement Mix task suite (`mix ideas.*`)
- [ ] Create validation and synchronization tools
- [ ] Add precommit integration for idea validation

### Phase 3: Agent Integration (Week 3)

- [ ] Develop agent-compatible APIs
- [ ] Implement agent idea creation workflows
- [ ] Add human-agent collaboration features

### Phase 4: Documentation and Training (Week 4)

- [ ] Update AGENTS.md with Ideas integration guidelines
- [ ] Update README.md and PLAN.md with Ideas workflow
- [ ] Create comprehensive usage examples and documentation
- [ ] Update all relevant cross-references

### Phase 5: Validation and Refinement (Week 5)

- [ ] Create initial test ideas to validate system
- [ ] Refine based on usage feedback
- [ ] Performance optimization and error handling
- [ ] Complete integration testing

## Integration Requirements

### AGENTS.md Updates

- Add Ideas system to agent workflow guidelines
- Specify agent idea creation and management protocols
- Define collaboration patterns with human developers
- Establish quality standards for agent-generated ideas

### Tool Integration

- Precommit hooks for idea validation
- CI/CD integration for idea processing
- GitLab integration for issue/MR creation from ideas
- Documentation synchronization with existing systems

### Cross-Reference Updates

- README.md: Add Ideas to project overview
- PLAN.md: Include Ideas in development workflow
- All relevant documentation: Update with Ideas references

## Validation Commands

All agents and developers MUST use these standardized commands:

```bash
# Ideas Management (MANDATORY dot notation)
mix ideas.create "Idea Title"           # Create new idea
mix ideas.list --status approved        # List ideas by status
mix ideas.validate IDEA-0001   # Validate specific idea
mix ideas.promote IDEA-0001 --to=adr  # Promote to ADR
mix ideas.archive IDEA-0001    # Archive completed idea
mix ideas.stats --format json           # Generate reports
mix ideas.sync                          # Synchronize md/json files

# Quality Assurance
mix precommit                           # Includes idea validation
mix validate                            # Includes idea compliance checking
```

## Success Metrics

### Quantitative Metrics

- Ideas created per month (target: 10+)
- Ideas promoted to implementation (target: 30%+)
- Average time from idea to implementation (target: <30 days)
- Agent-generated ideas percentage (target: 40%+)
- Validation compliance rate (target: 95%+)

### Qualitative Metrics

- Improved innovation capture and evaluation
- Enhanced human-agent collaboration in ideation
- Better alignment of innovations with project objectives
- Increased development velocity through structured innovation
- Higher quality implementations through evidence-based planning

## Related Documentation

### Core References

- [AGENTS.md](../../AGENTS.md) - Updated with Ideas integration guidelines
- [README.md](../../README.md) - Project overview including Ideas workflow
- [PLAN.md](../../PLAN.md) - Development workflow with Ideas integration

### Templates and Schemas

- [IDEA Template](../templates/IDEA.md) - Markdown template for new ideas
- [IDEA JSON Template](../templates/IDEA.json) - JSON template for structured data
- [Ideas JSON Schema](../schemas/idea.schema.json) - Validation schema

### Garden Reference

- [Comtesse Analysis](../garden/comtesse/capability-overview.md) - Original inspiration source

## Compliance Statement

**CRITICAL**: This ADR establishes the Ideas System as a core component of Sig's innovation management architecture. All contributors (human and LLM agents) MUST use the standardized Ideas workflow for proposing and managing innovative concepts.

**Enforcement Level**: MANDATORY - integrated into precommit pipeline and CI/CD

**Agent Compliance**: All LLM agents MUST follow Ideas system protocols for innovation proposals and must NOT bypass the structured evaluation process.

---

_This ADR establishes a comprehensive innovation management system that enhances both human creativity and agent capabilities while maintaining Sig's strict evidence-based and quality-focused development principles._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
