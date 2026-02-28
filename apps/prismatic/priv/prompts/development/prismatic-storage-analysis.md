+++
title = "Prismatic Storage Analysis Prompt"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "development"
prompt_type = "system"
tags = ["elixir"]
source = ".claude/prompts"
source_file = ".claude/prompts/prismatic-storage-analysis.md"
provider = "any"
variables = ["company_name", "compliance_standard", "include_tests", "ip_address", "language", "module_name", "namespace"]
complexity = "advanced"
stability = "stable"
token_estimate = 969
use_cases = ["Code generation", "Development scaffolding", "Compliance verification", "Data visualization", "Test pattern reference"]
related_prompts = ["storage-adapter-development", "real-time-dashboard-development", "development-workflow", "reactor-prompt", "code-prompt"]
output_type = "object"
output_properties = {"code": "string", "documentation": "string", "dependencies": "array", "tests": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Context

You are analyzing the Prismatic Storage ecosystem - a unified, trait-based storage abstraction layer
for Elixir/Phoenix applications with comprehensive web management interface and real-time
dashboards.

## Key Components to Understand

- **Core Storage Traits**: Rust-inspired trait system using Elixir macros
- **Multiple Adapters**: ETS (in-memory), Ecto (PostgreSQL), Meilisearch (search), KuzuDB (graph)
- **LiveView Interface**: Real-time dashboards with Flowbite UI and Chart.js
- **Streaming Architecture**: GenStage/Flow/Broadway for backpressure handling
- **Health Monitoring**: Comprehensive adapter and system health monitoring

## Analysis Framework

### 1. Architecture Assessment

- Examine umbrella structure and bounded contexts
- Analyze trait implementation patterns and consistency
- Review adapter architecture and standardization
- Assess streaming data processing patterns

### 2. Code Quality Review

- Evaluate Elixir/OTP patterns and best practices
- Review LiveView implementation and real-time features
- Analyze test coverage and quality assurance
- Assess documentation completeness and accuracy

### 3. Performance Analysis

- Review storage adapter performance characteristics
- Analyze streaming processing efficiency
- Evaluate real-time dashboard performance
- Assess scalability patterns and bottlenecks

### 4. Integration Assessment

- Review Phoenix integration patterns
- Analyze Flowbite UI implementation
- Evaluate Chart.js integration and performance
- Assess telemetry and monitoring integration

## Specific Focus Areas

### Storage Abstraction Layer

```elixir
# Analyze patterns like this:
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.put(:database, "user:123", user_data)
PrismaticStorage.put(:search_index, "user:123", user_data)
```

### Real-time Dashboards

- System Health monitoring (CPU, Memory, Storage)
- Business Intelligence analytics patterns
- Chart.js integration with LiveView hooks
- Flowbite design system compliance

### Streaming Processing

```elixir
# Patterns to examine:
PrismaticStorage.stream(:database, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.map(&process_user/1)
|> Flow.into(PrismaticStorage.stream_sink(:search_index))
```

## Expected Deliverables

1. **Architecture Analysis Report** - Comprehensive system overview
1. **Code Quality Assessment** - Detailed quality metrics and recommendations
1. **Performance Evaluation** - Performance analysis with optimization suggestions
1. **Integration Review** - Assessment of component integration quality
1. **Improvement Recommendations** - Specific, actionable improvement suggestions

## Key Questions to Address

- How effectively does the trait system abstract storage differences?
- Are the real-time dashboards performant and user-friendly?
- Is the streaming architecture properly handling backpressure?
- How well does the system scale across different storage backends?
- Are the Flowbite UI patterns consistently implemented?
- Is the health monitoring comprehensive and actionable?

## Success Criteria

- Clear understanding of system architecture and patterns
- Identification of strengths and areas for improvement
- Specific, actionable recommendations for enhancement
- Assessment of system readiness for production scaling
- Evaluation of code maintainability and extensibility

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
