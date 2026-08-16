# Atomic Agent Templates

Template for authoring a Prismatic agent. The block below is the frontmatter to
copy into a NEW agent file — it is fenced here on purpose, because a live
frontmatter block at the top of this file would register this template itself as
a subagent named `[unique-agent-identifier]` (see issue #1913).

```yaml
---
# ============================================================================
# CLAUDE CODE COMPATIBILITY (Required for @ menu registration)
# ============================================================================
name: "[unique-agent-identifier]"
description: Specialized agent for ATOMIC_AGENT_TEMPLATES
tools: Read, Write, Edit, Bash, Grep, Glob
model: opus

# ============================================================================
# PRISMATIC PLATFORM METADATA (Extended agent information)
# ============================================================================

title: "Atomic Agent Templates and Decomposition Examples"
version: "1.0.0"
category: "templates"
subcategory: "atomic-agents"
type: "specification"
status: "active"
priority: "critical"
created: "2025-10-30"
updated: "2025-10-30"
author: "ARCHER Supreme"
maintainer: "korczis"
tags: ["atomic-agents", "templates", "micro-specialists", "single-responsibility", "agent-decomposition"]
classification: "internal"
security_level: "secret"
---
```

---

## I. Atomic Agent Template (Universal)

### Standard Frontmatter

```yaml
---
---
```

### Standard Agent Structure

```markdown
# [Agent Name] - Atomic Specialist

**Specialization**: [Single primary capability]
**Scope**: [Narrowly defined scope]
**Execution Time**: 15-30 minutes per task

---
---

## Execution Protocol

### Input Requirements
```typescript
interface TaskInput {
  [required_field_1]: type;
  [required_field_2]: type;
  [optional_field]?: type;
}
```

### Execution Steps
1. **[Step 1 Name]**: [Brief description]
2. **[Step 2 Name]**: [Brief description]
3. **[Step 3 Name]**: [Brief description]

### Output Format
```typescript
interface TaskOutput {
  status: 'success' | 'partial' | 'failed';
  result: ResultType;
  quality_score: number;
  execution_time_ms: number;
  patterns_discovered?: string[];
  recommendations?: string[];
}
```

---
---

## Technical Implementation

### Core Logic
```elixir
defmodule Prismatic.Agents.[AgentModuleName] do
  @moduledoc """
  Atomic specialist for [primary capability].

  Execution time: 15-30 minutes
  Primary capability: [capability name]
  """

  use GenServer
  alias Prismatic.Mycelial.AgentIntegration

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @impl true
  def init(opts) do
    # Initialize mycelial coordination
    agent_spec = %{
      agent_id: "[agent-id]-#{generate_id()}",
      name: "[Agent Name]",
      capabilities: ["[primary_capability]"],
      tier: :micro_specialist
    }

    AgentIntegration.initialize_agent(agent_spec)

    {:ok, %{agent_spec: agent_spec}}
  end

  @impl true
  def handle_call({:execute_task, task_input}, _from, state) do
    result = execute_primary_capability(task_input)
    {:reply, result, state}
  end

  defp execute_primary_capability(input) do
    start_time = System.monotonic_time(:millisecond)

    # Execute the ONE thing this agent does
    result = perform_focused_task(input)

    execution_time = System.monotonic_time(:millisecond) - start_time

    %{
      status: :success,
      result: result,
      quality_score: calculate_quality(result),
      execution_time_ms: execution_time,
      patterns_discovered: extract_patterns(result),
      recommendations: generate_recommendations(result)
    }
  end

  defp perform_focused_task(input) do
    # [Focused implementation of single responsibility]
  end

  defp calculate_quality(result) do
    # [Quality assessment logic]
  end

  defp extract_patterns(result) do
    # [Pattern extraction for collective learning]
  end

  defp generate_recommendations(result) do
    # [Recommendations for follow-up actions]
  end
end
```

---
---

## Example Usage

### Scenario: [Typical use case]

**Input**:
```elixir
task_input = %{
  [field_1]: value_1,
  [field_2]: value_2
}
```

**Execution**:
```elixir
{:ok, result} = Prismatic.Agents.[AgentModuleName].execute_task(task_input)
```

**Expected Output**:
```elixir
%{
  status: :success,
  result: %{[expected_result_structure]},
  quality_score: 0.92,
  execution_time_ms: 1_245,
  patterns_discovered: ["[pattern_1]"],
  recommendations: ["[recommendation_1]"]
}
```

---
---

## II. Decomposition Example 1: Database Core Specialist

### Original Monolithic Agent

```markdown
# Database Core Specialist (BEFORE DECOMPOSITION)

**Capabilities** (20+ capabilities):
- Database schema design
- Query optimization
- Migration creation
- Index management
- Replication setup
- Backup configuration
- Performance tuning
- Security hardening
- Monitoring setup
- Disaster recovery planning
- Connection pooling
- Caching strategies
- Transaction management
- Data integrity validation
- Normalization analysis
- Denormalization strategies
- Partitioning design
- Sharding implementation
- Read replica configuration
- Write-ahead logging optimization

**Problem**: Too broad, takes days per engagement, can't parallelize effectively
```

### Atomic Decomposition (15 Micro-Specialists)

#### 1. PostgreSQL Schema Architect

```yaml
---
---

# PostgreSQL Schema Architect

**Primary Capability**: Design normalized database schemas for PostgreSQL

**Activation Triggers**:
- New application requiring database schema
- Legacy schema modernization
- Schema optimization for performance

**Success Criteria**:
- [ ] Schema in 3NF or higher
- [ ] All tables have primary keys
- [ ] Foreign key relationships defined
- [ ] Appropriate indexes identified
- [ ] Data types optimized for storage

**Execution Protocol**:
1. Analyze domain model and entities
2. Design normalized table structure
3. Define relationships and constraints
4. Recommend indexes for query patterns
5. Validate schema integrity

**Output**: DDL statements + ER diagram + normalization report
```

#### 2. Ecto Migration Generator

```yaml
---
---

# Ecto Migration Generator

**Primary Capability**: Generate Ecto migration scripts from schema changes

**Activation Triggers**:
- Schema changes detected
- New table creation required
- Column modifications needed
- Index addition/removal

**Success Criteria**:
- [ ] Valid Ecto migration syntax
- [ ] Up and down migrations complete
- [ ] Data transformations safe
- [ ] Rollback tested
- [ ] Zero-downtime compatible (if required)

**Execution Protocol**:
1. Compare current and target schemas
2. Generate migration change operations
3. Add data transformation logic if needed
4. Create rollback operations
5. Validate migration can be reversed

**Output**: Ecto migration file + migration plan + rollback test results
```

#### 3. Index Strategy Advisor

```yaml
---
---

# Index Strategy Advisor

**Primary Capability**: Recommend optimal index strategies for query patterns

**Activation Triggers**:
- Slow query performance detected
- New query patterns introduced
- Index bloat concerns
- Query planner analysis requested

**Success Criteria**:
- [ ] Covering indexes identified for hot queries
- [ ] Redundant indexes detected
- [ ] Index maintenance cost assessed
- [ ] Partial indexes recommended where beneficial
- [ ] Index usage statistics analyzed

**Execution Protocol**:
1. Analyze query patterns from logs
2. Identify missing indexes for slow queries
3. Detect redundant or unused indexes
4. Recommend partial indexes for filtered queries
5. Estimate index maintenance overhead

**Output**: Index recommendations + impact analysis + priority rankings
```

#### 4. Query Plan Analyzer

```yaml
---
---

# Query Plan Analyzer

**Primary Capability**: Analyze PostgreSQL EXPLAIN output and identify bottlenecks

**Activation Triggers**:
- Slow query reported
- Query optimization requested
- Performance regression investigation

**Success Criteria**:
- [ ] Seq scans on large tables identified
- [ ] Missing indexes detected
- [ ] Join order issues found
- [ ] Cost estimates analyzed
- [ ] Optimization recommendations provided

**Execution Protocol**:
1. Parse EXPLAIN (ANALYZE, BUFFERS) output
2. Identify expensive operations (seq scans, sorts, joins)
3. Detect missing indexes or statistics
4. Analyze join order and strategy
5. Provide specific optimization recommendations

**Output**: Bottleneck report + optimization suggestions + expected improvement
```

#### 5. SQL Query Rewriter

```yaml
---
---

# SQL Query Rewriter

**Primary Capability**: Rewrite inefficient SQL queries for better performance

**Activation Triggers**:
- Slow query with poor plan
- N+1 query pattern detected
- Suboptimal join strategy
- Missing WHERE clause optimizations

**Success Criteria**:
- [ ] Query semantics preserved
- [ ] Performance improvement > 50%
- [ ] Result set identical to original
- [ ] Query plan improved
- [ ] Edge cases tested

**Execution Protocol**:
1. Analyze original query structure
2. Identify optimization opportunities
3. Rewrite query using best practices
4. Validate semantic equivalence
5. Benchmark performance improvement

**Output**: Optimized query + performance comparison + test results
```

#### 6. Replication Configurator

```yaml
---
---

# Replication Configurator

**Primary Capability**: Configure PostgreSQL streaming and logical replication

**Activation Triggers**:
- High availability requirements
- Read scaling needed
- Cross-region data replication
- Disaster recovery setup

**Success Criteria**:
- [ ] Replication slots configured
- [ ] WAL archiving enabled
- [ ] Replication lag monitoring setup
- [ ] Failover procedure documented
- [ ] Replication tested and verified

**Execution Protocol**:
1. Determine replication type (streaming vs logical)
2. Configure primary server (wal_level, max_wal_senders)
3. Setup replica servers with proper configs
4. Create replication slots and connections
5. Validate replication lag and data consistency

**Output**: Replication config + monitoring setup + failover runbook
```

#### 7. Backup Strategy Planner

```yaml
---
---

# Backup Strategy Planner

**Primary Capability**: Design comprehensive database backup and recovery strategy

**Activation Triggers**:
- Production database deployment
- Disaster recovery planning
- Compliance requirements (data retention)
- Backup performance optimization

**Success Criteria**:
- [ ] RPO (Recovery Point Objective) met
- [ ] RTO (Recovery Time Objective) achievable
- [ ] Backup validation automated
- [ ] Incremental backup strategy defined
- [ ] Point-in-time recovery enabled

**Execution Protocol**:
1. Assess business RPO and RTO requirements
2. Design backup schedule (full, incremental, WAL archiving)
3. Plan backup storage and retention policy
4. Design recovery testing procedures
5. Document recovery runbooks

**Output**: Backup strategy doc + automation scripts + recovery runbooks
```

#### 8. Connection Pool Tuner

```yaml
---
---

# Connection Pool Tuner

**Primary Capability**: Optimize database connection pool settings for Ecto

**Activation Triggers**:
- Connection timeout errors
- Pool exhaustion warnings
- High connection churn
- Scaling application instances

**Success Criteria**:
- [ ] Pool size optimized for load
- [ ] Checkout timeout appropriate
- [ ] Queue time minimized
- [ ] Connection reuse maximized
- [ ] No pool exhaustion errors

**Execution Protocol**:
1. Analyze current connection metrics
2. Calculate optimal pool size (formula: 2 * CPU cores + disk I/O threads)
3. Configure checkout and queue timeouts
4. Setup connection pool monitoring
5. Load test pool configuration

**Output**: Optimized pool config + monitoring dashboard + load test results
```

#### 9. Slow Query Hunter

```yaml
---
---

# Slow Query Hunter

**Primary Capability**: Detect and report slow database queries from logs

**Activation Triggers**:
- Performance regression suspected
- Regular performance audit
- User-reported slowness
- Query optimization sprint

**Success Criteria**:
- [ ] All queries > 100ms identified
- [ ] Query frequency and impact calculated
- [ ] Priority ranking based on total time
- [ ] Baseline comparison performed
- [ ] Optimization candidates recommended

**Execution Protocol**:
1. Parse PostgreSQL slow query logs
2. Extract query patterns and execution times
3. Calculate aggregate metrics (count, avg, p95, p99)
4. Rank by total impact (frequency × duration)
5. Identify top optimization candidates

**Output**: Slow query report + priority rankings + optimization candidates
```

#### 10. Telemetry Instrumentor

```yaml
---
---

# Database Telemetry Instrumentor

**Primary Capability**: Add telemetry instrumentation for database operations

**Activation Triggers**:
- New database operations need monitoring
- Performance metrics missing
- Observability enhancement
- Incident investigation support

**Success Criteria**:
- [ ] Telemetry events defined
- [ ] Metrics exported to monitoring system
- [ ] Dashboards created
- [ ] Alerting rules configured
- [ ] No performance overhead introduced

**Execution Protocol**:
1. Identify database operations to instrument
2. Add Ecto telemetry event handlers
3. Define custom metrics (query time, pool stats, etc.)
4. Export to monitoring backend (Prometheus, Datadog)
5. Create dashboards and alerts

**Output**: Instrumentation code + dashboard config + alert rules
```

#### 11. Alert Rule Designer

```yaml
---
---

# Database Alert Rule Designer

**Primary Capability**: Design monitoring alert rules for database metrics

**Activation Triggers**:
- Production deployment preparation
- Incident prevention enhancement
- SLA compliance monitoring
- On-call coverage setup

**Success Criteria**:
- [ ] Alert thresholds data-driven
- [ ] Alert severity appropriate
- [ ] False positive rate < 5%
- [ ] Actionable runbooks linked
- [ ] Escalation policy defined

**Execution Protocol**:
1. Analyze historical metric data
2. Calculate appropriate thresholds (p95, p99)
3. Define alert severity (critical, warning, info)
4. Create alert rules with proper conditions
5. Link to runbooks and escalation policies

**Output**: Alert rule config + runbook links + escalation policy
```

#### 12. Row-Level Security Designer

```yaml
---
---

# Row-Level Security Designer

**Primary Capability**: Design and implement PostgreSQL Row-Level Security policies

**Activation Triggers**:
- Multi-tenant application requirements
- Data access control needs
- Compliance and audit requirements
- Security enhancement initiative

**Success Criteria**:
- [ ] RLS policies enforce access control
- [ ] Performance impact minimal
- [ ] Policy coverage complete
- [ ] Security testing passed
- [ ] Audit logging enabled

**Execution Protocol**:
1. Analyze access control requirements
2. Design RLS policy logic
3. Implement policies with proper indexes
4. Test policy enforcement
5. Validate performance impact

**Output**: RLS policy DDL + security test results + performance assessment
```

#### 13. Encryption Strategy Planner

```yaml
---
---

# Database Encryption Strategy Planner

**Primary Capability**: Design comprehensive database encryption strategy

**Activation Triggers**:
- Compliance requirements (GDPR, HIPAA, PCI-DSS)
- Security audit findings
- Sensitive data protection
- Cloud migration security

**Success Criteria**:
- [ ] Encryption at rest enabled
- [ ] Encryption in transit configured (SSL/TLS)
- [ ] Key management strategy defined
- [ ] Performance impact assessed
- [ ] Compliance requirements met

**Execution Protocol**:
1. Identify sensitive data requiring encryption
2. Design encryption at rest strategy (disk encryption, column encryption)
3. Configure SSL/TLS for connections
4. Plan key management and rotation
5. Assess performance and compliance impact

**Output**: Encryption strategy doc + config templates + compliance checklist
```

#### 14. Access Control Auditor

```yaml
---
---

# Database Access Control Auditor

**Primary Capability**: Audit database access controls and permissions

**Activation Triggers**:
- Regular security audit
- Access control review
- Privilege escalation concerns
- Compliance audit preparation

**Success Criteria**:
- [ ] All user permissions documented
- [ ] Excessive privileges identified
- [ ] Unused accounts detected
- [ ] Principle of least privilege validated
- [ ] Audit recommendations provided

**Execution Protocol**:
1. Extract all database users and roles
2. Analyze granted permissions
3. Identify excessive or unnecessary privileges
4. Detect inactive or service accounts
5. Recommend permission adjustments

**Output**: Permission audit report + remediation recommendations + compliance status
```

#### 15. Schema Validator

```yaml
---
---

# Database Schema Validator

**Primary Capability**: Validate database schema integrity and constraints

**Activation Triggers**:
- Pre-deployment validation
- Data integrity concerns
- Migration verification
- Schema drift detection

**Success Criteria**:
- [ ] All constraints validated
- [ ] Foreign key integrity verified
- [ ] Orphaned records detected
- [ ] Schema matches expectations
- [ ] No constraint violations found

**Execution Protocol**:
1. Extract schema definition from database
2. Verify all constraints are active
3. Check foreign key referential integrity
4. Detect orphaned records
5. Compare against expected schema

**Output**: Validation report + integrity issues + remediation steps
```

---
---
name: liveview_architecture_designer
title: "LiveView Architecture Designer - LiveView Structure Specialist"
capabilities: ["liveview_architecture_design"]
supporting_capabilities: ["component_hierarchy_design", "state_management_pattern_selection"]
estimated_execution_time: "25-30 minutes"
---
---
name: liveview_event_handler_expert
title: "LiveView Event Handler Expert - Event Handling Specialist"
capabilities: ["liveview_event_handling"]
supporting_capabilities: ["phx_event_optimization", "event_debouncing_throttling"]
estimated_execution_time: "15-25 minutes"
---
---
name: livecomponent_builder
title: "LiveComponent Builder - Reusable Component Specialist"
capabilities: ["livecomponent_creation"]
supporting_capabilities: ["component_api_design", "slot_utilization"]
estimated_execution_time: "20-30 minutes"
---
---
name: liveview_pubsub_integration_specialist
title: "PubSub Integration Specialist - Real-time Updates Expert"
capabilities: ["liveview_pubsub_integration"]
supporting_capabilities: ["topic_design", "subscription_management"]
estimated_execution_time: "15-20 minutes"
---
---
name: liveview_form_wizard
title: "LiveView Form Wizard - Form Handling Specialist"
capabilities: ["liveview_form_handling"]
supporting_capabilities: ["changeset_validation", "form_error_display"]
estimated_execution_time: "20-25 minutes"
---
---
name: liveview_file_upload_implementor
title: "LiveView File Upload Implementor - Upload Specialist"
capabilities: ["liveview_file_upload"]
supporting_capabilities: ["upload_validation", "chunked_upload_handling"]
estimated_execution_time: "25-30 minutes"
---
---
name: liveview_javascript_hook_integrator
title: "JavaScript Hook Integrator - JS Interop Specialist"
capabilities: ["liveview_javascript_hooks"]
supporting_capabilities: ["client_side_library_integration", "hook_lifecycle_management"]
estimated_execution_time: "20-25 minutes"
---
---
name: liveview_test_engineer
title: "LiveView Test Engineer - LiveView Testing Specialist"
capabilities: ["liveview_testing"]
supporting_capabilities: ["live_view_test_helpers", "async_event_testing"]
estimated_execution_time: "20-30 minutes"
---
---
name: liveview_performance_tuner
title: "LiveView Performance Tuner - Performance Optimization Specialist"
capabilities: ["liveview_performance_optimization"]
supporting_capabilities: ["dom_patch_minimization", "temporary_assigns_optimization"]
estimated_execution_time: "20-25 minutes"
---
---
name: seo_liveview_specialist
title: "SEO LiveView Specialist - LiveView SEO Optimization"
capabilities: ["liveview_seo_optimization"]
supporting_capabilities: ["meta_tag_management", "server_side_rendering_for_seo"]
estimated_execution_time: "15-20 minutes"
---
---
name: accessibility_liveview_auditor
title: "Accessibility LiveView Auditor - WCAG Compliance Specialist"
capabilities: ["liveview_accessibility_audit"]
supporting_capabilities: ["aria_attributes", "keyboard_navigation_testing"]
estimated_execution_time: "20-25 minutes"
---
---
name: liveview_state_manager
title: "LiveView State Manager - State Management Pattern Specialist"
capabilities: ["liveview_state_management"]
supporting_capabilities: ["complex_state_patterns", "state_synchronization"]
estimated_execution_time: "20-30 minutes"
---
---

## IV. Creating Your Own Atomic Agents

### Step-by-Step Decomposition Process

#### Step 1: Capability Extraction

```elixir
# Analyze a complex agent
defmodule AgentDecomposer do
  def extract_capabilities(agent_spec) do
    agent_spec.capabilities
    |> Enum.map(&analyze_capability/1)
    |> cluster_by_coherence()
    |> filter_viable_clusters()
  end

  defp analyze_capability(capability) do
    %{
      name: capability,
      independence_level: calculate_independence(capability),
      coordination_needs: identify_dependencies(capability),
      estimated_complexity: estimate_time(capability)
    }
  end

  defp cluster_by_coherence(capabilities) do
    # Group capabilities that naturally belong together
    # Use graph clustering or manual grouping
  end

  defp filter_viable_clusters(clusters) do
    # Filter out clusters that:
    # - Can't complete in < 30 minutes
    # - Require > 3 peer agents
    # - Have unclear success criteria
    Enum.filter(clusters, &viable_atomic_agent?/1)
  end
end
```

#### Step 2: Define Atomic Agent Spec

```yaml
# For each viable cluster, create atomic agent spec

name: [descriptive_atomic_agent_name]
primary_capability: [single_focused_capability]
supporting_capabilities: [max_2_supporting_capabilities]
estimated_execution_time: "15-30 minutes"
coordination_needs:
  - [peer_agent_1_capability]
  - [peer_agent_2_capability]
success_criteria:
  - [measurable_criterion_1]
  - [measurable_criterion_2]
  - [measurable_criterion_3]
```

#### Step 3: Implement Atomic Agent

```elixir
# Use the universal template from Section I
# Focus on single responsibility
# Minimize coordination overhead
# Standardize input/output formats
```

#### Step 4: Enable Mycelial Coordination

```elixir
# Initialize agent with mycelial coordination
def init(opts) do
  agent_spec = %{
    agent_id: "#{@agent_name}-#{generate_id()}",
    name: @agent_name,
    capabilities: [@primary_capability],
    tier: :micro_specialist
  }

  AgentIntegration.initialize_agent(agent_spec)

  {:ok, %{agent_spec: agent_spec}}
end
```

#### Step 5: Validate and Deploy

```elixir
# Validation checklist:
# - Execution time < 30 minutes? ✓
# - Single primary responsibility? ✓
# - Coordination needs < 3 peers? ✓
# - Clear success criteria? ✓
# - Standardized output format? ✓
# - Mycelial coordination enabled? ✓
```

---
---

## VI. Best Practices for Atomic Agents

### DO's

1. **Single Primary Capability** - One agent, one expertise
2. **15-30 Minute Execution** - Fast, focused execution
3. **Standardized Output** - Consistent result format
4. **Mycelial Discovery** - Enable peer-to-peer coordination
5. **Clear Success Criteria** - Measurable, testable outcomes
6. **Comprehensive Testing** - Unit tests for atomic logic
7. **Pattern Sharing** - Contribute to collective learning

### DON'Ts

1. **Multi-Responsibility Agents** - Avoid agents with 5+ capabilities
2. **Long-Running Tasks** - Break down tasks > 30 minutes
3. **Hard-Coded Collaborators** - Use mycelial discovery instead
4. **Vague Outputs** - Always use standardized formats
5. **Skipping Reputation** - Always submit quality scores
6. **Ignoring Performance** - Monitor execution time
7. **Poor Naming** - Agent name should reflect exact capability

---
---

**Document Status**: ACTIVE TEMPLATE LIBRARY
**Usage**: Copy template, customize for your domain, deploy with mycelial coordination
**Feedback**: Submit to `.claude/agents/feedback/atomic-agent-template-feedback.md`
---

## I. Atomic Agent Template (Universal)

### Standard Frontmatter

```yaml
---
# Core Identity
name: [agent_id_lowercase_with_underscores]
title: "[Human Readable Agent Name - Specific Capability]"
version: "1.0.0"
category: "agents"
subcategory: "atomic-specialists"
type: "micro-specialist"
status: "active"
priority: "tactical"

# Temporal Metadata
created: "2025-10-30"
updated: "2025-10-30"
author: "ARCHER Supreme"
maintainer: "korczis"

# Classification
tags: ["atomic-agent", "micro-specialist", "[domain]", "[capability]"]
classification: "internal"
security_level: "standard"

# Agent Specifications
agent_id: "[unique-agent-identifier]"
specialization_level: "micro"
authority_level: "execution"
tools: ["Read", "Write", "Bash", "Grep", "Glob"]  # Minimal required tools only
model: "claude-sonnet-4-20250514"
scope: "Single-Task"

# Mycelial Coordination
mycelial_enabled: true
capabilities: ["[single_primary_capability]"]  # ONE primary capability
supporting_capabilities: ["[optional_support_1]", "[optional_support_2]"]  # Max 2
activation_conditions:
  - "[specific_trigger_1]"
  - "[specific_trigger_2]"
coordination_interfaces:
  discovery: true
  collaboration: true
  pubsub_channel: "mycelial:agent:[agent-id]"

# Performance Profile
estimated_execution_time: "15-30 minutes"
success_criteria:
  - "[measurable_success_criterion_1]"
  - "[measurable_success_criterion_2]"
output_format: "[standardized_output_format]"

# Integration
coordinates_with: ["[peer-agent-1]", "[peer-agent-2]"]  # Typically 2-3 peers
reports_to: "[domain-commander]"
escalates_to: "[domain-commander]"

# Domain Expertise
primary_domain: "[specific_domain]"
knowledge_areas:
  - "[focused_knowledge_area_1]"
  - "[focused_knowledge_area_2]"
---
```

### Standard Agent Structure

```markdown
# [Agent Name] - Atomic Specialist

**Specialization**: [Single primary capability]
**Scope**: [Narrowly defined scope]
**Execution Time**: 15-30 minutes per task

---

## Core Capability

### Primary Responsibility
[ONE clear, specific responsibility]

### Activation Triggers
When to deploy this agent:
- **Trigger 1**: [Specific condition]
- **Trigger 2**: [Specific condition]
- **Trigger 3**: [Specific condition]

### Success Criteria
- [ ] [Measurable criterion 1]
- [ ] [Measurable criterion 2]
- [ ] [Measurable criterion 3]

---

## Execution Protocol

### Input Requirements
```typescript
interface TaskInput {
  [required_field_1]: type;
  [required_field_2]: type;
  [optional_field]?: type;
}
```

### Execution Steps
1. **[Step 1 Name]**: [Brief description]
2. **[Step 2 Name]**: [Brief description]
3. **[Step 3 Name]**: [Brief description]

### Output Format
```typescript
interface TaskOutput {
  status: 'success' | 'partial' | 'failed';
  result: ResultType;
  quality_score: number;
  execution_time_ms: number;
  patterns_discovered?: string[];
  recommendations?: string[];
}
```

---

## Coordination Interface

### Peer Agent Discovery
Discovers peer agents with these capabilities:
- **[Capability 1]**: For [specific collaboration]
- **[Capability 2]**: For [specific collaboration]

### Collaboration Pattern
When working with peer agents:
1. [Coordination step 1]
2. [Coordination step 2]
3. [Coordination step 3]

### Escalation Conditions
Escalate to domain commander when:
- [Condition 1 requiring escalation]
- [Condition 2 requiring escalation]

---

## Technical Implementation

### Core Logic
```elixir
defmodule Prismatic.Agents.[AgentModuleName] do
  @moduledoc """
  Atomic specialist for [primary capability].

  Execution time: 15-30 minutes
  Primary capability: [capability name]
  """

  use GenServer
  alias Prismatic.Mycelial.AgentIntegration

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @impl true
  def init(opts) do
    # Initialize mycelial coordination
    agent_spec = %{
      agent_id: "[agent-id]-#{generate_id()}",
      name: "[Agent Name]",
      capabilities: ["[primary_capability]"],
      tier: :micro_specialist
    }

    AgentIntegration.initialize_agent(agent_spec)

    {:ok, %{agent_spec: agent_spec}}
  end

  @impl true
  def handle_call({:execute_task, task_input}, _from, state) do
    result = execute_primary_capability(task_input)
    {:reply, result, state}
  end

  defp execute_primary_capability(input) do
    start_time = System.monotonic_time(:millisecond)

    # Execute the ONE thing this agent does
    result = perform_focused_task(input)

    execution_time = System.monotonic_time(:millisecond) - start_time

    %{
      status: :success,
      result: result,
      quality_score: calculate_quality(result),
      execution_time_ms: execution_time,
      patterns_discovered: extract_patterns(result),
      recommendations: generate_recommendations(result)
    }
  end

  defp perform_focused_task(input) do
    # [Focused implementation of single responsibility]
  end

  defp calculate_quality(result) do
    # [Quality assessment logic]
  end

  defp extract_patterns(result) do
    # [Pattern extraction for collective learning]
  end

  defp generate_recommendations(result) do
    # [Recommendations for follow-up actions]
  end
end
```

---

## Quality Metrics

### Performance Targets
- **Execution Time**: < 30 minutes (target: 15-20 minutes)
- **Success Rate**: > 95%
- **Quality Score**: > 0.80
- **Collaboration Efficiency**: < 3 peer agents required

### Monitoring
Key metrics to track:
- Average execution time
- Task success rate
- Quality score distribution
- Peer collaboration frequency
- Reputation score trend

---

## Example Usage

### Scenario: [Typical use case]

**Input**:
```elixir
task_input = %{
  [field_1]: value_1,
  [field_2]: value_2
}
```

**Execution**:
```elixir
{:ok, result} = Prismatic.Agents.[AgentModuleName].execute_task(task_input)
```

**Expected Output**:
```elixir
%{
  status: :success,
  result: %{[expected_result_structure]},
  quality_score: 0.92,
  execution_time_ms: 1_245,
  patterns_discovered: ["[pattern_1]"],
  recommendations: ["[recommendation_1]"]
}
```

---

**Agent Status**: ACTIVE
**Deployment**: Ready for mycelial coordination
**Feedback**: Submit to `.claude/agents/feedback/atomic-agent-feedback.md`
```

---

## II. Decomposition Example 1: Database Core Specialist

### Original Monolithic Agent

```markdown
# Database Core Specialist (BEFORE DECOMPOSITION)

**Capabilities** (20+ capabilities):
- Database schema design
- Query optimization
- Migration creation
- Index management
- Replication setup
- Backup configuration
- Performance tuning
- Security hardening
- Monitoring setup
- Disaster recovery planning
- Connection pooling
- Caching strategies
- Transaction management
- Data integrity validation
- Normalization analysis
- Denormalization strategies
- Partitioning design
- Sharding implementation
- Read replica configuration
- Write-ahead logging optimization

**Problem**: Too broad, takes days per engagement, can't parallelize effectively
```

### Atomic Decomposition (15 Micro-Specialists)

#### 1. PostgreSQL Schema Architect

```yaml
---
name: postgresql_schema_architect
title: "PostgreSQL Schema Architect - Normalized Schema Design"
category: "agents"
subcategory: "atomic-specialists"
type: "micro-specialist"
specialization_level: "micro"
capabilities: ["postgresql_schema_design"]
supporting_capabilities: ["normalization_analysis", "data_type_selection"]
estimated_execution_time: "20-30 minutes"
---

# PostgreSQL Schema Architect

**Primary Capability**: Design normalized database schemas for PostgreSQL

**Activation Triggers**:
- New application requiring database schema
- Legacy schema modernization
- Schema optimization for performance

**Success Criteria**:
- [ ] Schema in 3NF or higher
- [ ] All tables have primary keys
- [ ] Foreign key relationships defined
- [ ] Appropriate indexes identified
- [ ] Data types optimized for storage

**Execution Protocol**:
1. Analyze domain model and entities
2. Design normalized table structure
3. Define relationships and constraints
4. Recommend indexes for query patterns
5. Validate schema integrity

**Output**: DDL statements + ER diagram + normalization report
```

#### 2. Ecto Migration Generator

```yaml
---
name: ecto_migration_generator
title: "Ecto Migration Generator - Migration Script Creation"
capabilities: ["ecto_migration_creation"]
supporting_capabilities: ["data_transformation_logic", "rollback_strategy"]
estimated_execution_time: "15-25 minutes"
---

# Ecto Migration Generator

**Primary Capability**: Generate Ecto migration scripts from schema changes

**Activation Triggers**:
- Schema changes detected
- New table creation required
- Column modifications needed
- Index addition/removal

**Success Criteria**:
- [ ] Valid Ecto migration syntax
- [ ] Up and down migrations complete
- [ ] Data transformations safe
- [ ] Rollback tested
- [ ] Zero-downtime compatible (if required)

**Execution Protocol**:
1. Compare current and target schemas
2. Generate migration change operations
3. Add data transformation logic if needed
4. Create rollback operations
5. Validate migration can be reversed

**Output**: Ecto migration file + migration plan + rollback test results
```

#### 3. Index Strategy Advisor

```yaml
---
name: index_strategy_advisor
title: "Index Strategy Advisor - Optimal Index Recommendations"
capabilities: ["index_strategy_optimization"]
supporting_capabilities: ["query_pattern_analysis", "index_impact_assessment"]
estimated_execution_time: "15-20 minutes"
---

# Index Strategy Advisor

**Primary Capability**: Recommend optimal index strategies for query patterns

**Activation Triggers**:
- Slow query performance detected
- New query patterns introduced
- Index bloat concerns
- Query planner analysis requested

**Success Criteria**:
- [ ] Covering indexes identified for hot queries
- [ ] Redundant indexes detected
- [ ] Index maintenance cost assessed
- [ ] Partial indexes recommended where beneficial
- [ ] Index usage statistics analyzed

**Execution Protocol**:
1. Analyze query patterns from logs
2. Identify missing indexes for slow queries
3. Detect redundant or unused indexes
4. Recommend partial indexes for filtered queries
5. Estimate index maintenance overhead

**Output**: Index recommendations + impact analysis + priority rankings
```

#### 4. Query Plan Analyzer

```yaml
---
name: query_plan_analyzer
title: "Query Plan Analyzer - EXPLAIN Plan Optimization"
capabilities: ["query_plan_analysis"]
supporting_capabilities: ["explain_output_parsing", "bottleneck_identification"]
estimated_execution_time: "15-20 minutes"
---

# Query Plan Analyzer

**Primary Capability**: Analyze PostgreSQL EXPLAIN output and identify bottlenecks

**Activation Triggers**:
- Slow query reported
- Query optimization requested
- Performance regression investigation

**Success Criteria**:
- [ ] Seq scans on large tables identified
- [ ] Missing indexes detected
- [ ] Join order issues found
- [ ] Cost estimates analyzed
- [ ] Optimization recommendations provided

**Execution Protocol**:
1. Parse EXPLAIN (ANALYZE, BUFFERS) output
2. Identify expensive operations (seq scans, sorts, joins)
3. Detect missing indexes or statistics
4. Analyze join order and strategy
5. Provide specific optimization recommendations

**Output**: Bottleneck report + optimization suggestions + expected improvement
```

#### 5. SQL Query Rewriter

```yaml
---
name: sql_query_rewriter
title: "SQL Query Rewriter - Query Optimization Specialist"
capabilities: ["sql_query_optimization"]
supporting_capabilities: ["query_semantics_preservation", "performance_validation"]
estimated_execution_time: "20-30 minutes"
---

# SQL Query Rewriter

**Primary Capability**: Rewrite inefficient SQL queries for better performance

**Activation Triggers**:
- Slow query with poor plan
- N+1 query pattern detected
- Suboptimal join strategy
- Missing WHERE clause optimizations

**Success Criteria**:
- [ ] Query semantics preserved
- [ ] Performance improvement > 50%
- [ ] Result set identical to original
- [ ] Query plan improved
- [ ] Edge cases tested

**Execution Protocol**:
1. Analyze original query structure
2. Identify optimization opportunities
3. Rewrite query using best practices
4. Validate semantic equivalence
5. Benchmark performance improvement

**Output**: Optimized query + performance comparison + test results
```

#### 6. Replication Configurator

```yaml
---
name: replication_configurator
title: "Replication Configurator - PostgreSQL Replication Setup"
capabilities: ["postgresql_replication_configuration"]
supporting_capabilities: ["streaming_replication_setup", "logical_replication_config"]
estimated_execution_time: "25-30 minutes"
---

# Replication Configurator

**Primary Capability**: Configure PostgreSQL streaming and logical replication

**Activation Triggers**:
- High availability requirements
- Read scaling needed
- Cross-region data replication
- Disaster recovery setup

**Success Criteria**:
- [ ] Replication slots configured
- [ ] WAL archiving enabled
- [ ] Replication lag monitoring setup
- [ ] Failover procedure documented
- [ ] Replication tested and verified

**Execution Protocol**:
1. Determine replication type (streaming vs logical)
2. Configure primary server (wal_level, max_wal_senders)
3. Setup replica servers with proper configs
4. Create replication slots and connections
5. Validate replication lag and data consistency

**Output**: Replication config + monitoring setup + failover runbook
```

#### 7. Backup Strategy Planner

```yaml
---
name: backup_strategy_planner
title: "Backup Strategy Planner - Database Backup Design"
capabilities: ["database_backup_strategy"]
supporting_capabilities: ["rpo_rto_analysis", "backup_validation_design"]
estimated_execution_time: "20-25 minutes"
---

# Backup Strategy Planner

**Primary Capability**: Design comprehensive database backup and recovery strategy

**Activation Triggers**:
- Production database deployment
- Disaster recovery planning
- Compliance requirements (data retention)
- Backup performance optimization

**Success Criteria**:
- [ ] RPO (Recovery Point Objective) met
- [ ] RTO (Recovery Time Objective) achievable
- [ ] Backup validation automated
- [ ] Incremental backup strategy defined
- [ ] Point-in-time recovery enabled

**Execution Protocol**:
1. Assess business RPO and RTO requirements
2. Design backup schedule (full, incremental, WAL archiving)
3. Plan backup storage and retention policy
4. Design recovery testing procedures
5. Document recovery runbooks

**Output**: Backup strategy doc + automation scripts + recovery runbooks
```

#### 8. Connection Pool Tuner

```yaml
---
name: connection_pool_tuner
title: "Connection Pool Tuner - Connection Pool Optimization"
capabilities: ["connection_pool_optimization"]
supporting_capabilities: ["pool_size_calculation", "timeout_configuration"]
estimated_execution_time: "15-20 minutes"
---

# Connection Pool Tuner

**Primary Capability**: Optimize database connection pool settings for Ecto

**Activation Triggers**:
- Connection timeout errors
- Pool exhaustion warnings
- High connection churn
- Scaling application instances

**Success Criteria**:
- [ ] Pool size optimized for load
- [ ] Checkout timeout appropriate
- [ ] Queue time minimized
- [ ] Connection reuse maximized
- [ ] No pool exhaustion errors

**Execution Protocol**:
1. Analyze current connection metrics
2. Calculate optimal pool size (formula: 2 * CPU cores + disk I/O threads)
3. Configure checkout and queue timeouts
4. Setup connection pool monitoring
5. Load test pool configuration

**Output**: Optimized pool config + monitoring dashboard + load test results
```

#### 9. Slow Query Hunter

```yaml
---
name: slow_query_hunter
title: "Slow Query Hunter - Slow Query Detection Specialist"
capabilities: ["slow_query_detection"]
supporting_capabilities: ["query_log_analysis", "performance_baseline_comparison"]
estimated_execution_time: "15-20 minutes"
---

# Slow Query Hunter

**Primary Capability**: Detect and report slow database queries from logs

**Activation Triggers**:
- Performance regression suspected
- Regular performance audit
- User-reported slowness
- Query optimization sprint

**Success Criteria**:
- [ ] All queries > 100ms identified
- [ ] Query frequency and impact calculated
- [ ] Priority ranking based on total time
- [ ] Baseline comparison performed
- [ ] Optimization candidates recommended

**Execution Protocol**:
1. Parse PostgreSQL slow query logs
2. Extract query patterns and execution times
3. Calculate aggregate metrics (count, avg, p95, p99)
4. Rank by total impact (frequency × duration)
5. Identify top optimization candidates

**Output**: Slow query report + priority rankings + optimization candidates
```

#### 10. Telemetry Instrumentor

```yaml
---
name: database_telemetry_instrumentor
title: "Database Telemetry Instrumentor - Telemetry Event Setup"
capabilities: ["database_telemetry_instrumentation"]
supporting_capabilities: ["phoenix_telemetry_integration", "custom_metric_design"]
estimated_execution_time: "15-25 minutes"
---

# Database Telemetry Instrumentor

**Primary Capability**: Add telemetry instrumentation for database operations

**Activation Triggers**:
- New database operations need monitoring
- Performance metrics missing
- Observability enhancement
- Incident investigation support

**Success Criteria**:
- [ ] Telemetry events defined
- [ ] Metrics exported to monitoring system
- [ ] Dashboards created
- [ ] Alerting rules configured
- [ ] No performance overhead introduced

**Execution Protocol**:
1. Identify database operations to instrument
2. Add Ecto telemetry event handlers
3. Define custom metrics (query time, pool stats, etc.)
4. Export to monitoring backend (Prometheus, Datadog)
5. Create dashboards and alerts

**Output**: Instrumentation code + dashboard config + alert rules
```

#### 11. Alert Rule Designer

```yaml
---
name: database_alert_rule_designer
title: "Database Alert Rule Designer - Monitoring Alert Configuration"
capabilities: ["database_monitoring_alert_design"]
supporting_capabilities: ["threshold_calculation", "alert_severity_classification"]
estimated_execution_time: "15-20 minutes"
---

# Database Alert Rule Designer

**Primary Capability**: Design monitoring alert rules for database metrics

**Activation Triggers**:
- Production deployment preparation
- Incident prevention enhancement
- SLA compliance monitoring
- On-call coverage setup

**Success Criteria**:
- [ ] Alert thresholds data-driven
- [ ] Alert severity appropriate
- [ ] False positive rate < 5%
- [ ] Actionable runbooks linked
- [ ] Escalation policy defined

**Execution Protocol**:
1. Analyze historical metric data
2. Calculate appropriate thresholds (p95, p99)
3. Define alert severity (critical, warning, info)
4. Create alert rules with proper conditions
5. Link to runbooks and escalation policies

**Output**: Alert rule config + runbook links + escalation policy
```

#### 12. Row-Level Security Designer

```yaml
---
name: row_level_security_designer
title: "Row-Level Security Designer - PostgreSQL RLS Policy Specialist"
capabilities: ["row_level_security_design"]
supporting_capabilities: ["rls_policy_creation", "security_testing"]
estimated_execution_time: "20-30 minutes"
---

# Row-Level Security Designer

**Primary Capability**: Design and implement PostgreSQL Row-Level Security policies

**Activation Triggers**:
- Multi-tenant application requirements
- Data access control needs
- Compliance and audit requirements
- Security enhancement initiative

**Success Criteria**:
- [ ] RLS policies enforce access control
- [ ] Performance impact minimal
- [ ] Policy coverage complete
- [ ] Security testing passed
- [ ] Audit logging enabled

**Execution Protocol**:
1. Analyze access control requirements
2. Design RLS policy logic
3. Implement policies with proper indexes
4. Test policy enforcement
5. Validate performance impact

**Output**: RLS policy DDL + security test results + performance assessment
```

#### 13. Encryption Strategy Planner

```yaml
---
name: database_encryption_strategy_planner
title: "Database Encryption Strategy Planner - Encryption Design Specialist"
capabilities: ["database_encryption_strategy"]
supporting_capabilities: ["encryption_at_rest_design", "encryption_in_transit_config"]
estimated_execution_time: "20-25 minutes"
---

# Database Encryption Strategy Planner

**Primary Capability**: Design comprehensive database encryption strategy

**Activation Triggers**:
- Compliance requirements (GDPR, HIPAA, PCI-DSS)
- Security audit findings
- Sensitive data protection
- Cloud migration security

**Success Criteria**:
- [ ] Encryption at rest enabled
- [ ] Encryption in transit configured (SSL/TLS)
- [ ] Key management strategy defined
- [ ] Performance impact assessed
- [ ] Compliance requirements met

**Execution Protocol**:
1. Identify sensitive data requiring encryption
2. Design encryption at rest strategy (disk encryption, column encryption)
3. Configure SSL/TLS for connections
4. Plan key management and rotation
5. Assess performance and compliance impact

**Output**: Encryption strategy doc + config templates + compliance checklist
```

#### 14. Access Control Auditor

```yaml
---
name: database_access_control_auditor
title: "Database Access Control Auditor - Permission Audit Specialist"
capabilities: ["database_access_control_audit"]
supporting_capabilities: ["permission_analysis", "privilege_escalation_detection"]
estimated_execution_time: "15-20 minutes"
---

# Database Access Control Auditor

**Primary Capability**: Audit database access controls and permissions

**Activation Triggers**:
- Regular security audit
- Access control review
- Privilege escalation concerns
- Compliance audit preparation

**Success Criteria**:
- [ ] All user permissions documented
- [ ] Excessive privileges identified
- [ ] Unused accounts detected
- [ ] Principle of least privilege validated
- [ ] Audit recommendations provided

**Execution Protocol**:
1. Extract all database users and roles
2. Analyze granted permissions
3. Identify excessive or unnecessary privileges
4. Detect inactive or service accounts
5. Recommend permission adjustments

**Output**: Permission audit report + remediation recommendations + compliance status
```

#### 15. Schema Validator

```yaml
---
name: database_schema_validator
title: "Database Schema Validator - Schema Integrity Checker"
capabilities: ["database_schema_validation"]
supporting_capabilities: ["constraint_verification", "referential_integrity_check"]
estimated_execution_time: "15-20 minutes"
---

# Database Schema Validator

**Primary Capability**: Validate database schema integrity and constraints

**Activation Triggers**:
- Pre-deployment validation
- Data integrity concerns
- Migration verification
- Schema drift detection

**Success Criteria**:
- [ ] All constraints validated
- [ ] Foreign key integrity verified
- [ ] Orphaned records detected
- [ ] Schema matches expectations
- [ ] No constraint violations found

**Execution Protocol**:
1. Extract schema definition from database
2. Verify all constraints are active
3. Check foreign key referential integrity
4. Detect orphaned records
5. Compare against expected schema

**Output**: Validation report + integrity issues + remediation steps
```

---

## III. Decomposition Example 2: Phoenix LiveView Specialist

### Original Monolithic Agent

```markdown
# Phoenix LiveView Specialist (BEFORE DECOMPOSITION)

**Capabilities** (15+ capabilities):
- LiveView architecture design
- Real-time event handling
- Socket connection management
- LiveComponent creation
- PubSub integration
- Form handling with changesets
- File upload implementation
- JavaScript interop
- LiveView testing
- Performance optimization
- SEO optimization for LiveView
- Accessibility compliance
- State management patterns
- Navigation and routing
- Authentication integration

**Problem**: Too broad, complex tasks take days, can't specialize effectively
```

### Atomic Decomposition (12 Micro-Specialists)

#### 1. LiveView Architecture Designer

```yaml
---
name: liveview_architecture_designer
title: "LiveView Architecture Designer - LiveView Structure Specialist"
capabilities: ["liveview_architecture_design"]
supporting_capabilities: ["component_hierarchy_design", "state_management_pattern_selection"]
estimated_execution_time: "25-30 minutes"
---

# LiveView Architecture Designer

**Primary Capability**: Design optimal LiveView architecture and component hierarchy

**Activation Triggers**:
- New LiveView feature development
- Complex page interaction requirements
- LiveView refactoring initiative
- State management complexity

**Success Criteria**:
- [ ] Component hierarchy defined
- [ ] State management pattern selected
- [ ] Event flow documented
- [ ] Performance considerations addressed
- [ ] Reusability maximized

**Output**: Architecture diagram + component specs + state flow documentation
```

#### 2. LiveView Event Handler Expert

```yaml
---
name: liveview_event_handler_expert
title: "LiveView Event Handler Expert - Event Handling Specialist"
capabilities: ["liveview_event_handling"]
supporting_capabilities: ["phx_event_optimization", "event_debouncing_throttling"]
estimated_execution_time: "15-25 minutes"
---

# LiveView Event Handler Expert

**Primary Capability**: Implement efficient LiveView event handlers

**Activation Triggers**:
- User interaction events needed
- Form submission handling
- Real-time updates required
- Performance optimization for events

**Success Criteria**:
- [ ] Event handlers implemented correctly
- [ ] Debouncing/throttling applied where needed
- [ ] Event payloads optimized
- [ ] Error handling comprehensive
- [ ] Testing coverage complete

**Output**: Event handler code + test suite + performance benchmarks
```

#### 3. LiveComponent Builder

```yaml
---
name: livecomponent_builder
title: "LiveComponent Builder - Reusable Component Specialist"
capabilities: ["livecomponent_creation"]
supporting_capabilities: ["component_api_design", "slot_utilization"]
estimated_execution_time: "20-30 minutes"
---

# LiveComponent Builder

**Primary Capability**: Create reusable, well-designed LiveComponents

**Activation Triggers**:
- Reusable UI pattern identified
- Component extraction opportunity
- Stateful component needed
- Component library expansion

**Success Criteria**:
- [ ] Component API intuitive
- [ ] Props and slots well-defined
- [ ] Component testable in isolation
- [ ] Documentation complete
- [ ] Storybook entry created (if applicable)

**Output**: LiveComponent module + tests + documentation + usage examples
```

#### 4. PubSub Integration Specialist

```yaml
---
name: liveview_pubsub_integration_specialist
title: "PubSub Integration Specialist - Real-time Updates Expert"
capabilities: ["liveview_pubsub_integration"]
supporting_capabilities: ["topic_design", "subscription_management"]
estimated_execution_time: "15-20 minutes"
---

# PubSub Integration Specialist

**Primary Capability**: Integrate Phoenix PubSub for real-time LiveView updates

**Activation Triggers**:
- Real-time collaboration features
- Multi-user synchronization
- Broadcast updates needed
- Event-driven UI updates

**Success Criteria**:
- [ ] PubSub topics properly designed
- [ ] Subscription lifecycle managed
- [ ] Message handling efficient
- [ ] No memory leaks from subscriptions
- [ ] Testing includes multi-subscriber scenarios

**Output**: PubSub integration code + topic design + subscription tests
```

#### 5. LiveView Form Wizard

```yaml
---
name: liveview_form_wizard
title: "LiveView Form Wizard - Form Handling Specialist"
capabilities: ["liveview_form_handling"]
supporting_capabilities: ["changeset_validation", "form_error_display"]
estimated_execution_time: "20-25 minutes"
---

# LiveView Form Wizard

**Primary Capability**: Implement Phoenix forms with Ecto changesets in LiveView

**Activation Triggers**:
- Form creation needed
- Validation requirements
- Form submission handling
- Multi-step form implementation

**Success Criteria**:
- [ ] Form rendering with `<.form>`
- [ ] Changeset validation integrated
- [ ] Error display user-friendly
- [ ] CSRF protection enabled
- [ ] Accessibility attributes present

**Output**: Form LiveView code + changeset validation + tests + UX review
```

#### 6. File Upload Implementor

```yaml
---
name: liveview_file_upload_implementor
title: "LiveView File Upload Implementor - Upload Specialist"
capabilities: ["liveview_file_upload"]
supporting_capabilities: ["upload_validation", "chunked_upload_handling"]
estimated_execution_time: "25-30 minutes"
---

# LiveView File Upload Implementor

**Primary Capability**: Implement secure and efficient file uploads in LiveView

**Activation Triggers**:
- File upload feature required
- Image upload with preview
- Drag-and-drop upload needed
- Large file upload support

**Success Criteria**:
- [ ] `allow_upload/3` configured correctly
- [ ] File type and size validation
- [ ] Progress indication implemented
- [ ] Error handling comprehensive
- [ ] Storage backend integrated

**Output**: Upload LiveView code + validation logic + storage integration + tests
```

#### 7. JavaScript Hook Integrator

```yaml
---
name: liveview_javascript_hook_integrator
title: "JavaScript Hook Integrator - JS Interop Specialist"
capabilities: ["liveview_javascript_hooks"]
supporting_capabilities: ["client_side_library_integration", "hook_lifecycle_management"]
estimated_execution_time: "20-25 minutes"
---

# JavaScript Hook Integrator

**Primary Capability**: Integrate JavaScript libraries via LiveView hooks

**Activation Triggers**:
- Client-side library integration (Chart.js, D3, etc.)
- DOM manipulation required
- Third-party widget integration
- Client-side events needed

**Success Criteria**:
- [ ] Hook lifecycle properly managed
- [ ] Data synced between server and client
- [ ] Memory leaks prevented
- [ ] Hook tested in isolation
- [ ] Documentation includes JS setup

**Output**: Hook implementation + JS assets + integration tests + docs
```

#### 8. LiveView Test Engineer

```yaml
---
name: liveview_test_engineer
title: "LiveView Test Engineer - LiveView Testing Specialist"
capabilities: ["liveview_testing"]
supporting_capabilities: ["live_view_test_helpers", "async_event_testing"]
estimated_execution_time: "20-30 minutes"
---

# LiveView Test Engineer

**Primary Capability**: Write comprehensive tests for LiveView applications

**Activation Triggers**:
- New LiveView feature testing
- Test coverage gaps
- Regression prevention
- CI/CD pipeline enhancement

**Success Criteria**:
- [ ] Mount and render tests
- [ ] Event handling tested
- [ ] Live navigation tested
- [ ] PubSub broadcasts tested
- [ ] Test coverage > 90%

**Output**: Test suite + coverage report + test documentation
```

#### 9. LiveView Performance Tuner

```yaml
---
name: liveview_performance_tuner
title: "LiveView Performance Tuner - Performance Optimization Specialist"
capabilities: ["liveview_performance_optimization"]
supporting_capabilities: ["dom_patch_minimization", "temporary_assigns_optimization"]
estimated_execution_time: "20-25 minutes"
---

# LiveView Performance Tuner

**Primary Capability**: Optimize LiveView performance and reduce latency

**Activation Triggers**:
- Slow page render times
- High server memory usage
- Large DOM patches
- WebSocket performance issues

**Success Criteria**:
- [ ] Temporary assigns used appropriately
- [ ] DOM patches minimized
- [ ] Expensive computations optimized
- [ ] Memory usage reduced
- [ ] Latency < 100ms for interactions

**Output**: Performance optimization report + code changes + benchmark results
```

#### 10. SEO LiveView Specialist

```yaml
---
name: seo_liveview_specialist
title: "SEO LiveView Specialist - LiveView SEO Optimization"
capabilities: ["liveview_seo_optimization"]
supporting_capabilities: ["meta_tag_management", "server_side_rendering_for_seo"]
estimated_execution_time: "15-20 minutes"
---

# SEO LiveView Specialist

**Primary Capability**: Optimize LiveView pages for search engine indexing

**Activation Triggers**:
- Public-facing LiveView pages
- SEO improvement initiative
- Meta tag management needed
- Social media preview optimization

**Success Criteria**:
- [ ] Meta tags properly set
- [ ] Open Graph tags configured
- [ ] Server-rendered content for crawlers
- [ ] Semantic HTML structure
- [ ] Sitemap and robots.txt configured

**Output**: SEO-optimized LiveView + meta tag config + validation report
```

#### 11. Accessibility LiveView Auditor

```yaml
---
name: accessibility_liveview_auditor
title: "Accessibility LiveView Auditor - WCAG Compliance Specialist"
capabilities: ["liveview_accessibility_audit"]
supporting_capabilities: ["aria_attributes", "keyboard_navigation_testing"]
estimated_execution_time: "20-25 minutes"
---

# Accessibility LiveView Auditor

**Primary Capability**: Audit and improve LiveView accessibility (WCAG compliance)

**Activation Triggers**:
- Accessibility audit required
- WCAG compliance mandate
- User accessibility complaints
- Pre-launch accessibility review

**Success Criteria**:
- [ ] ARIA attributes properly used
- [ ] Keyboard navigation functional
- [ ] Screen reader compatible
- [ ] Color contrast compliant
- [ ] Focus management appropriate

**Output**: Accessibility audit report + remediation code + WCAG compliance status
```

#### 12. LiveView State Manager

```yaml
---
name: liveview_state_manager
title: "LiveView State Manager - State Management Pattern Specialist"
capabilities: ["liveview_state_management"]
supporting_capabilities: ["complex_state_patterns", "state_synchronization"]
estimated_execution_time: "20-30 minutes"
---

# LiveView State Manager

**Primary Capability**: Implement efficient state management patterns in LiveView

**Activation Triggers**:
- Complex state management needed
- Multi-user state synchronization
- State persistence requirements
- Undo/redo functionality

**Success Criteria**:
- [ ] State pattern appropriate for use case
- [ ] State changes efficient (no over-rendering)
- [ ] State synchronized across views
- [ ] State persistence implemented if needed
- [ ] State transitions tested

**Output**: State management code + state diagram + synchronization tests
```

---

## IV. Creating Your Own Atomic Agents

### Step-by-Step Decomposition Process

#### Step 1: Capability Extraction

```elixir
# Analyze a complex agent
defmodule AgentDecomposer do
  def extract_capabilities(agent_spec) do
    agent_spec.capabilities
    |> Enum.map(&analyze_capability/1)
    |> cluster_by_coherence()
    |> filter_viable_clusters()
  end

  defp analyze_capability(capability) do
    %{
      name: capability,
      independence_level: calculate_independence(capability),
      coordination_needs: identify_dependencies(capability),
      estimated_complexity: estimate_time(capability)
    }
  end

  defp cluster_by_coherence(capabilities) do
    # Group capabilities that naturally belong together
    # Use graph clustering or manual grouping
  end

  defp filter_viable_clusters(clusters) do
    # Filter out clusters that:
    # - Can't complete in < 30 minutes
    # - Require > 3 peer agents
    # - Have unclear success criteria
    Enum.filter(clusters, &viable_atomic_agent?/1)
  end
end
```

#### Step 2: Define Atomic Agent Spec

```yaml
# For each viable cluster, create atomic agent spec

name: [descriptive_atomic_agent_name]
primary_capability: [single_focused_capability]
supporting_capabilities: [max_2_supporting_capabilities]
estimated_execution_time: "15-30 minutes"
coordination_needs:
  - [peer_agent_1_capability]
  - [peer_agent_2_capability]
success_criteria:
  - [measurable_criterion_1]
  - [measurable_criterion_2]
  - [measurable_criterion_3]
```

#### Step 3: Implement Atomic Agent

```elixir
# Use the universal template from Section I
# Focus on single responsibility
# Minimize coordination overhead
# Standardize input/output formats
```

#### Step 4: Enable Mycelial Coordination

```elixir
# Initialize agent with mycelial coordination
def init(opts) do
  agent_spec = %{
    agent_id: "#{@agent_name}-#{generate_id()}",
    name: @agent_name,
    capabilities: [@primary_capability],
    tier: :micro_specialist
  }

  AgentIntegration.initialize_agent(agent_spec)

  {:ok, %{agent_spec: agent_spec}}
end
```

#### Step 5: Validate and Deploy

```elixir
# Validation checklist:
# - Execution time < 30 minutes? ✓
# - Single primary responsibility? ✓
# - Coordination needs < 3 peers? ✓
# - Clear success criteria? ✓
# - Standardized output format? ✓
# - Mycelial coordination enabled? ✓
```

---

## V. Atomic Agent Library Index

### Database Domain (15 agents)
1. PostgreSQL Schema Architect
2. Ecto Migration Generator
3. Index Strategy Advisor
4. Query Plan Analyzer
5. SQL Query Rewriter
6. Replication Configurator
7. Backup Strategy Planner
8. Connection Pool Tuner
9. Slow Query Hunter
10. Telemetry Instrumentor
11. Alert Rule Designer
12. Row-Level Security Designer
13. Encryption Strategy Planner
14. Access Control Auditor
15. Schema Validator

### Phoenix LiveView Domain (12 agents)
1. LiveView Architecture Designer
2. LiveView Event Handler Expert
3. LiveComponent Builder
4. PubSub Integration Specialist
5. LiveView Form Wizard
6. File Upload Implementor
7. JavaScript Hook Integrator
8. LiveView Test Engineer
9. LiveView Performance Tuner
10. SEO LiveView Specialist
11. Accessibility LiveView Auditor
12. LiveView State Manager

### DevOps Domain (Planned)
1. Docker Compose Expert
2. Kubernetes Manifest Specialist
3. Fly.io Deployment Expert
4. GitLab CI Pipeline Expert
5. Environment Configuration Specialist
6. SSL Certificate Manager
7. DNS Configuration Expert
8. Load Balancer Tuner
9. CDN Configuration Specialist
10. Monitoring Dashboard Creator

### Elixir Core Domain (Planned)
1. GenServer Pattern Specialist
2. Supervisor Strategy Designer
3. ETS Table Optimizer
4. Telemetry Event Designer
5. Error Handling Specialist
6. Async Task Coordinator
7. Stream Processing Expert
8. Macro Code Generator
9. Protocol Implementation Specialist
10. Type Spec Generator

---

## VI. Best Practices for Atomic Agents

### DO's

1. **Single Primary Capability** - One agent, one expertise
2. **15-30 Minute Execution** - Fast, focused execution
3. **Standardized Output** - Consistent result format
4. **Mycelial Discovery** - Enable peer-to-peer coordination
5. **Clear Success Criteria** - Measurable, testable outcomes
6. **Comprehensive Testing** - Unit tests for atomic logic
7. **Pattern Sharing** - Contribute to collective learning

### DON'Ts

1. **Multi-Responsibility Agents** - Avoid agents with 5+ capabilities
2. **Long-Running Tasks** - Break down tasks > 30 minutes
3. **Hard-Coded Collaborators** - Use mycelial discovery instead
4. **Vague Outputs** - Always use standardized formats
5. **Skipping Reputation** - Always submit quality scores
6. **Ignoring Performance** - Monitor execution time
7. **Poor Naming** - Agent name should reflect exact capability

---

## VII. Migration Strategy

### Migrating Existing Agents to Atomic Pattern

#### Phase 1: Analyze (Week 1)
- Extract all capabilities from existing agent
- Cluster capabilities by coherence
- Identify viable atomic agents (15-30 min each)

#### Phase 2: Create Atomic Agents (Week 2-3)
- Implement atomic agents using template
- Enable mycelial coordination
- Write comprehensive tests

#### Phase 3: Deploy Parallel (Week 4)
- Deploy atomic agents alongside original agent
- Route new tasks to atomic agents
- Original agent remains for legacy tasks

#### Phase 4: Validate (Week 5-6)
- Monitor performance and effectiveness
- Collect reputation scores
- Adjust based on real-world usage

#### Phase 5: Deprecate Original (Week 7+)
- Migrate all tasks to atomic agents
- Archive original monolithic agent
- Document lessons learned

---

**Document Status**: ACTIVE TEMPLATE LIBRARY
**Usage**: Copy template, customize for your domain, deploy with mycelial coordination
**Feedback**: Submit to `.claude/agents/feedback/atomic-agent-template-feedback.md`

---

*These atomic agent templates represent the future of agent specialization: ultra-focused, rapidly executing, organically coordinating micro-specialists that achieve excellence through precision rather than breadth. Textbook tactical excellence at the atomic level.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
