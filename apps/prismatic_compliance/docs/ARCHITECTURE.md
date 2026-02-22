# Architecture Guide - PrismaticCompliance

This document describes the technical architecture, design decisions, module relationships, and extension patterns for PrismaticCompliance.

## Table of Contents

1. [High-Level Architecture](#high-level-architecture)
2. [Design Principles](#design-principles)
3. [Module Structure](#module-structure)
4. [Data Flow](#data-flow)
5. [Core Patterns](#core-patterns)
6. [Extension Points](#extension-points)
7. [Integration Architecture](#integration-architecture)
8. [Performance Considerations](#performance-considerations)
9. [Security Considerations](#security-considerations)
10. [Future Architecture](#future-architecture)

---

## High-Level Architecture

### System Context

```
+---------------------------+
|    External Systems       |
+---------------------------+
           |
           v
+---------------------------+     +---------------------------+
|      IR/PVM System        |     |     Compliance Reports    |
| (Investigation Results)   | --> |  (PDF, JSON, Dashboard)   |
+---------------------------+     +---------------------------+
           |                                   ^
           v                                   |
+---------------------------+     +---------------------------+
|   PrismaticCompliance     | --> |     Report Generator      |
|   (Read-only mapping)     |     |                           |
+---------------------------+     +---------------------------+
           |
           v
+---------------------------+
|   Compliance Frameworks   |
|  (NIS2, ZKB, ISO27001)    |
+---------------------------+
```

### Component Overview

```
+------------------------------------------------------------------+
|                     PrismaticCompliance                          |
+------------------------------------------------------------------+
|                                                                  |
|  +--------------------+      +--------------------+              |
|  |    Main API        |      |    IRContext       |              |
|  | (evaluate, assess) | <--> |    Behaviour       |              |
|  +--------------------+      +--------------------+              |
|           |                           |                          |
|           v                           v                          |
|  +--------------------+      +--------------------+              |
|  |  ControlEvaluator  |      |  Default/Mock      |              |
|  |     Engine         | <--> |  Implementations   |              |
|  +--------------------+      +--------------------+              |
|           |                                                      |
|           v                                                      |
|  +--------------------+      +--------------------+              |
|  | EvidenceExtractor  | ---> | ControlMatcher     |              |
|  +--------------------+      +--------------------+              |
|           |                           |                          |
|           v                           v                          |
|  +--------------------+      +--------------------+              |
|  |    Evidence        |      |    Finding         |              |
|  |    Schema          |      |    Schema          |              |
|  +--------------------+      +--------------------+              |
|                                                                  |
|  +--------------------+      +--------------------+              |
|  |    Framework       |      |    Requirement     |              |
|  |    Schema          | <--> |    Schema          |              |
|  +--------------------+      +--------------------+              |
|           |                           |                          |
|           v                           v                          |
|  +--------------------+      +--------------------+              |
|  |    NIS2, ZKB       |      |    Control         |              |
|  |    Definitions     |      |    Schema          |              |
|  +--------------------+      +--------------------+              |
|                                                                  |
+------------------------------------------------------------------+
```

---

## Design Principles

### 1. Read-Only Integration

**Principle**: PrismaticCompliance never modifies IR/PVM data.

**Rationale**:
- Prevents unintended side effects
- Maintains data integrity
- Enables multiple compliance views of same data
- Simplifies testing and debugging

**Implementation**:
- All IRContext callbacks are read-only
- No write operations to IR/PVM system
- Assessment results stored separately

### 2. Behaviour-Based Abstraction

**Principle**: Use Elixir behaviours for all external dependencies.

**Rationale**:
- Enables mock implementations for testing
- Supports multiple data sources
- Decouples compliance logic from data access
- Facilitates future integrations

**Implementation**:
```elixir
# Behaviour definition
defmodule PrismaticCompliance.Behaviours.IRContext do
  @callback fetch_investigation_results(investigation_id) :: {:ok, [map()]} | {:error, term()}
end

# Usage with dependency injection
def evaluate_framework(target, framework, opts \\ []) do
  ir_context = Keyword.get(opts, :ir_context, default_context())
  ir_context.fetch_investigation_results(target)
end
```

### 3. Declarative Controls

**Principle**: Define compliance rules as data, not code.

**Rationale**:
- Non-developers can understand and modify rules
- Easier auditing and compliance review
- Consistent evaluation across frameworks
- Supports versioning and comparison

**Implementation**:
```elixir
# Controls as data structures
%Control{
  id: "NIS2-RM-001-C1",
  name: "Risk Assessment Evidence",
  evidence_types: [:analysis, :risk_score],
  evidence_matchers: [
    %{field: "data.risk_level", exists: true}
  ]
}
```

### 4. Extensible Framework Design

**Principle**: Adding new frameworks should not require core changes.

**Rationale**:
- Supports growing compliance landscape
- Enables customer-specific frameworks
- Reduces maintenance burden
- Facilitates open-source contributions

**Implementation**:
- Framework modules in `lib/prismatic_compliance/frameworks/`
- Standard `definition/0` function returning Framework struct
- Registry pattern for framework lookup

### 5. Observable Operations

**Principle**: All significant operations emit telemetry.

**Rationale**:
- Production monitoring
- Performance optimization
- Debugging and troubleshooting
- Compliance auditing

**Implementation**:
```elixir
Telemetry.span(:evaluate_framework, %{framework_id: framework}, fn ->
  # operation
end)
```

---

## Module Structure

### Directory Layout

```
lib/prismatic_compliance/
├── prismatic_compliance.ex          # Main API module (entry point)
├── application.ex                   # OTP Application
├── assessment.ex                    # Assessment result struct
├── telemetry.ex                     # Telemetry integration
├── errors.ex                        # Error type definitions
│
├── behaviours/
│   ├── ir_context.ex                # IRContext behaviour (interface)
│   └── ir_context/
│       ├── default.ex               # Default implementation
│       └── mock.ex                  # Mock for testing
│
├── schema/
│   ├── framework.ex                 # Framework definition schema
│   ├── requirement.ex               # Compliance requirement schema
│   ├── control.ex                   # Control definition schema
│   ├── evidence.ex                  # Evidence item schema
│   └── finding.ex                   # Assessment finding schema
│
├── mapping/
│   ├── evidence_extractor.ex        # Extract evidence from IR results
│   └── control_matcher.ex           # Match evidence to controls
│
├── engine/
│   └── control_evaluator.ex         # Core evaluation engine
│
├── frameworks/
│   ├── nis2.ex                      # NIS2 Directive framework
│   └── zkb.ex                       # Czech Due Diligence framework
│
├── controls/                        # Reusable control implementations
│   ├── control_behaviour.ex         # Control behaviour (optional)
│   ├── asset_inventory.ex           # Asset inventory controls
│   ├── continuous_monitoring.ex     # Monitoring controls
│   ├── incident_reporting.ex        # Incident controls
│   ├── log_management.ex            # Log controls
│   └── network_security.ex          # Network controls
│
└── reporting/
    └── report_generator.ex          # Report generation
```

### Module Dependencies

```
                    +-------------------+
                    | prismatic_compliance |
                    | (Main API)        |
                    +-------------------+
                           |
           +---------------+---------------+
           |               |               |
           v               v               v
    +------------+  +------------+  +-------------+
    | Assessment |  | Telemetry  |  | Errors      |
    +------------+  +------------+  +-------------+
           |
           v
    +-------------------+
    | Engine/           |
    | ControlEvaluator  |
    +-------------------+
           |
     +-----+-----+
     |           |
     v           v
+------------+  +---------------+
| Mapping/   |  | Behaviours/   |
| Evidence   |  | IRContext     |
| Extractor  |  +---------------+
+------------+         |
     |                 v
     v          +---------------+
+------------+  | ir_context/   |
| Mapping/   |  | default.ex    |
| Control    |  | mock.ex       |
| Matcher    |  +---------------+
+------------+
     |
     v
+-------------------+
| Schema/           |
| Framework,        |
| Requirement,      |
| Control,          |
| Evidence,         |
| Finding           |
+-------------------+
     ^
     |
+-------------------+
| Frameworks/       |
| nis2.ex, zkb.ex   |
+-------------------+
```

### Module Responsibilities

| Module | Responsibility |
|--------|----------------|
| `PrismaticCompliance` | Public API, orchestration |
| `Assessment` | Assessment result container |
| `Engine.ControlEvaluator` | Core evaluation logic |
| `Mapping.EvidenceExtractor` | IR result normalization |
| `Mapping.ControlMatcher` | Evidence-control matching |
| `Schema.*` | Data structure definitions |
| `Frameworks.*` | Framework definitions |
| `Behaviours.IRContext` | Data access abstraction |
| `Telemetry` | Observability |
| `Errors` | Error types |

---

## Data Flow

### Evaluation Pipeline

```
1. Input
   +-------------------+
   | Investigation ID  |
   | Framework ID      |
   | Options           |
   +-------------------+
          |
          v

2. Data Fetch (IRContext)
   +-------------------+
   | fetch_investigation_results(id)
   |                   |
   | Returns: [ir_result]
   +-------------------+
          |
          v

3. Evidence Extraction
   +-------------------+
   | EvidenceExtractor.extract(ir_results)
   |                   |
   | - Filter by confidence
   | - Normalize structure
   | - Build Evidence structs
   |                   |
   | Returns: [Evidence.t()]
   +-------------------+
          |
          v

4. Framework Loading
   +-------------------+
   | Framework.load(framework_id)
   |                   |
   | Returns: Framework.t()
   | (with Requirements and Controls)
   +-------------------+
          |
          v

5. Control Matching
   +-------------------+
   | ControlMatcher.match(evidence, framework)
   |                   |
   | For each Requirement:
   |   For each Control:
   |     - Match evidence types
   |     - Apply matchers
   |     - Calculate score
   |   Aggregate to Finding
   |                   |
   | Returns: [Finding.t()]
   +-------------------+
          |
          v

6. Assessment Assembly
   +-------------------+
   | Assessment.new(framework, findings, evidence)
   |                   |
   | Returns: Assessment.t()
   +-------------------+
          |
          v

7. Output
   +-------------------+
   | evaluation_result |
   | - framework_id    |
   | - target          |
   | - assessment      |
   | - summary         |
   | - evaluated_at    |
   +-------------------+
```

### Evidence Matching Process

```
Evidence Item                    Control Definition
+------------------+            +------------------+
| evidence_type:   |            | evidence_types:  |
|   :analysis      |     ?      |   [:analysis,    |
| data:            |   ===      |    :risk_score]  |
|   %{risk_level:  |            | evidence_matchers:|
|     :medium}     |            |   [{field:       |
| confidence: 0.87 |            |     "data.risk_  |
+------------------+            |     level",      |
                                |     exists: true}]|
                                +------------------+

Match Process:
1. Check evidence_type in control.evidence_types
   - :analysis in [:analysis, :risk_score] -> YES

2. Apply each matcher:
   Matcher: %{field: "data.risk_level", exists: true}
   - Extract path: ["data", "risk_level"]
   - Navigate: evidence.data.risk_level = :medium
   - Check exists: :medium != nil -> YES

3. All matchers pass -> MATCH

4. Calculate score:
   - Base: control.weight * evidence.confidence
   - 1.0 * 0.87 = 0.87
```

### Status Determination

```
Requirement Score Calculation:
+-------------------------+
| Control Matches         |
| C1: score=0.87, match   |
| C2: score=0.0, no match |
+-------------------------+
          |
          v
Weighted Average:
  (0.87 * 1.0 + 0.0 * 0.8) / (1.0 + 0.8)
  = 0.87 / 1.8
  = 0.48
          |
          v
Status Thresholds:
  >= 0.9  -> :compliant
  >= 0.3  -> :partial      <- 0.48 falls here
  <  0.3  -> :non_compliant
  no evidence -> :not_assessed
          |
          v
Finding Status: :partial
```

---

## Core Patterns

### Pattern 1: Behaviour-Based Dependency Injection

```elixir
# Define behaviour
defmodule PrismaticCompliance.Behaviours.IRContext do
  @callback fetch_investigation_results(String.t()) ::
              {:ok, [map()]} | {:error, term()}
end

# Default implementation
defmodule PrismaticCompliance.Behaviours.IRContext.Default do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  def fetch_investigation_results(investigation_id) do
    # Real implementation
  end
end

# Mock for testing
defmodule PrismaticCompliance.Behaviours.IRContext.Mock do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  def fetch_investigation_results(_investigation_id) do
    {:ok, sample_results()}
  end
end

# Usage with injection
def evaluate_framework(target, framework, opts \\ []) do
  ir_context = Keyword.get(opts, :ir_context, default_context())
  {:ok, results} = ir_context.fetch_investigation_results(target)
  # ...
end
```

### Pattern 2: Declarative Matching

```elixir
# Matcher types as data
@type evidence_matcher ::
  %{field: String.t(), exists: true} |
  %{field: String.t(), value: term()} |
  %{field: String.t(), min: number()} |
  %{field: String.t(), max: number()} |
  %{field: String.t(), contains: String.t()} |
  %{field: String.t(), in: list()}

# Evaluation by pattern matching
defp matcher_matches?(%{field: field, exists: true}, evidence) do
  path = String.split(field, ".")
  get_nested(evidence, path) != nil
end

defp matcher_matches?(%{field: field, value: value}, evidence) do
  path = String.split(field, ".")
  get_nested(evidence, path) == value
end

defp matcher_matches?(%{field: field, min: min_value}, evidence) do
  path = String.split(field, ".")
  value = get_nested(evidence, path)
  is_number(value) and value >= min_value
end
# ... etc
```

### Pattern 3: Registry for Framework Caching

```elixir
# In Application
def start(_type, _args) do
  children = [
    {Registry, keys: :unique, name: PrismaticCompliance.FrameworkRegistry}
  ]
  Supervisor.start_link(children, strategy: :one_for_one)
end

# Framework caching
defp lookup_cached(framework_id) do
  case Registry.lookup(FrameworkRegistry, framework_id) do
    [{_pid, framework}] -> {:ok, framework}
    [] -> :miss
  end
end

defp cache_framework(%Framework{id: id} = framework) do
  Registry.register(FrameworkRegistry, id, framework)
end
```

### Pattern 4: Telemetry Wrapping

```elixir
def span(event_name, metadata, fun) when is_function(fun, 0) do
  start_time = System.monotonic_time(:millisecond)

  try do
    result = fun.()
    duration = System.monotonic_time(:millisecond) - start_time
    emit_api_called(event_name, duration, result_type(result), metadata)
    result
  rescue
    e ->
      duration = System.monotonic_time(:millisecond) - start_time
      emit_api_called(event_name, duration, :error, Map.put(metadata, :error, inspect(e)))
      reraise e, __STACKTRACE__
  end
end
```

### Pattern 5: Error Type Hierarchy

```elixir
defmodule PrismaticCompliance.Errors do
  # Structured error types
  defmodule InvalidTargetError do
    defexception [:message, :target, :reason]
  end

  defmodule UnknownFrameworkError do
    defexception [:message, :framework_id, :available_frameworks]
  end

  # Factory functions
  def invalid_target(target, reason) do
    %InvalidTargetError{target: target, reason: reason}
  end

  # Consistent error handling
  def wrap_error(%InvalidTargetError{} = e), do: {:error, e}
  def wrap_error({:ok, _} = result), do: result
end
```

---

## Extension Points

### 1. Adding New Frameworks

**Location**: `lib/prismatic_compliance/frameworks/`

**Steps**:
1. Create framework module with `definition/0`
2. Register in `Framework.load/1` and `list_all/0`
3. Add tests

**Example**:
```elixir
defmodule PrismaticCompliance.Frameworks.ISO27001 do
  def definition do
    Framework.new(
      id: :iso27001,
      name: "ISO/IEC 27001:2022",
      requirements: requirements()
    )
  end
end
```

### 2. Adding New Evidence Types

**Location**: `lib/prismatic_compliance/schema/evidence.ex`

**Steps**:
1. Add type to `@type evidence_type`
2. Add normalization in `normalize_type/1`
3. Update documentation

### 3. Adding New Matcher Types

**Location**: `lib/prismatic_compliance/schema/control.ex`

**Steps**:
1. Add matcher pattern in `matcher_matches?/2`
2. Update type documentation
3. Add tests

**Example**:
```elixir
# New matcher: regex
defp matcher_matches?(%{field: field, regex: pattern}, evidence) do
  path = String.split(field, ".")
  value = get_nested(evidence, path)
  is_binary(value) and Regex.match?(Regex.compile!(pattern), value)
end
```

### 4. Custom IRContext Implementations

**Location**: Any module implementing behaviour

**Steps**:
1. Implement `PrismaticCompliance.Behaviours.IRContext`
2. Configure or pass at runtime

### 5. Custom Report Generators

**Location**: `lib/prismatic_compliance/reporting/`

**Steps**:
1. Create generator module
2. Accept Assessment as input
3. Return formatted output

---

## Integration Architecture

### Integration with IR/PVM

```
+---------------------------+
|        IR/PVM             |
+---------------------------+
|  Prismatic.Investigations |
|  - get_investigation/1    |
|  - list_results/1         |
|  - get_case/1             |
+---------------------------+
            ^
            | (Read-only queries)
            |
+---------------------------+
| IRContext.Default         |
+---------------------------+
| fetch_investigation_results |
|   -> Investigations.list_results
| fetch_case                 |
|   -> Investigations.get_case
| fetch_run                  |
|   -> Investigations.get_run
+---------------------------+
            ^
            | (Behaviour callback)
            |
+---------------------------+
| PrismaticCompliance       |
+---------------------------+
```

### Integration with Reporting

```
+---------------------------+
| Assessment                |
+---------------------------+
            |
            v
+---------------------------+
| ReportGenerator           |
+---------------------------+
| generate/2                |
|   -> format: :pdf/:json   |
|   -> template: :default   |
+---------------------------+
            |
      +-----+-----+
      |           |
      v           v
+----------+  +----------+
| PDF      |  | JSON     |
| Report   |  | Report   |
+----------+  +----------+
```

### Integration with Web Dashboard

```
+---------------------------+
| Phoenix LiveView          |
+---------------------------+
| ComplianceDashboardLive   |
|   mount: load assessment  |
|   handle_event: refresh   |
+---------------------------+
            |
            v
+---------------------------+
| PrismaticCompliance API   |
+---------------------------+
| evaluate_framework/3      |
| list_findings/3           |
| get_control_result/4      |
+---------------------------+
            |
            v
+---------------------------+
| Assessment + Summary      |
+---------------------------+
            |
            v
+---------------------------+
| Dashboard Components      |
+---------------------------+
| - Score gauge             |
| - Findings table          |
| - Gap analysis            |
| - Recommendations         |
+---------------------------+
```

---

## Performance Considerations

### Evaluation Performance

**Parallel Control Evaluation**:
```elixir
controls
|> Task.async_stream(
  fn control -> evaluate_control(control, evidence, opts) end,
  max_concurrency: System.schedulers_online(),
  timeout: 30_000
)
```

**Framework Caching**:
- Frameworks cached in Registry after first load
- No re-parsing on subsequent requests

**Evidence Filtering**:
- Early filtering by confidence threshold
- Type filtering before matching

### Memory Optimization

**Lazy Evidence Extraction**:
```elixir
# Stream large result sets
ir_results
|> Stream.filter(&valid_ir_result?/1)
|> Stream.filter(&meets_confidence?(&1, threshold))
|> Enum.map(&extract_evidence/1)
```

**Finding Aggregation**:
- Evidence references, not copies
- Uniq by ID to prevent duplicates

### Recommended Timeouts

| Operation | Default | Large Investigations |
|-----------|---------|----------------------|
| Framework evaluation | 30s | 60s |
| Control evaluation | 5s | 10s |
| Evidence extraction | 10s | 30s |

---

## Security Considerations

### Data Access

1. **Read-only access**: No write operations to IR/PVM
2. **Authorization**: IRContext can implement access control
3. **Audit logging**: Telemetry enables audit trails

### Input Validation

1. **Target validation**: Non-empty string required
2. **Framework validation**: Must be registered framework
3. **Options validation**: Type checking on thresholds

### Sensitive Data

1. **Evidence handling**: Evidence data may contain PII
2. **Report security**: Reports should be access-controlled
3. **Logging**: No sensitive data in logs

---

## Runtime Context Management

### GenServer-Based Compliance Management

The platform includes three GenServer-based context modules for stateful compliance lifecycle management:

```
+-------------------------------------------------------------------+
|                    Runtime Context Layer                           |
+-------------------------------------------------------------------+
|                                                                    |
|  +------------------+  +------------------+  +------------------+  |
|  | ComplianceContext|  | RiskContext      |  | IncidentContext  |  |
|  | (GenServer)      |  | (GenServer)      |  | (GenServer)      |  |
|  +------------------+  +------------------+  +------------------+  |
|  | - Assessments    |  | - Risk Register  |  | - Incidents      |  |
|  | - Findings       |  | - Mitigations    |  | - Actions        |  |
|  | - Controls       |  | - Assessments    |  | - Assignments    |  |
|  | - Dashboards     |  | - Dashboards     |  | - Timelines      |  |
|  +------------------+  +------------------+  +------------------+  |
|           |                    |                    |              |
|           +--------------------+--------------------+              |
|                                |                                   |
|                    +----------------------+                        |
|                    | CrossModuleLink      |                        |
|                    | - incident_id        |                        |
|                    | - risk_id            |                        |
|                    | - compliance_id      |                        |
|                    +----------------------+                        |
+-------------------------------------------------------------------+
```

### ComplianceContext Module

Manages compliance assessment lifecycle:

```elixir
# State Machine: :draft → :in_progress → :completed → :approved/:rejected
defmodule PrismaticCompliance.ComplianceContext do
  use GenServer

  # Client API
  def create_assessment(server, attrs)
  def update_assessment_status(server, id, new_status)
  def assess_compliance(server, assessment_id, framework_id, ir_results)
  def add_finding(server, assessment_id, finding_attrs)
  def link_to_risk(server, assessment_id, risk_id)
  def link_finding_to_incident(server, assessment_id, finding_id, incident_id)
  def get_compliance_dashboard(server)
end
```

### RiskContext Module

Manages risk register and assessment:

```elixir
# State Machine: :draft → :identified → :assessed → :mitigating → :monitored → :closed
defmodule PrismaticCompliance.RiskContext do
  use GenServer

  # Client API
  def create_risk(server, attrs)
  def update_risk_status(server, id, new_status, action_attrs)
  def assess_risk(server, risk_id, assessment_attrs)
  def add_mitigation_action(server, risk_id, action_attrs)
  def link_to_incident(server, risk_id, incident_id)
  def get_risk_dashboard(server)
end
```

### IncidentContext Module

Manages incident lifecycle:

```elixir
# State Machine: :open → :investigating → :resolved → :closed
defmodule PrismaticCompliance.IncidentContext do
  use GenServer

  # Client API
  def create_incident(server, attrs)
  def update_incident(server, id, new_state, action_attrs)
  def assign_incident(server, id, assignee)
  def add_note(server, id, note)
  def list_incidents(server, opts)
  def cleanup_incidents(server)
end
```

### Cross-Module Integration

Modules communicate through CrossModuleLink structs:

```elixir
%CrossModuleLink{
  id: "link-123",
  link_type: :incident_to_risk,  # or :risk_to_compliance, :finding_to_incident
  source_id: "INC-20251211-0001",
  target_id: "RSK-20251211-0001",
  created_at: ~U[2025-12-11 10:00:00Z],
  metadata: %{linked_by: "system", reason: "Auto-detected correlation"}
}
```

### Complete Compliance Workflow

```
1. Incident Detection
   +-------------------+
   | External Event    | → MonitoringOrchestrator
   +-------------------+
            |
            v
2. Incident Creation
   +-------------------+
   | IncidentContext   | → create_incident/2
   | :open             |
   +-------------------+
            |
            v
3. Risk Identification
   +-------------------+
   | RiskContext       | → create_risk/2
   | :draft → :identified |
   +-------------------+
            |
            v
4. Risk-Incident Linking
   +-------------------+
   | RiskContext       | → link_to_incident/3
   +-------------------+
            |
            v
5. Risk Assessment
   +-------------------+
   | RiskContext       | → assess_risk/3
   | :identified → :assessed |
   +-------------------+
            |
            v
6. Compliance Assessment
   +-------------------+
   | ComplianceContext | → create_assessment/2
   | :draft            |
   +-------------------+
            |
            v
7. Evidence Collection
   +-------------------+
   | assess_compliance | → Framework evaluation
   | :draft → :in_progress |
   +-------------------+
            |
            v
8. Finding-Risk Linking
   +-------------------+
   | link_to_risk/3    | → Cross-module link
   +-------------------+
            |
            v
9. Assessment Completion
   +-------------------+
   | :in_progress →    |
   | :completed        |
   +-------------------+
            |
            v
10. Approval/Rejection
    +-------------------+
    | :completed →      |
    | :approved/:rejected|
    +-------------------+
```

### SharedTypes Module

Common types shared across all context modules:

```elixir
defmodule PrismaticCompliance.SharedTypes do
  # Core structs
  defstruct Incident: [:id, :title, :description, :severity, :source, :state, :assignee, ...]
  defstruct RiskItem: [:id, :title, :description, :category, :likelihood, :impact, :state, ...]
  defstruct ComplianceAssessment: [:id, :name, :framework_id, :target, :state, :findings, ...]
  defstruct ComplianceFinding: [:id, :requirement_id, :status, :confidence, :gaps, ...]
  defstruct CrossModuleLink: [:id, :link_type, :source_id, :target_id, :metadata]
  defstruct RegulatoryContext: [:framework_id, :jurisdiction, :deadline, :requirements]

  # State types
  @type incident_state :: :open | :investigating | :resolved | :closed
  @type risk_state :: :draft | :identified | :assessed | :mitigating | :monitored | :closed
  @type assessment_state :: :draft | :in_progress | :completed | :approved | :rejected
  @type finding_status :: :compliant | :partial | :non_compliant | :not_assessed
end
```

---

## Future Architecture

### Planned Enhancements

#### 1. Continuous Compliance Monitoring

```
+---------------------------+
| Compliance Supervisor     |
+---------------------------+
|  - Schedule periodic      |
|    evaluations            |
|  - Track score trends     |
|  - Alert on degradation   |
+---------------------------+
```

#### 2. Multi-Tenant Support

```
+---------------------------+
| Tenant Context            |
+---------------------------+
|  - Tenant-specific        |
|    frameworks             |
|  - Custom controls        |
|  - Isolation              |
+---------------------------+
```

#### 3. Machine Learning Integration

```
+---------------------------+
| ML-Enhanced Matching      |
+---------------------------+
|  - Learn from manual      |
|    assessments            |
|  - Suggest controls       |
|  - Confidence calibration |
+---------------------------+
```

#### 4. Evidence Collection Integration

```
+---------------------------+
| Evidence Collection       |
+---------------------------+
|  - Trigger specific       |
|    investigations         |
|  - Fill evidence gaps     |
|  - Continuous collection  |
+---------------------------+
```

### API Evolution

**Version 2.0 Considerations**:
- GraphQL API for flexible queries
- Streaming for large assessments
- Webhook support for notifications
- Batch evaluation API

### Framework Evolution

**Planned Frameworks**:
- ISO 27001:2022
- DORA (Digital Operational Resilience Act)
- NIS2-CZ (Czech implementation)
- SOC 2
- PCI DSS

---

## Appendix: Key Decisions

### Decision 1: Behaviour vs Protocol

**Decision**: Use behaviours for IRContext

**Rationale**:
- Behaviours provide clearer contracts
- Better tooling support (dialyzer, IDE)
- More natural for module-level abstraction
- Protocols better for data type polymorphism

### Decision 2: Declarative vs Programmatic Controls

**Decision**: Declarative controls with data matchers

**Rationale**:
- Easier to audit and review
- Non-developers can understand
- Consistent evaluation
- Version control friendly

**Trade-off**: Less flexibility for complex logic

**Mitigation**: Escape hatch via custom control modules

### Decision 3: Eager vs Lazy Evaluation

**Decision**: Eager evaluation with caching

**Rationale**:
- Simpler mental model
- Complete results always available
- Framework caching reduces overhead

**Trade-off**: Memory usage for large investigations

**Mitigation**: Stream processing for very large datasets

### Decision 4: Error Types vs Tagged Tuples

**Decision**: Structured error types

**Rationale**:
- Rich error information
- Pattern matching on error types
- Better error messages
- Consistent error handling

**Example**:
```elixir
{:error, %UnknownFrameworkError{framework_id: :bad, available_frameworks: [:nis2, :zkb]}}
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
