# CLAUDE.md - Prismatic Compliance

## Overview

`prismatic_compliance` is a compliance framework mapping application that provides read-only integration with the IR/PVM investigation results system. It enables automated compliance assessment against frameworks like NIS2 and ZKB (Czech Business Due Diligence).

## Architecture

### Design Principles

1. **Read-only Integration** - No modifications to existing IR/PVM code
2. **Clean Separation** - All compliance logic isolated in this app
3. **Extensible Design** - Easy to add new compliance frameworks
4. **Behaviour-based** - `IRContext` behaviour for testability
5. **Declarative Controls** - Framework controls defined as data structures

### Module Structure

```
lib/prismatic_compliance/
├── prismatic_compliance.ex          # Main API module
├── application.ex                   # OTP Application
├── assessment.ex                    # Assessment result struct
├── shared_types.ex                  # Shared type definitions (NEW)
│
├── behaviours/
│   ├── ir_context.ex               # IRContext behaviour definition
│   └── ir_context/
│       ├── default.ex              # Default implementation
│       └── mock.ex                 # Mock for testing
│
├── schema/
│   ├── framework.ex                # Framework definition
│   ├── requirement.ex              # Compliance requirement
│   ├── control.ex                  # Declarative control
│   ├── evidence.ex                 # Evidence item
│   └── finding.ex                  # Assessment finding
│
├── mapping/
│   ├── evidence_extractor.ex       # Extract evidence from IR results
│   └── control_matcher.ex          # Match evidence to controls
│
├── frameworks/
│   ├── nis2.ex                     # NIS2 Directive framework
│   └── zkb.ex                      # Czech Due Diligence framework
│
├── reporting/
│   └── report_generator.ex         # Report generation
│
├── # GenServer Context Modules (NEW - Phase 2D)
├── compliance_context.ex            # Assessment lifecycle GenServer
├── risk_context.ex                  # Risk register GenServer
├── incident_context.ex              # Incident management GenServer
└── monitoring_orchestrator.ex       # Cross-module orchestration
```

## Core Data Structures

### Framework

Represents a complete compliance framework (NIS2, ZKB):

```elixir
%Framework{
  id: :nis2,
  name: "NIS2 Directive",
  version: "2.0.0",
  description: "EU Network and Information Security Directive 2",
  authority: "European Union",
  effective_date: ~D[2024-10-17],
  requirements: [%Requirement{...}, ...]
}
```

### Requirement

Individual compliance requirement within a framework:

```elixir
%Requirement{
  id: "NIS2-RM-001",
  name: "Risk Analysis and Information System Security",
  description: "Policies on risk analysis and information system security",
  category: "Risk Management",
  priority: :critical,
  controls: [%Control{...}, ...],
  references: ["Article 21(2)(a)"]
}
```

### Control

Declarative assessment rule with evidence matchers:

```elixir
%Control{
  id: "NIS2-RM-001-C1",
  name: "Risk Assessment Evidence",
  evidence_types: [:analysis, :risk_score],
  evidence_matchers: [
    %{field: "artifact_type", value: :analysis},
    %{field: "data.risk_level", exists: true}
  ],
  weight: 1.0,
  automation_level: :fully_automated
}
```

### Evidence

Extracted from IR/PVM results:

```elixir
%Evidence{
  id: "ev-001",
  source_id: "ir-result-123",
  evidence_type: :analysis,
  data: %{risk_level: :medium, risk_factors: [...]},
  confidence: 0.87,
  agent_id: "risk-intelligence-commander",
  timestamp: ~U[2025-01-15 10:30:00Z]
}
```

### Finding

Assessment result for a requirement:

```elixir
%Finding{
  id: "find-001",
  requirement_id: "NIS2-RM-001",
  status: :partial,  # :compliant | :partial | :non_compliant | :not_assessed
  confidence: 0.75,
  supporting_evidence: [%Evidence{...}],
  gaps: ["Missing documented risk assessment procedure"],
  recommendations: ["Implement formal risk assessment process"]
}
```

## IRContext Behaviour

The `IRContext` behaviour provides abstraction over IR/PVM data access:

```elixir
@callback fetch_investigation_results(investigation_id) :: {:ok, [ir_result]} | {:error, error}
@callback fetch_case(case_id) :: {:ok, case_data} | {:error, error}
@callback fetch_run(run_id) :: {:ok, run_data} | {:error, error}
@callback fetch_results_by_type(investigation_id, atom) :: {:ok, [ir_result]} | {:error, error}
@callback fetch_results_by_agent(investigation_id, String.t) :: {:ok, [ir_result]} | {:error, error}
@callback list_investigations(keyword) :: {:ok, [investigation_id]} | {:error, error}
```

### Default Implementation

Uses existing `Prismatic.Investigations` context:

```elixir
defmodule PrismaticCompliance.Behaviours.IRContext.Default do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  def fetch_investigation_results(investigation_id) do
    # Read-only access through Prismatic.Investigations
  end
end
```

### Mock Implementation (Testing)

```elixir
# In test_helper.exs
Mox.defmock(PrismaticCompliance.MockIRContext, for: PrismaticCompliance.Behaviours.IRContext)
```

## Usage

### Basic Assessment

```elixir
# Fetch IR results (via IRContext or directly)
ir_results = [
  %{
    agent_id: "risk-intelligence-commander",
    artifact_type: :analysis,
    confidence: 0.90,
    data: %{risk_level: :medium, risk_score: 0.55}
  },
  ...
]

# Assess against NIS2
{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

# Get summary
summary = PrismaticCompliance.summarize(assessment)
# => %{compliance_score: 0.72, compliant: 10, non_compliant: 3, ...}

# Generate report
{:ok, report} = PrismaticCompliance.Reporting.ReportGenerator.generate(assessment)
```

### With Options

```elixir
# Custom confidence threshold
{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2,
  confidence_threshold: 0.85,
  include_partial: true
)

# Filter evidence types
{:ok, evidence} = PrismaticCompliance.Mapping.EvidenceExtractor.extract(ir_results,
  evidence_types: [:analysis, :risk_score],
  agent_ids: ["risk-intelligence-commander"]
)
```

### Framework Management

```elixir
# List frameworks
PrismaticCompliance.list_frameworks()
# => [:nis2, :zkb]

# Load framework
{:ok, framework} = PrismaticCompliance.load_framework(:nis2)

# Find requirement
{:ok, req} = PrismaticCompliance.Schema.Framework.find_requirement(framework, "NIS2-RM-001")

# Group by category
categories = PrismaticCompliance.Schema.Framework.group_by_category(framework)
```

## Supported Frameworks

### NIS2 Directive

EU Network and Information Security Directive 2 (Directive (EU) 2022/2555):

- **Categories**: Risk Management, Incident Management, Business Continuity, Supply Chain, Technical Security, etc.
- **Requirements**: 13 core requirements
- **Controls**: Automated matching against OSINT evidence

### ZKB (Czech Business Due Diligence)

Czech business compliance requirements:

- **Categories**: Business Identity, Beneficial Ownership, AML/KYC, Risk Assessment, Monitoring
- **Requirements**: 10 core requirements
- **Controls**: ICO verification, sanctions screening, PEP checks

## Adding New Frameworks

1. Create framework module in `lib/prismatic_compliance/frameworks/`:

```elixir
defmodule PrismaticCompliance.Frameworks.MyFramework do
  alias PrismaticCompliance.Schema.{Framework, Requirement, Control}

  def definition do
    Framework.new(
      id: :my_framework,
      name: "My Framework",
      version: "1.0.0",
      requirements: requirements()
    )
  end

  defp requirements do
    [
      Requirement.new(
        id: "MF-001",
        name: "Requirement 1",
        category: "Category",
        controls: [
          Control.new(
            id: "MF-001-C1",
            name: "Control 1",
            evidence_types: [:analysis],
            evidence_matchers: [
              %{field: "data.some_field", exists: true}
            ]
          )
        ]
      )
    ]
  end
end
```

2. Register in `Framework.load/1`:

```elixir
defp load_from_definition(:my_framework) do
  {:ok, PrismaticCompliance.Frameworks.MyFramework.definition()}
end
```

3. Add to `Framework.list_all/0`.

## Evidence Matchers

Controls use declarative matchers to evaluate evidence:

| Matcher Type | Example | Description |
|-------------|---------|-------------|
| `exists` | `%{field: "data.risk_level", exists: true}` | Field must exist |
| `value` | `%{field: "status", value: :active}` | Exact value match |
| `min` | `%{field: "confidence", min: 0.8}` | Minimum numeric value |
| `max` | `%{field: "score", max: 0.5}` | Maximum numeric value |
| `contains` | `%{field: "agent_id", contains: "risk"}` | String contains |
| `in` | `%{field: "type", in: [:a, :b]}` | Value in list |

## Testing

### Run Tests

```bash
cd apps/prismatic_compliance
mix test
```

### Test Fixtures

Use `PrismaticCompliance.TestFixtures` for sample data:

```elixir
# Sample IR results
ir_results = TestFixtures.sample_ir_results()

# NIS2-specific results
nis2_results = TestFixtures.nis2_ir_results()

# ZKB-specific results
zkb_results = TestFixtures.zkb_ir_results()
```

### Mocking IRContext

```elixir
import Mox

setup :verify_on_exit!

test "fetches investigation results" do
  expect(MockIRContext, :fetch_investigation_results, fn _id ->
    {:ok, TestFixtures.sample_ir_results()}
  end)

  # Test code...
end
```

## Configuration

```elixir
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,
  default_framework: :nis2,
  evidence_confidence_threshold: 0.7
```

## Dependencies

- `prismatic_ir_pvm` - IR/PVM system (read-only integration)
- `jason` - JSON encoding
- `telemetry` - Metrics
- `mox` - Testing mocks

## Runtime Context Management (NEW - Phase 2D)

The compliance module includes three GenServer-based context managers for stateful compliance operations:

### ComplianceContext

Assessment lifecycle management:

```elixir
# State Machine: :draft → :in_progress → :completed → :approved/:rejected

# Start the GenServer
{:ok, ctx} = ComplianceContext.start_link(name: :compliance)

# Create assessment
{:ok, assessment} = ComplianceContext.create_assessment(ctx, %{
  name: "Q4 NIS2 Assessment",
  framework_id: :nis2,
  target: "system-123"
})

# Execute compliance evaluation
{:ok, evaluated} = ComplianceContext.assess_compliance(ctx, assessment.id, :nis2, ir_results)

# Link to risk
{:ok, linked} = ComplianceContext.link_to_risk(ctx, assessment.id, "RSK-001")

# Get dashboard
{:ok, dashboard} = ComplianceContext.get_compliance_dashboard(ctx)
```

### RiskContext

Risk register and mitigation tracking:

```elixir
# State Machine: :draft → :identified → :assessed → :mitigating → :monitored → :closed

{:ok, ctx} = RiskContext.start_link(name: :risks)

# Create and assess risk
{:ok, risk} = RiskContext.create_risk(ctx, %{title: "Security Risk", category: :security})
{:ok, assessed} = RiskContext.assess_risk(ctx, risk.id, %{likelihood: :high, impact: :high})

# Add mitigation
{:ok, mitigated} = RiskContext.add_mitigation_action(ctx, risk.id, %{action: "Implement controls"})

# Link to incident
{:ok, linked} = RiskContext.link_to_incident(ctx, risk.id, "INC-001")
```

### IncidentContext

Incident lifecycle management:

```elixir
# State Machine: :open → :investigating → :resolved → :closed

{:ok, ctx} = IncidentContext.start_link(name: :incidents)

# Create incident
{:ok, incident} = IncidentContext.create_incident(ctx, %{
  title: "Security Event Detected",
  severity: :high,
  source: "monitoring"
})

# Update state
{:ok, updated} = IncidentContext.update_incident(ctx, incident.id, :investigating, %{
  performed_by: "security_team"
})

# Assign and add notes
{:ok, assigned} = IncidentContext.assign_incident(ctx, incident.id, "john.doe")
{:ok, noted} = IncidentContext.add_note(ctx, incident.id, "Investigation started")
```

### Cross-Module Integration

```elixir
# Complete workflow: Incident → Risk → Compliance Assessment
{:ok, incident} = IncidentContext.create_incident(incident_ctx, incident_attrs)
{:ok, risk} = RiskContext.create_risk(risk_ctx, risk_attrs)
{:ok, _} = RiskContext.link_to_incident(risk_ctx, risk.id, incident.id)
{:ok, assessment} = ComplianceContext.create_assessment(compliance_ctx, assessment_attrs)
{:ok, _} = ComplianceContext.link_to_risk(compliance_ctx, assessment.id, risk.id)
```

## Status

- **Phase**: Phase 2D Complete (GenServer Context Modules)
- **Implementation**: ComplianceContext, RiskContext, IncidentContext fully implemented
- **Tests**: 419 tests total (15 cross-module integration tests)
- **Frameworks**: NIS2, ZKB defined
- **Next**: Phase 3 - Real IR/PVM integration

## Documentation

For comprehensive documentation, see:

- **[README.md](README.md)** - Overview, quick start, and API usage
- **[Developer Guide](docs/DEVELOPER_GUIDE.md)** - Integration, extending frameworks, adding controls
- **[API Documentation](docs/API.md)** - Complete API reference with types and examples
- **[Architecture Guide](docs/ARCHITECTURE.md)** - Technical architecture and design decisions

## Links

- [Main CLAUDE.md](../../CLAUDE.md)
- [IR/PVM App](../prismatic_ir_pvm/CLAUDE.md)
- [Investigations](../prismatic/lib/prismatic/investigations/)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
