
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

**MANDATORY FIRST ACTION** (binding for `/code`):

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


# /code - Command Specification

**Command**: `/code` **Agent**: `tactical-command` **Category**: deployment **Priority**: normal

## Description

Intelligent code generation command with agent-based requirement refinement and quality assurance

## Command Specification

`command-spec yaml command-spec: id: "code" name: "/code" version: "1.0.0" agent: "tactical-command" invocation: prefix: "/" argument_hint: "[CODE REQUEST or FEATURE]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "deployment" priority: "normal" source: ".claude/commands/code.md" migrated_at: "2025-11-13T20:32:53.873546Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **tactical-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/code "Add Redis caching layer to storage adapters for improved read performance"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 💻 /code - Intelligent Code Generation Command

| Attribute | Value | |-----------|-------| | **Classification** | TACTICAL IMPLEMENTATION | |
**Operational Authority** | Tactical Command + Implementation Specialists | | **Mission Type** |
Multi-Agent Code Generation & QA | | **Auto-Routing** | INTELLIGENT AGENT DISCOVERY | | **Quality
Assurance** | MANDATORY PRE-COMMIT VALIDATION |

Central command for code generation with intelligent agent discovery, requirement refinement, and
automated quality assurance.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Code Request** | $1 (feature, bug fix, refactoring
task) | | **Agent Discovery** | AUTOMATIC (from registry) | | **Requirement Refinement** |
INTERACTIVE (multi-stage) | | **Quality Gates** | ENFORCED (testing, review, validation) |

## Command Workflow

```
USER INPUT
    ↓
PHASE 1: REQUEST ANALYSIS & AGENT DISCOVERY
    ├── Parse code request
    ├── Identify affected systems/layers
    ├── Auto-discover relevant specialists
    ├── Select optimal agent team
    └── Present agent selection to user
    ↓
PHASE 2: REQUIREMENT REFINEMENT
    ├── Extract technical requirements
    ├── Agent-based requirement expansion
    ├── Identify dependencies and impacts
    ├── Generate acceptance criteria
    └── Present refined requirements to user
    ↓
PHASE 3: INTERACTIVE VALIDATION
    ├── Display refined requirements
    ├── Present implementation approach options
    ├── User validates/adjusts:
    │   ├── [C] Continue with current approach
    │   ├── [R] Refine requirements further
    │   ├── [A] Adjust implementation strategy
    │   └── [P] Proceed to code generation
    └── Await user decision
    ↓
PHASE 4: CODE GENERATION
    ├── Multi-agent collaborative coding
    ├── Domain-specific implementations
    ├── Test generation (unit, integration)
    ├── Documentation generation
    └── Initial code review
    ↓
PHASE 5: QUALITY ASSURANCE
    ├── Automated testing
    ├── Code review (QA agents)
    ├── Security scanning
    ├── Performance validation
    └── Compliance checks
    ↓
PHASE 6: DELIVERABLE PRESENTATION
    ├── Code files generated
    ├── Test results
    ├── Documentation
    ├── Deployment instructions
    └── Next steps (commit, deploy, iterate)
```

## Intelligent Agent Discovery for Code

The `/code` command automatically discovers and selects coding agents based on:

### Code-Specific Discovery Algorithm

```typescript
interface CodeAgentDiscovery {
  // Phase 1: Request Analysis
  analyzeCodeRequest(userInput: string): CodeAnalysis {
    return {
      requestType: classifyRequest(userInput), // feature|bugfix|refactor|test
      affectedLayers: identifyLayers(userInput), // frontend|backend|database|api
      technologies: extractTechnologies(userInput), // Elixir|Phoenix|LiveView|Ecto
      complexity: assessCodeComplexity(userInput),
      testingNeeds: identifyTestingRequirements(userInput)
    };
  }

  // Phase 2: Specialist Selection
  selectCodeSpecialists(analysis: CodeAnalysis): CodeTeam {
    const registry = loadAgentRegistry('.claude/agents/**/*.md');

    return {
      // Core implementation agents
      implementationLead: selectImplementationLead(analysis),
      specialists: selectDomainSpecialists(analysis),

      // Mandatory QA agents
      qaReviewer: 'qa-review-specialist', // Always included
      qaTester: 'qa-testing-specialist',  // Always included

      // Optional specialists based on needs
      performanceExpert: analysis.performanceCritical ?
        'backend-performance-engineer' : null,
      securityExpert: analysis.securitySensitive ?
        'security-specialist' : null
    };
  }
}
```

### Code Agent Categories

```
Implementation Specialists:
├── elixir-core-specialist (Elixir/OTP code)
├── phoenix-liveview-specialist (LiveView components)
├── database-core-specialist (Database/Ecto code)
├── storage-core-architect (Storage adapter code)
├── backend-performance-engineer (Performance-critical code)
└── frontend-dashboard-specialist (Frontend code)

Quality Assurance (Mandatory):
├── qa-review-specialist (Code review, quality gates)
├── qa-testing-specialist (Test generation, validation)
└── [Context-specific QA agents]

Architecture & Design:
├── prismatic-guru (Architectural decisions)
├── storage-architecture-expert (Storage design)
└── px-architecture-coordinator (Cross-app integration)
```

## Requirement Refinement for Code

### Technical Requirement Extraction

```typescript
interface CodeRequirementEngine {
  // Extract technical requirements
  extractRequirements(codeRequest: string): TechnicalRequirements {
    return {
      functional: {
        features: extractFeatureRequirements(codeRequest),
        behaviors: extractBehavioralRequirements(codeRequest),
        interfaces: extractInterfaceRequirements(codeRequest)
      },
      nonFunctional: {
        performance: extractPerformanceRequirements(codeRequest),
        security: extractSecurityRequirements(codeRequest),
        scalability: extractScalabilityRequirements(codeRequest),
        maintainability: extractMaintainabilityRequirements(codeRequest)
      },
      technical: {
        dependencies: identifyDependencies(codeRequest),
        constraints: identifyConstraints(codeRequest),
        assumptions: identifyAssumptions(codeRequest)
      }
    };
  }

  // Agent-based requirement expansion
  refineWithCodeAgents(
    requirements: TechnicalRequirements,
    agents: CodeTeam
  ): RefinedCodeRequirements {
    const perspectives = {
      implementation: agents.implementationLead.analyze(requirements),
      quality: agents.qaReviewer.analyze(requirements),
      testing: agents.qaTester.analyze(requirements),
      domain: agents.specialists.map(s => s.analyze(requirements))
    };

    return {
      expandedRequirements: mergeAndExpand(perspectives),
      acceptanceCriteria: generateAcceptanceCriteria(perspectives),
      testingStrategy: developTestingStrategy(perspectives),
      implementationApproach: recommendApproach(perspectives),
      riskAssessment: assessImplementationRisks(perspectives)
    };
  }

  // Generate implementation plan
  generateImplementationPlan(refined: RefinedCodeRequirements): ImplementationPlan {
    return {
      phases: breakIntoPhases(refined),
      fileChanges: identifyFileChanges(refined),
      testPlan: createTestPlan(refined),
      documentationNeeds: identifyDocumentation(refined),
      estimatedEffort: estimateEffort(refined)
    };
  }
}
```

### Refinement Presentation

```markdown
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💻 CODE REQUIREMENT REFINEMENT COMPLETE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📋 REFINED TECHNICAL REQUIREMENTS:
────────────────────────────────────────────────────
Functional:
  • [Feature 1]: [Description]
  • [Feature 2]: [Description]

Non-Functional:
  • Performance: [Specific metrics]
  • Security: [Security requirements]
  • Scalability: [Scaling requirements]

Technical:
  • Dependencies: [List of dependencies]
  • Constraints: [Implementation constraints]
  • Assumptions: [Explicit assumptions]

🎯 SELECTED CODE TEAM:
────────────────────────────────────────────────────
Lead: [Implementation Lead] - [Reasoning]
Specialists:
  • [Specialist 1] - [Capability]
  • [Specialist 2] - [Capability]
QA Team (Mandatory):
  • qa-review-specialist - Code quality gates
  • qa-testing-specialist - Test coverage

✅ ACCEPTANCE CRITERIA:
────────────────────────────────────────────────────
1. [Criterion 1]
2. [Criterion 2]
3. [Criterion 3]

🧪 TESTING STRATEGY:
────────────────────────────────────────────────────
Unit Tests: [Description]
Integration Tests: [Description]
Performance Tests: [If applicable]
Security Tests: [If applicable]

📁 AFFECTED FILES (Estimated):
────────────────────────────────────────────────────
New:
  • [File 1]
  • [File 2]
Modified:
  • [File 3]
  • [File 4]

⚠️ RISK ASSESSMENT:
────────────────────────────────────────────────────
• [Risk 1]: [Mitigation]
• [Risk 2]: [Mitigation]

🔄 NEXT STEPS - What would you like to do?
────────────────────────────────────────────────────
[C] Continue - Proceed with current plan
[R] Refine - Adjust requirements or approach
[A] Adjust - Modify agent selection or strategy
[P] Proceed - Start code generation immediately
[E] Exit - Save refinement and exit

Your choice:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

## Code Generation Process

### Multi-Agent Collaborative Coding

```typescript
interface CodeGenerationEngine {
  async generateCode(plan: ImplementationPlan, team: CodeTeam): Promise<CodeOutput> {
    // Phase 1: Core implementation
    const coreCode = await team.implementationLead.generateCode(plan);

    // Phase 2: Specialist enhancements
    const enhancedCode = await Promise.all(
      team.specialists.map(specialist =>
        specialist.enhanceCode(coreCode, plan)
      )
    );

    // Phase 3: Test generation (mandatory)
    const tests = await team.qaTester.generateTests(enhancedCode, plan);

    // Phase 4: Documentation generation
    const docs = await generateDocumentation(enhancedCode, plan);

    // Phase 5: Initial code review
    const reviewResults = await team.qaReviewer.reviewCode(enhancedCode);

    return {
      sourceFiles: enhancedCode,
      testFiles: tests,
      documentation: docs,
      reviewResults: reviewResults
    };
  }

  // Iterative refinement based on review
  async refineCode(
    code: CodeOutput,
    reviewResults: ReviewResults
  ): Promise<CodeOutput> {
    if (reviewResults.requiresChanges) {
      const fixes = await applyReviewFixes(code, reviewResults);
      const reReviewed = await team.qaReviewer.reviewCode(fixes);

      if (reReviewed.requiresChanges) {
        return await refineCode(fixes, reReviewed); // Recursive refinement
      }

      return fixes;
    }

    return code;
  }
}
```

### Code Quality Gates (Mandatory)

Every generated code must pass:

```
QUALITY GATE 1: CODE REVIEW
├── Code style compliance (mix format)
├── Best practices adherence
├── Pattern consistency
├── Documentation completeness
└── PASS/FAIL

QUALITY GATE 2: TESTING
├── Unit test coverage (≥80%)
├── Integration test coverage (critical paths)
├── All tests passing
├── Property-based tests (if applicable)
└── PASS/FAIL

QUALITY GATE 3: STATIC ANALYSIS
├── Credo analysis (warnings addressed)
├── Dialyzer type checking
├── Sobelow security scan
└── PASS/FAIL

QUALITY GATE 4: PERFORMANCE
├── No obvious performance issues
├── Resource usage acceptable
├── Benchmark results (if performance-critical)
└── PASS/FAIL

ALL GATES MUST PASS BEFORE DELIVERY
```

## Interactive User Workflow

### Implementation Approach Validation

```typescript
interface CodeWorkflowInteraction {
  async handleUserChoice(choice: string, context: CodeContext): Promise<void> {
    switch (choice.toUpperCase()) {
      case 'C':
        return await continueWithPlan(context);
      case 'R':
        return await refineRequirements(context);
      case 'A':
        return await adjustStrategy(context);
      case 'P':
        return await proceedToGeneration(context);
      case 'E':
        return await saveAndExit(context);
    }
  }

  async refineRequirements(context: CodeContext): Promise<void> {
    // Interactive Q&A for requirement clarification
    const questions = generateClarificationQuestions(context);
    const answers = await collectUserAnswers(questions);
    const refined = await refineWithAnswers(context, answers);
    await presentRefinedRequirements(refined);
  }

  async adjustStrategy(context: CodeContext): Promise<void> {
    // Present alternative implementation approaches
    const alternatives = await generateAlternatives(context);
    const userChoice = await presentAlternatives(alternatives);
    const adjusted = await applyStrategy(userChoice);
    await presentRefinedRequirements(adjusted);
  }
}
```

## Code Deliverable Format

### Generated Code Package

```
code-deliverable-[timestamp]/
├── source/
│   ├── lib/
│   │   ├── [new_module].ex
│   │   └── [modified_module].ex
│   └── config/
│       └── [config_changes].exs
├── test/
│   ├── [module]_test.exs
│   └── [integration]_test.exs
├── docs/
│   ├── IMPLEMENTATION.md
│   ├── API.md
│   └── DEPLOYMENT.md
├── quality-reports/
│   ├── code-review.md
│   ├── test-results.txt
│   ├── credo-report.txt
│   └── dialyzer-report.txt
└── SUMMARY.md
```

### Summary Report Structure

```markdown
# 💻 Code Generation Summary: [Feature Name]

## Overview
[Executive summary of implementation]

## Generated Code
### New Files
- `[file1]` - [Description]
- `[file2]` - [Description]

### Modified Files
- `[file3]` - [Changes made]
- `[file4]` - [Changes made]

## Quality Assurance Results
### Code Review: ✅ PASS
- [Review finding 1]
- [Review finding 2]

### Testing: ✅ PASS
- Unit Tests: 45/45 passing (95% coverage)
- Integration Tests: 12/12 passing
- Property Tests: 8/8 passing

### Static Analysis: ✅ PASS
- Credo: No issues
- Dialyzer: No discrepancies
- Sobelow: No security issues

### Performance: ✅ PASS
- Benchmarks within acceptable range
- No resource leaks detected

## Deployment Instructions
1. [Step 1]
2. [Step 2]
3. [Step 3]

## Testing Instructions
```

# Run tests mix test

# Run with coverage mix test --cover

# Run specific test file mix test test/[module]_test.exs

```

## Next Steps
- [ ] Review generated code
- [ ] Run full test suite
- [ ] Commit changes
- [ ] Deploy to staging
- [ ] Monitor performance

## Agent Contributions
- **[Lead Agent]**: Core implementation
- **[Specialist 1]**: [Specific contribution]
- **[QA Review]**: Code review and quality gates
- **[QA Testing]**: Test generation and validation
```

## Usage Examples

### Example 1: New Feature Implementation

```bash
/code "Add Redis caching layer to storage adapters for improved read performance"

# Output:
💻 CODE TEAM SELECTION COMPLETE
Selected Agents:
  Lead: storage-core-architect (Storage expertise)
  Specialists:
    • elixir-core-specialist (Elixir/OTP implementation)
    • backend-performance-engineer (Caching strategies)
  QA Team:
    • qa-review-specialist (Mandatory code review)
    • qa-testing-specialist (Mandatory testing)

📋 REFINED REQUIREMENTS:
  Functional:
    • Redis adapter implementing Storable trait
    • Cache-aside pattern for reads
    • Write-through caching for consistency

  Non-Functional:
    • Performance: <10ms cache hit latency
    • Consistency: Eventual consistency acceptable
    • Scalability: Support 100K ops/sec

  Testing:
    • Unit tests for Redis adapter
    • Integration tests with existing adapters
    • Performance benchmarks
    • Cache invalidation tests

[Interactive validation presented]
```

### Example 2: Bug Fix

```bash
/code "Fix memory leak in LiveView dashboard when subscribing to real-time updates"

# Output:
💻 CODE TEAM SELECTION COMPLETE
Selected Agents:
  Lead: phoenix-liveview-specialist (LiveView expertise)
  Specialists:
    • elixir-core-specialist (Process management)
    • backend-performance-engineer (Memory profiling)
  QA Team:
    • qa-review-specialist (Code review)
    • qa-testing-specialist (Regression testing)

📋 REFINED REQUIREMENTS:
  Functional:
    • Proper PubSub subscription cleanup
    • Process monitoring for dead connections
    • Graceful socket termination

  Testing:
    • Memory leak detection tests
    • Subscription lifecycle tests
    • Load testing with 1000+ connections

[Debugging analysis and fix generation]
```

### Example 3: Refactoring

```bash
/code "Refactor storage adapter contract tests to use property-based testing"

# Output:
💻 CODE TEAM SELECTION COMPLETE
Selected Agents:
  Lead: qa-testing-specialist (Testing expertise)
  Specialists:
    • elixir-core-specialist (StreamData/PropCheck)
    • storage-core-architect (Adapter contracts)
  QA Team:
    • qa-review-specialist (Refactoring validation)

📋 REFINED REQUIREMENTS:
  Functional:
    • Convert existing contract tests to properties
    • Generate random test data with StreamData
    • Maintain existing coverage

  Testing:
    • All existing tests as properties
    • Edge case coverage validation
    • Performance impact assessment

[Refactoring plan and execution]
```

## Integration with Development Workflow

### Pre-Commit Hook Integration

```bash
# Automatically run quality gates before commit
.git/hooks/pre-commit
#!/bin/bash
# Generated code must pass all quality gates
mix format --check-formatted
mix credo --strict
mix test
mix dialyzer
```

### CI/CD Integration

```yaml
# .github/workflows/generated-code-validation.yml
name: Validate Generated Code
on: [push]
jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Run Quality Gates
        run: |
          mix format --check-formatted
          mix credo --strict
          mix test --cover
          mix dialyzer
```

## Auto-Update Mechanism

Same as `/brainstorm` - automatically updates when agent registry changes.

### Code Agent Index

```json
{
  "version": "1.0.0",
  "last_updated": "2025-10-02T00:00:00Z",
  "agents": {
    "implementation": [
      {
        "name": "elixir-core-specialist",
        "capabilities": ["elixir", "otp", "genserver", "supervision"],
        "file": ".claude/agents/elixir-core-specialist.md"
      }
    ],
    "qa": [
      {
        "name": "qa-review-specialist",
        "capabilities": ["code-review", "quality-gates", "best-practices"],
        "file": ".claude/agents/qa-review-specialist.md",
        "mandatory": true
      }
    ]
  }
}
```

---

**SUPREME COMMAND NOTE**: This command enforces enterprise-grade code quality through mandatory QA
gates and multi-agent code review. No code is delivered without passing all quality validation. This
ensures platform stability, security, and maintainability at all times.

---

**Migration Information**: - **Source**: .claude/commands/code.md - **Migrated**:
2025-11-13T20:32:53.875083Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
