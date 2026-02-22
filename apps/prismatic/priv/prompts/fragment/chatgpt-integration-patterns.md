+++
title = "ChatGPT Integration Patterns - Prismatic Platform"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir", "security"]
source = ".claude/fragments"
source_file = ".claude/fragments/chatgpt-integration-patterns.md"
provider = "any"
variables = ["mode", "focus", "target_size", "include_deps", "since", "type", "context", "priority", "duration", "action", "project", "auto_create", "workflow", "topic", "output_format", "incident_id", "severity", "affected_systems", "time_constraint", "review_scope", "last_review_date", "problem_description", "urgency_level"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3672
use_cases = ["Code snippet integration", "Reusable component", "Compliance verification", "Elixir module generation", "Test pattern reference"]
related_prompts = ["cross-domain-integration-patterns", "agent-workflow-optimization-patterns", "green-beret-tactical-patterns", "archer-communication-protocols", "investigation-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Fragment Type**: ChatGPT Integration Patterns
**Domain**: AI Consultation and Coordination
**Authority**: ARCHER SUPREME - Strategic ChatGPT Integration
**Created**: 2025-12-05
**Version**: 1.0.0

## 🚀 Overview

Comprehensive patterns and templates for seamless ChatGPT integration across the Prismatic Platform ecosystem. These patterns enable efficient consultation workflows, archive management, and multi-AI coordination.

## 🎯 Core Integration Patterns

### 1. Archive Creation Pattern

**Purpose**: Optimized platform archive creation for ChatGPT consumption

```bash
# Basic archive creation
/chatgpt-pack --mode standard --focus balanced

# Quick consultation setup
/chatgpt-pack --mode fast --focus documentation --target-size 200MB

# Comprehensive architecture review
/chatgpt-pack --mode full --focus architecture --include-deps

# Incremental updates
/chatgpt-pack --mode incremental --since "2025-12-01" --focus source
```

**Template Variables**:
- `{{mode}}`: standard | fast | full | incremental
- `{{focus}}`: documentation | source | architecture | balanced
- `{{target_size}}`: Target archive size (e.g., "400MB")
- `{{include_deps}}`: Include dependencies (boolean)
- `{{since}}`: Date or commit for incremental updates

### 2. Consultation Initiation Pattern

**Purpose**: Strategic consultation workflow initiation

```bash
# Architecture consultation
/chatgpt-consult --type architecture --context comprehensive --mode collaborative

# Code review session
/chatgpt-consult --type code-review --context focused --mode interactive

# Problem-solving consultation
/chatgpt-consult --type problem-solving --context auto --mode rapid --priority high

# Strategic planning
/chatgpt-consult --type planning --context comprehensive --mode deep --duration 2h
```

**Template Variables**:
- `{{type}}`: architecture | code-review | problem-solving | planning | general
- `{{context}}`: auto | minimal | focused | comprehensive
- `{{mode}}`: interactive | rapid | deep | collaborative
- `{{priority}}`: low | normal | high | critical
- `{{duration}}`: Expected consultation duration

### 3. Project Synchronization Pattern

**Purpose**: ChatGPT project lifecycle management

```bash
# Create new project
/chatgpt-sync --action create --project "prismatic-consultation-$(date +%Y%m%d)"

# Sync current platform state
/chatgpt-sync --mode incremental --auto-create

# Full platform upload
/chatgpt-sync --mode full --project "prismatic-platform-v2"

# Check sync status
/chatgpt-sync --action status
```

**Template Variables**:
- `{{action}}`: sync | upload | create | status | list
- `{{mode}}`: full | incremental | forced
- `{{project}}`: ChatGPT project name
- `{{auto_create}}`: Automatically create project if not exists

### 4. Workflow Orchestration Pattern

**Purpose**: Multi-step consultation workflow coordination

```bash
# Rapid consultation workflow
/chatgpt-workflow --workflow rapid --topic "LLM integration optimization"

# Architecture review workflow
/chatgpt-workflow --workflow architecture --topic "Platform scalability" --duration 4h

# Implementation support workflow
/chatgpt-workflow --workflow implementation --topic "Real-time features" --mode collaborative

# Custom workflow
/chatgpt-workflow --workflow custom --topic "Regulatory compliance" --output-format documentation
```

**Template Variables**:
- `{{workflow}}`: rapid | architecture | implementation | problem-solving | strategic | custom
- `{{topic}}`: Consultation topic or objective
- `{{mode}}`: interactive | automated | collaborative | monitoring
- `{{output_format}}`: session | report | action-items | documentation | presentation

## 🔄 Advanced Integration Patterns

### 5. Multi-Phase Consultation Pattern

**Purpose**: Complex multi-session consultation coordination

```elixir
# Phase 1: Archive and Initial Consultation
/chatgpt-pack --mode full --focus architecture
/chatgpt-sync --action upload --project "architecture-review-2025"
/chatgpt-consult --type architecture --context comprehensive

# Phase 2: Implementation Planning
/chatgpt-workflow --workflow implementation --topic "Implementation roadmap"
/chatgpt-sync --mode incremental --since "phase1-complete"

# Phase 3: Validation and Documentation
/chatgpt-consult --type planning --mode collaborative
/chatgpt-workflow --workflow strategic --output-format documentation
```

### 6. Continuous Integration Pattern

**Purpose**: Automated ChatGPT integration with development workflows

```yaml
consultation_workflow:
  trigger: "major_architecture_change"
  steps:
    1. archive_creation:
        command: "/chatgpt-pack --mode incremental --focus architecture"
        auto_execute: true

    2. sync_project:
        command: "/chatgpt-sync --mode incremental"
        depends_on: "archive_creation"

    3. architecture_review:
        command: "/chatgpt-consult --type architecture --mode collaborative"
        depends_on: "sync_project"

    4. documentation_update:
        command: "/chatgpt-workflow --workflow strategic --output-format documentation"
        depends_on: "architecture_review"
```

### 7. Emergency Consultation Pattern

**Purpose**: Rapid response for critical issues

```bash
# Emergency consultation setup (< 5 minutes)
/chatgpt-pack --mode fast --focus source --max-size 100MB
/chatgpt-sync --action create --project "emergency-$(date +%Y%m%d-%H%M)" --mode forced
/chatgpt-consult --type problem-solving --mode rapid --priority critical
```

**Emergency Variables**:
- `{{incident_id}}`: Unique incident identifier
- `{{severity}}`: low | medium | high | critical
- `{{affected_systems}}`: List of affected platform components
- `{{time_constraint}}`: Maximum time for resolution

## 🌐 Mycelial Integration Patterns

### 8. Flow Coordination Pattern

**Purpose**: Integration with platform mycelial flows

```elixir
# Mycelial flow coordination
%{
  trigger: "consultation_request",
  flow: "chatgpt-consultation-flow",
  stages: [
    :preparation,
    :context_optimization,
    :consultation_execution,
    :outcome_synthesis,
    :knowledge_integration
  ],
  coordination: :mycelial_network,
  agents: [
    "chatgpt-integration-commander",
    "chatgpt-consultation-coordinator",
    "chatgpt-archive-specialist"
  ]
}
```

### 9. Event-Driven Integration Pattern

**Purpose**: Reactive ChatGPT integration based on platform events

```elixir
# Event-driven consultation triggers
platform_events = [
  %{
    event: "compilation_warnings_increase",
    threshold: "> 50 warnings",
    action: "/chatgpt-consult --type code-review --context focused"
  },
  %{
    event: "test_failures_spike",
    threshold: "> 10% failure rate",
    action: "/chatgpt-workflow --workflow problem-solving --mode rapid"
  },
  %{
    event: "performance_degradation",
    threshold: "> 20% slowdown",
    action: "/chatgpt-consult --type architecture --mode collaborative"
  }
]
```

## 📊 Quality Assurance Patterns

### 10. Validation and Verification Pattern

**Purpose**: Ensure consultation quality and outcomes

```bash
# Pre-consultation validation
mix quality.gates                    # Validate platform state
mix test --cover                     # Ensure test coverage
/chatgpt-pack --mode standard --validate

# Post-consultation verification
mix compile --warnings-as-errors     # Verify no regressions
mix quality.gates                    # Re-validate quality
mix test                             # Ensure all tests pass
```

### 11. Context Optimization Pattern

**Purpose**: Optimize context for ChatGPT consumption

```elixir
defmodule ChatGPTContextOptimizer do
  @doc "Optimize platform context for ChatGPT consultation"
  def optimize_context(focus_area, constraints \\ %{}) do
    constraints
    |> Map.put_new(:max_size, "400MB")
    |> Map.put_new(:include_tests, false)
    |> Map.put_new(:include_deps, false)
    |> apply_focus_filters(focus_area)
    |> compress_for_efficiency()
    |> validate_size_constraints()
  end

  defp apply_focus_filters(context, :architecture) do
    context
    |> include_architecture_docs()
    |> include_core_modules()
    |> exclude_implementation_details()
  end

  defp apply_focus_filters(context, :source) do
    context
    |> include_all_source_files()
    |> include_minimal_docs()
    |> exclude_generated_files()
  end
end
```

## 🎯 Usage Templates

### Template 1: Architecture Review Session

```markdown
## Architecture Review Preparation

**Objective**: Comprehensive platform architecture review
**Duration**: 2-4 hours
**Participants**: Platform architects, ChatGPT consultation

### Pre-Session Setup:
1. `/chatgpt-pack --mode full --focus architecture --include-deps`
2. `/chatgpt-sync --action create --project "architecture-review-$(date +%Y%m%d)"`
3. Prepare architectural questions and focus areas

### Session Execution:
1. `/chatgpt-consult --type architecture --context comprehensive --mode collaborative`
2. Document key insights and recommendations
3. Identify action items and implementation priorities

### Post-Session Actions:
1. `/chatgpt-workflow --workflow strategic --output-format documentation`
2. Update architecture documentation
3. Create implementation roadmap
```

### Template 2: Code Review Workflow

```markdown
## Code Review Consultation

**Objective**: Quality-focused code review with AI assistance
**Duration**: 30-60 minutes
**Scope**: {{review_scope}} (e.g., "authentication module")

### Setup:
1. `/chatgpt-pack --mode incremental --focus source --since "{{last_review_date}}"`
2. `/chatgpt-sync --mode incremental`

### Review Process:
1. `/chatgpt-consult --type code-review --context focused --mode interactive`
2. Focus areas: code quality, security, performance, maintainability
3. Document findings and recommendations

### Follow-up:
1. Implement recommended improvements
2. Re-run quality gates: `mix quality.gates`
3. Update code review checklist
```

### Template 3: Problem-Solving Session

```markdown
## Problem-Solving Consultation

**Objective**: Resolve complex technical challenges
**Problem**: {{problem_description}}
**Urgency**: {{urgency_level}}

### Rapid Response Setup:
1. `/chatgpt-pack --mode fast --focus source --max-size 150MB`
2. `/chatgpt-sync --action create --project "problem-solving-$(date +%Y%m%d-%H%M)"`

### Problem Analysis:
1. `/chatgpt-consult --type problem-solving --mode rapid --priority {{urgency_level}}`
2. Provide detailed problem description and context
3. Include error logs, stack traces, and reproduction steps

### Solution Implementation:
1. `/chatgpt-workflow --workflow implementation --mode collaborative`
2. Implement recommended solutions
3. Validate fixes with comprehensive testing
```

## 🔧 Integration Best Practices

### 1. Archive Optimization
- Use appropriate focus modes for consultation type
- Optimize file selection for AI consumption
- Maintain reasonable archive sizes (< 500MB)
- Include relevant context while excluding noise

### 2. Consultation Efficiency
- Start with rapid consultations for quick insights
- Escalate to deep/collaborative modes for complex issues
- Use appropriate context levels (minimal → comprehensive)
- Document insights for future reference

### 3. Project Management
- Use descriptive project names with timestamps
- Maintain incremental sync for efficiency
- Regular cleanup of obsolete projects
- Monitor usage and costs

### 4. Workflow Coordination
- Select appropriate workflow types for objectives
- Use automation for repetitive consultation patterns
- Integrate with existing development workflows
- Maintain quality gates throughout process

### 5. Quality Assurance
- Validate platform state before consultations
- Verify no regressions after implementing recommendations
- Maintain comprehensive test coverage
- Document consultation outcomes

## 🚀 Advanced Usage Patterns

### Pattern A: Continuous Architecture Evolution

```bash
# Weekly architecture review automation
cron_schedule="0 9 * * MON"  # Every Monday 9 AM
/chatgpt-pack --mode incremental --since "1 week ago" --focus architecture
/chatgpt-sync --mode incremental
/chatgpt-workflow --workflow architecture --topic "Weekly platform evolution review"
```

### Pattern B: Performance Optimization Workflow

```bash
# Performance-focused consultation
/chatgpt-pack --mode standard --focus source --include-benchmarks
/chatgpt-consult --type architecture --context focused --mode collaborative --topic "Performance bottleneck analysis"
/chatgpt-workflow --workflow implementation --topic "Performance optimization implementation"
```

### Pattern C: Security Review Integration

```bash
# Security-focused review workflow
/chatgpt-pack --mode full --focus security --include-dependencies
/chatgpt-consult --type code-review --context comprehensive --mode deep --focus security
/chatgpt-workflow --workflow strategic --output-format documentation --topic "Security assessment report"
```

## 📈 Success Metrics

### Consultation Effectiveness
- **Response Quality**: Measure actionability of ChatGPT recommendations
- **Implementation Success**: Track successful implementation of suggestions
- **Time Efficiency**: Monitor consultation duration vs. value delivered
- **Problem Resolution**: Success rate of problem-solving consultations

### Integration Efficiency
- **Archive Creation Time**: Optimize for < 2 minutes for standard archives
- **Sync Performance**: Incremental syncs < 30 seconds
- **Context Relevance**: Quality of context provided to ChatGPT
- **Workflow Completion**: End-to-end workflow success rates

### Platform Impact
- **Code Quality Improvement**: Measurable quality metrics enhancement
- **Architecture Evolution**: Successful architectural improvements
- **Knowledge Integration**: Platform knowledge base enhancement
- **Development Velocity**: Impact on development speed and quality

---

**Pattern Status**: ✅ **PRODUCTION READY**
**Integration Level**: **COMPLETE** - Full platform integration
**Quality Standard**: **ARCHER SUPREME** - Revolutionary AI coordination
**Future Evolution**: Continuous improvement based on usage patterns

*These patterns enable seamless ChatGPT integration across the Prismatic Platform, providing foundation for AI-assisted development at scale.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
