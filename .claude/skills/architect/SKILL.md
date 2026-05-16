---
"name": "architect"
"description": "Strategic architecture decisions and design guidance with multi-agent architectural analysis and ADR generation for complex system design challenges"
"argument-hint": "[ARCHITECTURAL-CHALLENGE] [SCOPE]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "strategic-architecture"
"classification": "ARCHITECTURAL_DECISION"
"operational-authority": "Multi-Agent Architecture Council + Strategic Design Authority"
"mission-type": "Strategic Architecture Decisions with Design Guidance and ADR Generation"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "ARCHITECTURE DECISION RECORD + DESIGN OPTIONS + IMPLEMENTATION GUIDANCE + RISK ASSESSMENT + TRADE-OFF ANALYSIS"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "20-60 minutes"
"success-metrics": "Architecture decision made, ADR documented, implementation plan created, risks mitigated"
"quality-gates": "Architecture feasibility, scalability validation, security assessment, maintainability review"
"agent-fallbacks": "prismatic-guru, storage-architecture-expert, consolidation-architect"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-architectural-decisions-first"
"batch-processing": "false"
"parallel-execution": "true"
"model": "claude-sonnet-4-20250514"
---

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

**MANDATORY FIRST ACTION** (binding for `/architect`):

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


# 🏗️ /architect - Strategic Architecture Command

| Attribute | Value |
|-----------|-------|
| **Classification** | ARCHITECTURAL DECISION |
| **Operational Authority** | Multi-Agent Architecture Council |
| **Mission Type** | Strategic Architecture Decisions |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | ADR + DESIGN OPTIONS + IMPLEMENTATION GUIDANCE |

Strategic architecture decisions with comprehensive design analysis, option evaluation, and Architecture Decision Record (ADR) generation.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Architectural Challenge** | $1 (design problem or decision needed) |
| **Scope** | $2 (enterprise\|system\|component\|service) |
| **Agent Discovery** | AUTOMATIC (architecture + domain experts) |
| **Decision Process** | CONSENSUS-DRIVEN (multi-perspective analysis) |
| **Output Format** | ADR, design diagrams, implementation guide |

## Command Workflow

**Enhanced with Wave 3 Patterns** (Granular Commits, Frequent Checkpoints, Intelligence Verification)

```
USER INPUT: /architect "multi-tenant-isolation" "enterprise"
    ↓
PHASE 1: CHALLENGE ANALYSIS
    ├── Parse architectural challenge
    ├── Identify stakeholder concerns
    ├── Define success criteria
    ├── Assess constraints and requirements
    ├── [NEW] Intelligence Verification: Infrastructure health check
    ├── [NEW] Checkpoint: Validate challenge definition completeness
    ├── Scope the decision
    └── [NEW] Granular Commit: Challenge analysis complete
    ↓
PHASE 2: ARCHITECTURE COUNCIL ASSEMBLY
    ├── Discover architecture experts (BRAVO Squad - Intelligence)
    ├── Select domain specialists (ALPHA Squad - Critical decisions)
    ├── Include security advisors
    ├── Add performance experts
    ├── [NEW] Checkpoint: Validate council composition adequacy
    ├── Assemble decision council
    └── [NEW] Granular Commit: Council assembly complete
    ↓
PHASE 3: DESIGN SPACE EXPLORATION
    ├── Generate design alternatives
    ├── Research architectural patterns
    ├── Analyze trade-offs
    ├── [NEW] Infrastructure-First Assessment: ROI calculation for each option
    ├── Evaluate options against criteria
    ├── [NEW] Checkpoint: Validate design options feasibility
    ├── Document design rationale
    └── [NEW] Granular Commit: Design exploration complete
    ↓
PHASE 4: CONSENSUS BUILDING
    ├── Present options to council
    ├── Gather expert opinions
    ├── Identify concerns and risks
    ├── [NEW] DELTA-FORCE Risk Assessment: Critical failure scenarios
    ├── Build consensus on approach
    ├── [NEW] Checkpoint: Validate consensus alignment
    ├── Make final recommendation
    └── [NEW] Granular Commit: Consensus decision complete
    ↓
PHASE 5: DECISION DOCUMENTATION
    ├── Generate ADR document
    ├── Document decision rationale
    ├── Record alternatives considered
    ├── List consequences and risks
    ├── [NEW] Quality Integration: Cross-reference validation in ADR
    ├── [NEW] Checkpoint: Validate ADR completeness and accuracy
    ├── Create implementation guidance
    └── [NEW] Granular Commit: ADR documentation complete
    ↓
PHASE 6: DELIVERABLE GENERATION
    ├── Architecture diagrams
    ├── Implementation roadmap
    ├── Risk mitigation plan
    ├── Validation checklist
    ├── [NEW] Final Checkpoint: Complete deliverable validation
    │   ├── ADR quality check
    │   ├── Implementation guidance clarity
    │   └── Risk mitigation completeness
    └── Deliverable: Complete architecture package
```

## Agent Discovery Algorithm

**Architecture Council Selection**:

1. **Architecture Expertise** (45%):
   - Always include: prismatic-guru (strategic lead)
   - Storage decisions → storage-architecture-expert
   - System design → px-architecture-coordinator
   - Enterprise patterns → consolidation-architect

2. **Domain Matching** (35%):
   - "storage" → storage-core-architect, database-core-specialist
   - "web" → phoenix-liveview-specialist, frontend-dashboard-specialist
   - "security" → security specialists
   - "performance" → backend-performance-engineer

3. **Cross-Cutting Concerns** (20%):
   - Security assessment → security-specialist
   - Performance impact → performance experts
   - Operational concerns → devops-operations-engineer
   - Quality assurance → qa-review-specialist

## Architecture Decision Process

### 1. Problem Definition

**Stakeholder Analysis**:
```typescript
interface ArchitecturalChallenge {
  problem: string;
  stakeholders: {
    primary: string[];      // Direct users/implementers
    secondary: string[];    // Affected parties
    governance: string[];   // Decision authorities
  };
  constraints: {
    technical: string[];    // Technology limitations
    business: string[];     // Business requirements
    regulatory: string[];   // Compliance requirements
    timeline: string;       // Decision deadline
  };
  successCriteria: {
    functional: string[];   // What it must do
    quality: string[];      // How well it must do it
    business: string[];     // Business outcomes
  };
}
```

### 2. Design Space Exploration

**Pattern Research**:
```elixir
# Architecture pattern analysis
patterns = [
  # Multi-tenancy patterns
  %{
    name: "Schema-per-tenant",
    description: "Separate database schema for each tenant",
    pros: ["Strong isolation", "Easy backup/restore", "Tenant-specific customization"],
    cons: ["Complex migrations", "Resource overhead", "Connection management"],
    use_cases: ["High-value enterprise tenants", "Regulatory compliance"]
  },
  %{
    name: "Row-level security",
    description: "Single schema with tenant-based access control",
    pros: ["Simple migrations", "Resource efficiency", "Easy monitoring"],
    cons: ["Complex queries", "Risk of data leakage", "Limited customization"],
    use_cases: ["SaaS applications", "Similar tenant requirements"]
  }
]
```

### 3. Option Evaluation

**Decision Matrix**:
```
Criteria            | Weight | Schema-per-Tenant | Row-Level Security | Separate DBs
                   |        | Score | Weighted  | Score | Weighted   | Score | Weighted
Security           |   25%  |   9   |   2.25   |   6   |   1.50    |   10  |   2.50
Scalability        |   20%  |   7   |   1.40   |   9   |   1.80    |   8   |   1.60
Maintainability    |   20%  |   6   |   1.20   |   8   |   1.60    |   5   |   1.00
Performance        |   15%  |   8   |   1.20   |   7   |   1.05    |   9   |   1.35
Cost               |   10%  |   6   |   0.60   |   9   |   0.90    |   4   |   0.40
Compliance         |   10%  |   9   |   0.90   |   7   |   0.70    |   10  |   1.00
                   |        |       |  7.55    |       |  7.55     |       |  7.85
```

## Usage Examples

### Example 1: Multi-Tenant Data Isolation

```bash
/architect "multi-tenant-isolation" "enterprise"
```

**Challenge Analysis**:
- **Problem**: Need secure data isolation for enterprise SaaS
- **Stakeholders**: Enterprise customers, development team, security team
- **Constraints**: GDPR compliance, <100ms response time, existing PostgreSQL
- **Success Criteria**: Zero data leakage, tenant customization, cost-effective

**Architecture Council**:
- **Lead**: prismatic-guru (strategic decisions)
- **Specialists**: storage-architecture-expert, database-core-specialist
- **Security**: security-specialist
- **Performance**: backend-performance-engineer

**Design Options Generated**:

**Option 1: Schema-per-Tenant**
```elixir
defmodule PrismaticStorage.MultiTenant.SchemaPerTenant do
  @moduledoc """
  Each tenant gets dedicated PostgreSQL schema
  """

  def tenant_config(tenant_id) do
    %{
      database_url: base_database_url(),
      schema: "tenant_#{tenant_id}",
      pool_size: calculate_pool_size(tenant_id)
    }
  end

  def migrate_tenant(tenant_id) do
    Ecto.Migrator.run(
      get_repo(tenant_id),
      migrations_path(),
      :up,
      all: true,
      prefix: "tenant_#{tenant_id}"
    )
  end
end
```

**Pros**:
- Strong data isolation (schema-level)
- Easy tenant-specific customizations
- Simple backup/restore per tenant
- Excellent regulatory compliance

**Cons**:
- Complex migration management
- Higher resource overhead
- Connection pool management complexity

---

**Option 2: Row-Level Security (RLS)**
```elixir
defmodule PrismaticStorage.MultiTenant.RowLevelSecurity do
  @moduledoc """
  Single schema with PostgreSQL Row-Level Security
  """

  # PostgreSQL RLS policies
  def setup_tenant_policies do
    """
    -- Enable RLS on all tenant tables
    ALTER TABLE users ENABLE ROW LEVEL SECURITY;

    -- Create tenant isolation policy
    CREATE POLICY tenant_isolation ON users
      FOR ALL TO app_role
      USING (tenant_id = current_setting('app.current_tenant_id'));

    -- Create tenant context function
    CREATE OR REPLACE FUNCTION set_tenant_context(tenant_uuid)
    RETURNS void AS $$
    BEGIN
      PERFORM set_config('app.current_tenant_id', tenant_uuid, true);
    END;
    $$ LANGUAGE plpgsql;
    """
  end

  def with_tenant_context(tenant_id, fun) do
    Repo.transaction(fn ->
      Repo.query!("SELECT set_tenant_context($1)", [tenant_id])
      fun.()
    end)
  end
end
```

**Pros**:
- Single database to manage
- Efficient resource utilization
- Simple application code
- Built-in PostgreSQL feature

**Cons**:
- Risk of query bugs exposing data
- Limited customization per tenant
- Complex policy management

---

**Option 3: Database-per-Tenant**
```elixir
defmodule PrismaticStorage.MultiTenant.DatabasePerTenant do
  @moduledoc """
  Dedicated database for each tenant
  """

  def tenant_database_config(tenant_id) do
    %{
      database: "prismatic_tenant_#{tenant_id}",
      hostname: select_database_host(tenant_id),
      pool_size: 10,
      username: database_username(),
      password: database_password()
    }
  end

  def provision_tenant_database(tenant_id) do
    with :ok <- create_database(tenant_id),
         :ok <- run_migrations(tenant_id),
         :ok <- setup_monitoring(tenant_id) do
      {:ok, :provisioned}
    end
  end
end
```

**Pros**:
- Maximum isolation and security
- Independent scaling per tenant
- Tenant-specific optimizations
- Clear resource attribution

**Cons**:
- High operational complexity
- Expensive resource usage
- Complex monitoring and maintenance

---

**ADR Generated**:

```markdown
# ADR-001: Multi-Tenant Data Isolation Strategy

## Status
ACCEPTED

## Context
Prismatic Platform requires secure multi-tenant data isolation for enterprise SaaS offering. Must support 100+ enterprise tenants with strict data isolation, GDPR compliance, and <100ms response times.

## Decision
Implement **Schema-per-Tenant** approach with PostgreSQL schema isolation.

## Rationale
1. **Security**: Schema-level isolation provides strong data boundaries
2. **Compliance**: Meets GDPR data residency and isolation requirements
3. **Customization**: Enables tenant-specific schema modifications
4. **Risk**: Lower risk of accidental data exposure vs RLS

## Consequences

### Positive
- Strong data isolation guarantees
- Excellent regulatory compliance
- Tenant-specific customization possible
- Clear tenant data boundaries

### Negative
- Complex migration management across schemas
- Higher memory usage (multiple connection pools)
- More complex backup/restore procedures

### Mitigation
- Automated migration tooling across all tenant schemas
- Smart connection pool management with tenant routing
- Tenant-aware backup/restore procedures

## Implementation Plan
1. Create tenant schema management module
2. Implement tenant-aware connection routing
3. Build migration tooling for multi-schema deployment
4. Add monitoring for tenant-specific performance
5. Create tenant provisioning/deprovisioning workflows

## Alternatives Considered
- Row-Level Security: Rejected due to data exposure risk
- Database-per-Tenant: Rejected due to operational complexity

## Validation Criteria
- [ ] Zero cross-tenant data access
- [ ] <100ms query response times
- [ ] Successful regulatory audit
- [ ] Automated tenant provisioning
```

---

### Example 2: Storage Backend Selection

```bash
/architect "storage-backend-selection" "performance"
```

**Challenge**: Choose optimal storage backend for high-throughput OSINT data processing

**Architecture Council**:
- **Lead**: storage-architecture-expert
- **Database**: database-core-specialist
- **Performance**: backend-performance-engineer
- **OSINT**: analytics-intelligence-commander

**Design Options**:

**Option 1: PostgreSQL with Partitioning**
```elixir
defmodule PrismaticStorage.Backends.PartitionedPostgreSQL do
  # Time-based partitioning for OSINT data
  def create_monthly_partition(table, year, month) do
    partition_name = "#{table}_#{year}_#{month}"
    start_date = Date.new!(year, month, 1)
    end_date = Date.add(start_date, 31)

    """
    CREATE TABLE #{partition_name} PARTITION OF #{table}
    FOR VALUES FROM ('#{start_date}') TO ('#{end_date}');

    CREATE INDEX idx_#{partition_name}_timestamp
    ON #{partition_name} (timestamp);
    """
  end
end
```

**Option 2: ClickHouse for Analytics**
```elixir
defmodule PrismaticStorage.Backends.ClickHouse do
  # Columnar storage optimized for analytics
  def create_osint_table do
    """
    CREATE TABLE osint_data (
      timestamp DateTime,
      source_type LowCardinality(String),
      entity_id UUID,
      data String,
      metadata Map(String, String)
    ) ENGINE = MergeTree()
    ORDER BY (source_type, timestamp)
    PARTITION BY toYYYYMM(timestamp);
    """
  end
end
```

**Option 3: Hybrid Architecture**
```elixir
defmodule PrismaticStorage.Backends.Hybrid do
  # PostgreSQL for operational data, ClickHouse for analytics
  def route_storage(operation, data_type) do
    case {operation, data_type} do
      {:read, :analytics} -> :clickhouse
      {:write, :analytics} -> :both  # Write to both
      {:read, :operational} -> :postgresql
      {:write, :operational} -> :postgresql
    end
  end
end
```

**Decision**: Hybrid approach with PostgreSQL + ClickHouse

---

### Example 3: System Scalability Architecture

```bash
/architect "system-scalability" "future-proofing"
```

**Scalability Requirements**:
- Support 1M+ users
- Handle 10K concurrent requests
- Process 1TB+ data daily
- 99.9% uptime requirement

**Architecture Options**:

**Option 1: Horizontal Scaling with Load Balancing**
```elixir
defmodule PrismaticScaling.Horizontal do
  # Multiple app instances behind load balancer
  def scaling_strategy do
    %{
      app_instances: %{
        min: 3,
        max: 20,
        auto_scale_trigger: %{cpu: 70, memory: 80, response_time: 200}
      },
      load_balancer: %{
        algorithm: :least_connections,
        health_checks: %{interval: 30, timeout: 5},
        sticky_sessions: false
      },
      database: %{
        read_replicas: 3,
        connection_pool: %{size: 20, max_overflow: 10}
      }
    }
  end
end
```

**Option 2: Microservices Architecture**
```elixir
defmodule PrismaticScaling.Microservices do
  # Domain-driven microservices
  def service_boundaries do
    %{
      user_service: %{instances: 3, resources: %{cpu: 500, memory: 1024}},
      auth_service: %{instances: 2, resources: %{cpu: 250, memory: 512}},
      storage_service: %{instances: 5, resources: %{cpu: 1000, memory: 2048}},
      analytics_service: %{instances: 4, resources: %{cpu: 2000, memory: 4096}}
    }
  end
end
```

**Decision**: Start with horizontal scaling, evolve to selective microservices

---

## Quality Gates

```
GATE 1: ARCHITECTURE FEASIBILITY
├── Technical constraints validated
├── Resource requirements assessed
├── Implementation complexity evaluated
├── Timeline realistic
└── PASS/FAIL

GATE 2: SCALABILITY VALIDATION
├── Performance projections modeled
├── Bottlenecks identified and addressed
├── Scaling strategies defined
├── Capacity planning complete
└── PASS/FAIL

GATE 3: SECURITY ASSESSMENT
├── Security implications analyzed
├── Threat model updated
├── Security controls identified
├── Compliance requirements met
└── PASS/FAIL

GATE 4: MAINTAINABILITY REVIEW
├── Operational complexity assessed
├── Monitoring and observability planned
├── Documentation requirements defined
├── Team skills alignment verified
└── PASS/FAIL
```

## Deliverable Structure

```
architecture-decision-[challenge]-[timestamp]/
├── ADR-[number]-[title].md
├── architecture-diagrams/
│   ├── current-state.svg
│   ├── proposed-architecture.svg
│   ├── component-diagram.svg
│   └── deployment-diagram.svg
├── decision-analysis/
│   ├── options-comparison.md
│   ├── trade-offs-analysis.md
│   ├── risk-assessment.md
│   └── cost-benefit-analysis.md
├── implementation-guidance/
│   ├── implementation-roadmap.md
│   ├── migration-plan.md
│   ├── validation-checklist.md
│   └── rollback-strategy.md
└── ARCHITECTURE-DECISION-SUMMARY.md
```

## ADR Template

```markdown
# ADR-{number}: {Decision Title}

## Status
[PROPOSED | ACCEPTED | DEPRECATED | SUPERSEDED]

## Context
{Describe the architectural challenge and why a decision is needed}

## Decision
{State the architecture decision clearly}

## Rationale
{Explain why this decision was made}
1. {Reason 1}
2. {Reason 2}
3. {Reason 3}

## Consequences

### Positive
- {Positive consequence 1}
- {Positive consequence 2}

### Negative
- {Negative consequence 1}
- {Negative consequence 2}

### Mitigation
- {Mitigation strategy 1}
- {Mitigation strategy 2}

## Implementation Plan
1. {Implementation step 1}
2. {Implementation step 2}
3. {Implementation step 3}

## Alternatives Considered
- {Alternative 1}: {Why rejected}
- {Alternative 2}: {Why rejected}

## Validation Criteria
- [ ] {Success criterion 1}
- [ ] {Success criterion 2}
- [ ] {Success criterion 3}

## References
- {Reference 1}
- {Reference 2}
```

## Architecture Patterns Library

### Common Patterns Supported

1. **Multi-Tenancy Patterns**:
   - Schema-per-tenant
   - Database-per-tenant
   - Row-level security
   - Application-level isolation

2. **Scalability Patterns**:
   - Horizontal scaling
   - Vertical scaling
   - Microservices decomposition
   - Event-driven architecture

3. **Integration Patterns**:
   - API Gateway
   - Service mesh
   - Event sourcing
   - CQRS (Command Query Responsibility Segregation)

4. **Data Patterns**:
   - Database sharding
   - Read replicas
   - Caching strategies
   - Data lake architecture

## Performance Metrics

- **Challenge Analysis**: 2-5 minutes
- **Agent Discovery**: <500ms
- **Design Space Exploration**: 5-15 minutes
- **Consensus Building**: 10-30 minutes
- **ADR Generation**: 2-5 minutes
- **Total**: 20-60 minutes

## Related Commands

- `/architect` → `/analyze` (understand current architecture)
- `/architect` → `/migrate` (implement architecture changes)
- `/architect` → `/review` (validate architecture implementation)
- `/architect` → `/optimize` (performance optimization)

## Configuration

```bash
/architect "challenge" "scope" --council-size=5 --analysis-depth=deep --include-costs
```

**Flags**:
- `--council-size=[3-8]` - Number of experts in architecture council
- `--analysis-depth=[quick|standard|deep]` - Analysis thoroughness
- `--include-costs` - Include cost analysis
- `--compliance=[gdpr|hipaa|sox]` - Include compliance considerations

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
