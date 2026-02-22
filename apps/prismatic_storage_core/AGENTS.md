---
title: "Prismatic Storage Core - Agent Specifications"
application: "prismatic_storage_core"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, core, traits, protocols, foundation, architecture]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage Core - Agent Deployment Guide

## Overview

The **Prismatic Storage Core** is the foundational component of the storage ecosystem, defining the trait system, protocols, and behaviors that enable Rust-inspired storage abstraction in Elixir. This document specifies the agent deployment patterns and coordination workflows required for development, maintenance, and evolution of the core storage architecture.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for storage architecture and trait system design
- **`/px_architecture_coordinator`** - Platform-wide integration and consistency guardian
- **`/prismatic_supreme_commander`** - Cross-domain orchestration and strategic decisions
- **`/strategic_command`** - Long-term architectural planning and evolution

### Primary Agents (Tier 1 - Essential)

#### Core Development
- **`/elixir_core_specialist`** - Elixir language expertise, macro programming, behavior patterns
  - **Focus**: Trait implementation, protocol design, compile-time verification
  - **Authority**: Full authority over Elixir patterns and macro systems

- **`/storage_architecture_expert`** - Storage abstraction design and multi-backend patterns
  - **Focus**: Trait composition, type systems, storage interface design
  - **Authority**: High authority over trait specifications

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive test strategy and contract testing
  - **Focus**: Trait verification, protocol compliance, behavior testing
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Trait system consistency, API design review
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Performance & Optimization
- **`/backend_performance_engineer`** - Performance optimization and benchmarking
  - **Focus**: Trait implementation efficiency, macro expansion optimization
  - **Collaboration**: Works with elixir_core_specialist on optimization

#### Documentation & Standards
- **`/technical_documentation_specialist`** - Comprehensive documentation
  - **Focus**: Trait system documentation, protocol specifications, usage examples
  - **Collaboration**: Works with all primary agents

#### Integration & Migration
- **`/migration_orchestration_specialist`** - Trait evolution and backwards compatibility
  - **Focus**: Trait versioning, migration paths, deprecation strategies
  - **Collaboration**: Coordinates with px_architecture_coordinator

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical trait issues
- **`/hit_and_run_specialist`** - Quick fixes and patches
- **`/search_and_destroy_commando`** - Bug hunting in trait implementations

## Deployment Patterns

### Pattern 1: New Trait Development

**Objective**: Design and implement a new storage trait

**Agent Coordination Workflow**:

1. **Strategic Planning** (Supreme Command)
   ```
   /storage_core_architect → Analyze requirements and design trait interface
   /px_architecture_coordinator → Ensure platform consistency
   ```

2. **Trait Design** (Primary Agents)
   ```
   /elixir_core_specialist → Design macro structure and behavior patterns
   /storage_architecture_expert → Define trait contracts and composition rules
   /qa_testing_specialist → Design contract test requirements
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement trait macro and behavior
   /backend_performance_engineer → Optimize macro expansion and runtime
   /technical_documentation_specialist → Document trait API and usage
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Implement contract tests
   /qa_review_specialist → Review trait design and implementation
   /storage_core_architect → Final approval
   ```

**Example Scenario**: Adding `Cacheable` trait for TTL support

```elixir
# Step 1: Trait definition (led by /elixir_core_specialist)
defmodule PrismaticStorageCore.Traits.Cacheable do
  @callback set_ttl(adapter :: term(), key :: term(), ttl :: non_neg_integer()) ::
    :ok | {:error, term()}

  @callback get_ttl(adapter :: term(), key :: term()) ::
    {:ok, non_neg_integer()} | {:error, term()}
end

# Step 2: Contract tests (led by /qa_testing_specialist)
defmodule PrismaticStorageCore.CacheableContractTest do
  use ExUnit.Case, async: true

  defmacro __using__(opts) do
    # Contract test implementation
  end
end
```

### Pattern 2: Protocol Optimization

**Objective**: Optimize protocol dispatch and trait resolution

**Agent Coordination Workflow**:

1. **Performance Analysis** (Performance Focus)
   ```
   /backend_performance_engineer → Benchmark current implementation
   /elixir_core_specialist → Analyze protocol dispatch patterns
   ```

2. **Optimization Strategy** (Architecture)
   ```
   /storage_core_architect → Review optimization approach
   /px_architecture_coordinator → Ensure no platform regressions
   ```

3. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement optimizations
   /backend_performance_engineer → Verify performance gains
   ```

4. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Ensure no behavioral changes
   /qa_review_specialist → Review optimization safety
   ```

### Pattern 3: Trait System Evolution

**Objective**: Evolve trait system while maintaining backwards compatibility

**Agent Coordination Workflow**:

1. **Strategic Planning** (Supreme Command)
   ```
   /strategic_command → Long-term vision and evolution path
   /storage_core_architect → Design evolution strategy
   ```

2. **Migration Design** (Migration + Architecture)
   ```
   /migration_orchestration_specialist → Design migration path
   /storage_architecture_expert → Define compatibility layers
   /elixir_core_specialist → Design macro transition strategy
   ```

3. **Implementation** (Coordinated)
   ```
   /elixir_core_specialist → Implement new trait system
   /migration_orchestration_specialist → Implement compatibility shims
   /technical_documentation_specialist → Document migration guide
   ```

4. **Verification** (Comprehensive Testing)
   ```
   /qa_testing_specialist → Test new and legacy adapters
   /qa_review_specialist → Comprehensive compatibility review
   ```

### Pattern 4: Production Troubleshooting

**Objective**: Diagnose and fix critical trait system issues

**Agent Coordination Workflow**:

1. **Rapid Assessment** (Tactical)
   ```
   /storage_commando → Initial triage and impact assessment
   /storage_core_architect → Strategic guidance
   ```

2. **Root Cause Analysis** (Specialists)
   ```
   /elixir_core_specialist → Analyze macro expansion and protocol dispatch
   /backend_performance_engineer → Performance profiling
   ```

3. **Fix Implementation** (Tactical + Core)
   ```
   /hit_and_run_specialist → Quick patch if needed
   /elixir_core_specialist → Proper fix implementation
   ```

4. **Verification** (Quality)
   ```
   /qa_testing_specialist → Regression testing
   /qa_review_specialist → Fix review and approval
   ```

## Usage Examples

### Example 1: Adding Transactional Trait

**Scenario**: Implement transaction support for adapters that support ACID operations

**Agent Deployment**:

```mermaid
graph TD
    A[/storage_core_architect] -->|Design| B[/elixir_core_specialist]
    A -->|Coordinate| C[/storage_architecture_expert]
    B -->|Implement| D[Transactional Trait]
    C -->|Specify| D
    D -->|Test| E[/qa_testing_specialist]
    E -->|Review| F[/qa_review_specialist]
    F -->|Approve| A
```

**Step-by-Step**:

1. **Requirements Analysis** (`/storage_core_architect`)
   - Analyze transaction requirements across different storage backends
   - Design trait interface for begin/commit/rollback operations
   - Consider nested transaction support

2. **Trait Design** (`/elixir_core_specialist` + `/storage_architecture_expert`)
   - Design transaction behavior with proper callbacks
   - Define transaction isolation levels
   - Create macro for transaction blocks

3. **Implementation** (`/elixir_core_specialist`)
   ```elixir
   defmodule PrismaticStorageCore.Traits.Transactional do
     @callback begin_transaction(adapter :: term(), opts :: keyword()) ::
       {:ok, transaction :: term()} | {:error, term()}

     @callback commit_transaction(adapter :: term(), transaction :: term()) ::
       :ok | {:error, term()}

     @callback rollback_transaction(adapter :: term(), transaction :: term()) ::
       :ok | {:error, term()}

     defmacro transaction(adapter, do: block) do
       quote do
         case begin_transaction(unquote(adapter)) do
           {:ok, txn} ->
             try do
               result = unquote(block)
               commit_transaction(unquote(adapter), txn)
               result
             rescue
               error ->
                 rollback_transaction(unquote(adapter), txn)
                 reraise error, __STACKTRACE__
             end
           error -> error
         end
       end
     end
   end
   ```

4. **Contract Testing** (`/qa_testing_specialist`)
   - Create contract tests for transaction semantics
   - Test isolation levels and concurrent access
   - Verify rollback behavior

5. **Documentation** (`/technical_documentation_specialist`)
   - Document transaction trait API
   - Provide usage examples
   - Document isolation level guarantees

### Example 2: Protocol Performance Optimization

**Scenario**: Optimize protocol dispatch for high-throughput operations

**Agent Deployment**:

1. **Benchmarking** (`/backend_performance_engineer`)
   ```elixir
   # Benchmark current protocol dispatch
   Benchee.run(%{
     "protocol_get" => fn -> Protocol.get(adapter, key) end,
     "direct_get" => fn -> Adapter.get(adapter, key) end
   })
   ```

2. **Analysis** (`/elixir_core_specialist`)
   - Profile protocol compilation and dispatch
   - Analyze inline opportunities
   - Identify bottlenecks in trait resolution

3. **Optimization** (`/elixir_core_specialist` + `/backend_performance_engineer`)
   - Implement protocol fast path for common cases
   - Add compile-time resolution where possible
   - Optimize macro expansion

4. **Verification** (`/qa_testing_specialist`)
   - Verify no behavioral changes
   - Confirm performance improvements
   - Test edge cases

## Coordination Workflows

### Multi-Agent Collaboration for Complex Tasks

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        PC[/px_architecture_coordinator]
    end

    subgraph Primary Agents
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
        QR[/qa_review_specialist]
    end

    subgraph Supporting Agents
        BP[/backend_performance_engineer]
        TD[/technical_documentation_specialist]
        MO[/migration_orchestration_specialist]
    end

    SC -->|Strategic Direction| EC
    SC -->|Architecture Decisions| SA
    PC -->|Platform Integration| SC

    EC -->|Implementation| QT
    SA -->|Specifications| QT
    QT -->|Test Results| QR
    QR -->|Approval| SC

    BP -.->|Performance Input| EC
    TD -.->|Documentation| EC
    MO -.->|Migration Strategy| SA
```

## Domain-Specific Coordinators

### Storage Architecture Coordination

- **Primary Coordinator**: `/storage_core_architect`
- **Coordinates With**:
  - Database adapters: `/database_core_specialist`
  - Cache adapters: `/backend_performance_engineer`
  - Search adapters: `/search_intelligence_platform_coordinator`
  - Graph adapters: `/database_core_specialist`

### Cross-Domain Integration

- **Platform Coordinator**: `/px_architecture_coordinator`
- **Ensures**:
  - Consistent trait implementations across all adapters
  - Platform-wide type safety
  - Telemetry integration standards
  - Health monitoring consistency

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Storage Core Architect**: [../../.claude/agents/domain/storage-core-architect.md](../../.claude/agents/domain/storage-core-architect.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)
- **QA Testing Specialist**: [../../.claude/agents/qa-testing-specialist.md](../../.claude/agents/qa-testing-specialist.md)
- **Coordinators**: [../../.claude/coordinators/](../../.claude/coordinators/)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md)
- **Root Storage Architecture**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)
- **Trait System Patterns**: [../../.claude/fragments/trait-system-patterns.md](../../.claude/fragments/trait-system-patterns.md)
- **Storage Performance Patterns**: [../../.claude/fragments/storage-performance-patterns.md](../../.claude/fragments/storage-performance-patterns.md)
- **Testing Patterns**: [../../.claude/fragments/storage-testing-patterns.md](../../.claude/fragments/storage-testing-patterns.md)

## Best Practices

### When to Deploy Which Agents

#### Feature Development
- **Always**: `/storage_core_architect`, `/elixir_core_specialist`, `/qa_testing_specialist`
- **Often**: `/storage_architecture_expert`, `/technical_documentation_specialist`
- **Sometimes**: `/backend_performance_engineer`, `/migration_orchestration_specialist`

#### Performance Work
- **Always**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Often**: `/storage_core_architect`, `/qa_testing_specialist`
- **Sometimes**: `/storage_architecture_expert`

#### Migration/Evolution
- **Always**: `/storage_core_architect`, `/migration_orchestration_specialist`, `/elixir_core_specialist`
- **Often**: `/qa_testing_specialist`, `/technical_documentation_specialist`
- **Sometimes**: `/px_architecture_coordinator`

#### Production Issues
- **Immediate**: `/storage_commando`, `/storage_core_architect`
- **Follow-up**: `/elixir_core_specialist`, `/qa_testing_specialist`
- **Root Cause**: `/backend_performance_engineer`, `/storage_architecture_expert`

### Agent Communication Patterns

1. **Top-Down Authority Flow**
   - Supreme Command → Primary Agents → Supporting Agents
   - Strategic decisions flow from `/storage_core_architect`

2. **Peer Collaboration**
   - Primary agents collaborate directly on implementation
   - `/elixir_core_specialist` ↔ `/storage_architecture_expert`

3. **Quality Gates**
   - All changes approved by QA agents
   - `/qa_testing_specialist` → `/qa_review_specialist` → `/storage_core_architect`

4. **Rapid Response**
   - Tactical agents can escalate immediately to Supreme Command
   - `/storage_commando` → `/storage_core_architect` (direct line)

## Success Metrics

### Agent Deployment Effectiveness

- **Coverage**: All trait development uses appropriate agent coordination
- **Quality**: Zero critical trait system bugs in production
- **Performance**: Sub-microsecond protocol dispatch overhead
- **Compliance**: 100% contract test coverage for all traits
- **Documentation**: Every trait has comprehensive examples and doctests

### Collaboration Efficiency

- **Response Time**: Tactical agents respond within 5 minutes
- **Resolution Time**: Critical issues resolved within 2 hours
- **Review Cycle**: Quality reviews completed within 24 hours
- **Integration**: Platform-wide changes coordinated within 48 hours

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/storage_core_architect` (Supreme)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
