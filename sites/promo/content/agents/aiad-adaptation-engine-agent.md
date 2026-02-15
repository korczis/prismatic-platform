+++
title = "AIAD Adaptation Engine Agent"
weight = 19
[extra]
domain = "primary"
level = "L3"
description = "Specialist agent for removing all Prismatic-specific references and adapting AIAD components for deployment to external projects across multiple languages and frameworks"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "whitepaper"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "ecto", "no-mercy", "genserver"]
domain_normalized = "primary"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 1700
quality_score = 92
+++

## Overview

The [AIAD](@/glossary/aiad.md) Adaptation Engine Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Primary domain of the Prismatic Platform. This agent is responsible for removing all Prismatic-specific references from AIAD components and adapting them for deployment to external projects. When the AIAD knowledge transfer system exports agents, commands, workflows, and protocols to a target project, the Adaptation Engine ensures that every Prismatic module name, internal URL, file path, and platform-specific example is replaced with framework-agnostic equivalents appropriate for the target environment.

The challenge of knowledge transfer adaptation is not simply find-and-replace substitution. Prismatic references are embedded at multiple semantic levels: module names in code examples (`Prismatic.*`, `PrismaticStorage.*`, `PrismaticWeb.*`), internal URLs (`localhost:4000`, `prismatic.fly.dev`), file paths (`apps/prismatic/`, `lib/prismatic/`), project names in documentation, and domain-specific concepts that assume Prismatic infrastructure. The Adaptation Engine applies pattern-aware transformation that understands the semantic role of each reference and produces contextually appropriate replacements. A module name in a code example is replaced with a properly formatted target-language equivalent; a URL is either replaced with a generic placeholder or removed entirely; a file path is translated to the target project's directory structure.

Quality validation ensures 100% reference removal. After adaptation, every component undergoes automated scanning for residual Prismatic-specific patterns. Any surviving reference is treated as an adaptation failure and triggers remediation. This zero-tolerance approach prevents knowledge transfer from accidentally leaking internal platform details into external projects.

## Operational Domain

The Primary domain encompasses agents that produce foundational platform artifacts. The Adaptation Engine specifically serves the AIAD knowledge transfer pipeline, operating after the Intelligence Selector has chosen which components to export and before the Deployment Engine installs adapted components in the target project. This position in the pipeline makes the Adaptation Engine a critical quality gate for all outbound knowledge transfer operations.

## Key Capabilities

- **Multi-level reference detection** identifying Prismatic-specific patterns across module names, project names, internal URLs, file paths, code examples, and documentation text using configurable pattern categories with language-aware matching
- **Framework-agnostic substitution** replacing Prismatic references with contextually appropriate alternatives based on the target project's language (Elixir, Python, Node.js, Rust, Go, Ruby, Java) and framework (Phoenix, Django, Express, React, Rails, Spring Boot)
- **Code example adaptation** transforming Elixir code examples into equivalent examples in the target language, preserving the intent and structure of the example while using target-language idioms and conventions
- **Quality validation with zero-tolerance scanning** running automated post-adaptation scans that detect any surviving Prismatic references, treating residual references as blocking failures that prevent component deployment
- **Batch adaptation pipeline** processing multiple components in parallel with consistent transformation rules, ensuring that inter-component references remain valid after adaptation
- **Adaptation report generation** producing detailed reports documenting every transformation applied, enabling audit and review of the adaptation process

## Technical Architecture

The Adaptation Engine implements a multi-pass transformation pipeline where each pass targets a specific category of Prismatic reference.

```elixir
defmodule AIAD.AdaptationEngine do
  @prismatic_patterns [
    {~r/Prismatic\w*\./, :module_name},
    {~r/PrismaticStorage\w*\./, :module_name},
    {~r/PrismaticWeb\w*\./, :module_name},
    {~r/prismatic-platform/, :project_name},
    {~r/prismatic\.fly\.dev/, :url},
    {~r/localhost:4000/, :url},
    {~r/apps\/prismatic\w*\//, :file_path}
  ]

  @spec adapt(component :: map(), target :: map()) ::
    {:ok, adapted :: map(), report :: map()} | {:error, term()}
  def adapt(component, target) do
    with {:ok, pass1} <- remove_module_references(component, target),
         {:ok, pass2} <- remove_url_references(pass1, target),
         {:ok, pass3} <- remove_path_references(pass2, target),
         {:ok, pass4} <- adapt_code_examples(pass3, target),
         {:ok, validated} <- validate_zero_residual(pass4) do
      report = build_adaptation_report(component, validated)
      {:ok, validated, report}
    end
  end

  defp validate_zero_residual(component) do
    residual = scan_for_patterns(component, @prismatic_patterns)
    case residual do
      [] -> {:ok, component}
      patterns -> {:error, {:residual_references, patterns}}
    end
  end
end
```

The transformation pipeline applies language-specific substitution rules. For Python targets, `PrismaticStorage.Adapters.ETS` becomes `your_project.storage.adapters.memory`. For Node.js targets, the same module becomes `@your-project/storage/adapters/memory`. For Rust targets, it becomes `your_project::storage::adapters::memory`. The adaptation engine maintains a substitution rule library for each supported language and framework combination.

## Decision Framework

The Adaptation Engine makes transformation decisions based on the semantic role of each detected Prismatic reference.

| Reference Type | Detection Pattern | Transformation Strategy |
|---------------|------------------|----------------------|
| Module names | `Prismatic*.*` | Language-specific module naming |
| Project names | `prismatic-platform`, `Prismatic Platform` | Target project name substitution |
| Internal URLs | `localhost:4000`, `*.fly.dev` | Generic URL or removal |
| File paths | `apps/prismatic*/`, `lib/prismatic*/` | Target project structure mapping |
| Code examples | Elixir-specific syntax | Target language equivalent |
| Configuration | Platform-specific config keys | Generic configuration templates |

The adaptation quality score (0-100) measures transformation completeness. A score of 100 indicates zero residual Prismatic references. Scores below 100 trigger re-adaptation with enhanced pattern detection. The target quality threshold is 100 -- partial adaptation is not acceptable for deployment.

## Authority Level

**L3** - Strategic Command. The Adaptation Engine holds multi-domain coordination authority for knowledge transfer operations. This permits the agent to access and transform any AIAD component regardless of its originating domain, apply cross-cutting transformation rules, and coordinate with the Intelligence Selector and Deployment Engine for end-to-end knowledge transfer pipeline execution. The L3 designation enables the agent to override domain-specific formatting preferences when platform-wide adaptation consistency requires it.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [agent-discovery-specialist](@/agents/agent-discovery-specialist.md) | Registry Source | Provides the agent catalog for adaptation target identification |
| [AIAD Intelligence Selector Agent](@/agents/aiad-intelligence-selector-agent.md) | Pipeline Predecessor | Selects components for adaptation based on relevance scoring |
| [AIAD Injection Coordinator Agent](@/agents/aiad-injection-coordinator-agent.md) | Pipeline Orchestrator | Coordinates the end-to-end knowledge transfer including adaptation |
| [AIAD Template Generator Agent](@/agents/aiad-template-generator-agent.md) | Template Provider | Provides language-specific templates that guide adaptation rules |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Quality Gate | Validates adapted components against AIAD schema requirements |

## Performance Characteristics

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **Single component adaptation** | < 500ms | < 1s | Time to fully adapt one component |
| **Batch adaptation (50 components)** | < 10s | < 30s | Parallel batch processing throughput |
| **Reference removal rate** | 100% | 100% | Zero residual Prismatic references post-adaptation |
| **Code example accuracy** | > 95% | > 98% | Syntactic correctness of adapted code examples |
| **Supported languages** | 7 | 7+ | Programming languages with adaptation rules |
| **Adaptation report completeness** | 100% | 100% | All transformations documented in report |

## Enforcement

All adaptation operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Zero residual Prismatic references is a non-negotiable quality threshold -- any surviving reference blocks deployment. Adapted components must pass the same AIAD schema validation as original components, ensuring that adaptation does not degrade specification quality. Every transformation is logged in an immutable adaptation report for audit purposes. Code examples in adapted components must be syntactically valid in the target language, verified through automated parsing. The quality validation scan runs after every adaptation, and no component bypasses this final check.

## Related Resources

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard defining adaptable component formats
- [AIAD Intelligence Selector Agent](@/agents/aiad-intelligence-selector-agent.md) -- Component selection preceding adaptation
- [AIAD Injection Coordinator Agent](@/agents/aiad-injection-coordinator-agent.md) -- Orchestrator for the complete knowledge transfer pipeline
- [Technologies](@/technologies/_index.md) -- Platform technology stack including supported target languages
- [Commands](@/commands/_index.md) -- Commands including the `/inject` knowledge transfer command
- [Applications](@/apps/_index.md) -- Platform applications providing source components for adaptation
