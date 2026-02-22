# Developer Guide - PrismaticCompliance

This guide provides comprehensive documentation for developers working with, extending, or integrating PrismaticCompliance.

## Table of Contents

1. [Getting Started](#getting-started)
2. [Integration with IR/PVM](#integration-with-irpvm)
3. [Adding New Compliance Frameworks](#adding-new-compliance-frameworks)
4. [Adding New Controls](#adding-new-controls)
5. [Evidence Matchers Reference](#evidence-matchers-reference)
6. [API Usage Patterns](#api-usage-patterns)
7. [Testing Strategies](#testing-strategies)
8. [Production Deployment](#production-deployment)
9. [Czech Compliance Context](#czech-compliance-context)

---

## Getting Started

### Prerequisites

- Elixir 1.15+
- Access to IR/PVM investigation results
- Understanding of compliance frameworks (NIS2, ZKB, etc.)

### Installation

PrismaticCompliance is part of the Prismatic umbrella application. To use it in your app:

```elixir
# mix.exs
defp deps do
  [
    {:prismatic_compliance, in_umbrella: true}
  ]
end
```

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,
  default_framework: :nis2,
  evidence_confidence_threshold: 0.7
```

### First Evaluation

```elixir
# Evaluate an investigation against NIS2
{:ok, result} = PrismaticCompliance.evaluate_framework("inv-12345", :nis2)

# Check the result
IO.puts("Compliance Score: #{result.summary.compliance_score * 100}%")
IO.puts("Status: #{result.summary.framework_name}")
IO.puts("Compliant: #{result.summary.compliant}/#{result.summary.total_requirements}")
```

---

## Integration with IR/PVM

### Understanding the IR/PVM System

The IR/PVM (Intermediate Representation / Prismatic Virtual Machine) system is the core investigation engine. It:

1. Receives investigation requests (email, ICO, person, etc.)
2. Orchestrates agent execution (OSINT, analysis, verification)
3. Stores results as IR artifacts
4. Provides a unified API for result access

### IRContext Behaviour

PrismaticCompliance uses the `IRContext` behaviour to abstract IR/PVM access:

```elixir
defmodule PrismaticCompliance.Behaviours.IRContext do
  @callback fetch_investigation_results(investigation_id) ::
              {:ok, [ir_result]} | {:error, error}
  @callback fetch_case(case_id) :: {:ok, case_data} | {:error, error}
  @callback fetch_run(run_id) :: {:ok, run_data} | {:error, error}
  @callback fetch_results_by_type(investigation_id, type) ::
              {:ok, [ir_result]} | {:error, error}
  @callback fetch_results_by_agent(investigation_id, agent_id) ::
              {:ok, [ir_result]} | {:error, error}
  @callback list_investigations(opts) ::
              {:ok, [investigation_id]} | {:error, error}
end
```

### Expected IR Result Structure

Each IR result should contain:

```elixir
%{
  # Required fields
  agent_id: "email-intelligence-specialist",   # Agent that produced the result
  artifact_type: :osint_data,                  # Type of artifact
  data: %{...},                                # Result payload

  # Optional but recommended
  id: "ir-result-123",                         # Unique result ID
  confidence: 0.87,                            # Confidence score 0.0-1.0
  timestamp: ~U[2025-01-15 10:30:00Z],        # When produced
  metadata: %{}                                # Additional metadata
}
```

### Artifact Types

| Type | Description | Example Agents |
|------|-------------|----------------|
| `:osint_data` | Raw OSINT collection | email-intelligence, business-intelligence |
| `:analysis` | Processed analysis | risk-intelligence, threat-analyzer |
| `:risk_score` | Quantitative scores | risk-commander, threat-scorer |
| `:verification` | Verification results | identity-verifier, document-checker |
| `:documentation` | Documentation artifacts | report-generator, audit-logger |

### Implementing Custom IRContext

For custom IR/PVM integration:

```elixir
defmodule MyApp.IRContext do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  def fetch_investigation_results(investigation_id) do
    # Your implementation
    with {:ok, case} <- fetch_case(investigation_id),
         {:ok, runs} <- fetch_runs_for_case(case.id),
         {:ok, results} <- aggregate_results(runs) do
      {:ok, normalize_results(results)}
    end
  end

  @impl true
  def fetch_case(case_id) do
    case Repo.get(Investigation, case_id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @impl true
  def fetch_run(run_id) do
    case Repo.get(Run, run_id) do
      nil -> {:error, :not_found}
      run -> {:ok, run}
    end
  end

  # Optional callbacks
  @impl true
  def fetch_results_by_type(investigation_id, type) do
    results =
      from(r in Result,
        where: r.investigation_id == ^investigation_id,
        where: r.artifact_type == ^type
      )
      |> Repo.all()

    {:ok, normalize_results(results)}
  end

  @impl true
  def fetch_results_by_agent(investigation_id, agent_id) do
    results =
      from(r in Result,
        where: r.investigation_id == ^investigation_id,
        where: r.agent_id == ^agent_id
      )
      |> Repo.all()

    {:ok, normalize_results(results)}
  end

  @impl true
  def list_investigations(opts) do
    query =
      from(i in Investigation)
      |> maybe_filter_status(opts[:status])
      |> maybe_limit(opts[:limit])

    {:ok, Repo.all(query) |> Enum.map(& &1.id)}
  end

  # Normalize to expected format
  defp normalize_results(results) do
    Enum.map(results, fn r ->
      %{
        id: r.id,
        agent_id: r.agent_name,
        artifact_type: normalize_type(r.type),
        data: r.payload,
        confidence: r.score || 0.0,
        timestamp: r.inserted_at
      }
    end)
  end

  defp normalize_type("osint"), do: :osint_data
  defp normalize_type("analysis"), do: :analysis
  defp normalize_type(other), do: String.to_existing_atom(other)
end
```

### Registering Custom IRContext

```elixir
# config/config.exs
config :prismatic_compliance,
  ir_context: MyApp.IRContext

# Or at runtime
{:ok, result} = PrismaticCompliance.evaluate_framework(
  "inv-123",
  :nis2,
  ir_context: MyApp.IRContext
)
```

---

## Adding New Compliance Frameworks

### Framework Structure

A framework consists of:

1. **Framework metadata** - ID, name, version, authority
2. **Requirements** - Individual compliance requirements
3. **Controls** - Assessment rules for each requirement

### Step-by-Step Guide

#### 1. Create Framework Module

Create a new file in `lib/prismatic_compliance/frameworks/`:

```elixir
# lib/prismatic_compliance/frameworks/iso27001.ex
defmodule PrismaticCompliance.Frameworks.ISO27001 do
  @moduledoc """
  ISO/IEC 27001:2022 compliance framework definition.

  ISO 27001 is an international standard for information security
  management systems (ISMS).

  ## Scope

  - All organizations handling sensitive information
  - Required for many certifications

  ## Key Controls

  - A.5 Organizational controls
  - A.6 People controls
  - A.7 Physical controls
  - A.8 Technological controls

  ## Reference

  - ISO/IEC 27001:2022
  - ISO/IEC 27002:2022 (implementation guidance)
  """

  alias PrismaticCompliance.Schema.{Framework, Requirement, Control}

  @doc """
  Returns the ISO 27001 framework definition.
  """
  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :iso27001,
      name: "ISO/IEC 27001:2022",
      version: "2022",
      description: "Information security management systems requirements",
      authority: "ISO/IEC",
      effective_date: ~D[2022-10-25],
      requirements: requirements(),
      metadata: %{
        source: "ISO/IEC 27001:2022",
        jurisdiction: "International",
        sector: "Cross-sector",
        certification_available: true
      }
    )
  end

  defp requirements do
    [
      # Annex A Controls
      information_security_policies_requirement(),
      organization_of_information_security_requirement(),
      human_resource_security_requirement(),
      asset_management_requirement(),
      access_control_requirement(),
      cryptography_requirement(),
      physical_security_requirement(),
      operations_security_requirement(),
      communications_security_requirement(),
      system_acquisition_requirement(),
      supplier_relationships_requirement(),
      incident_management_requirement(),
      business_continuity_requirement(),
      compliance_requirement()
    ]
  end

  # A.5 Organizational Controls
  defp information_security_policies_requirement do
    Requirement.new(
      id: "ISO27001-A5.1",
      name: "Information Security Policies",
      description: "Management direction for information security",
      category: "A.5 Organizational Controls",
      priority: :high,
      references: ["A.5.1.1", "A.5.1.2"],
      controls: [
        Control.new(
          id: "ISO27001-A5.1-C1",
          name: "Policy Documentation Evidence",
          description: "Evidence of documented security policies",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.security_policies", exists: true}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        ),
        Control.new(
          id: "ISO27001-A5.1-C2",
          name: "Policy Review Evidence",
          description: "Evidence of policy review and updates",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.policy_review_date", exists: true}
          ],
          weight: 0.8,
          automation_level: :manual
        )
      ]
    )
  end

  # Continue with other requirements...
  defp organization_of_information_security_requirement do
    Requirement.new(
      id: "ISO27001-A5.2",
      name: "Organization of Information Security",
      description: "Internal organization and mobile/telework security",
      category: "A.5 Organizational Controls",
      priority: :high,
      controls: [
        Control.new(
          id: "ISO27001-A5.2-C1",
          name: "Security Roles Evidence",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.security_organization", exists: true}
          ],
          weight: 1.0,
          automation_level: :manual
        )
      ]
    )
  end

  # Add remaining requirements...
  defp human_resource_security_requirement, do: # ...
  defp asset_management_requirement, do: # ...
  defp access_control_requirement, do: # ...
  defp cryptography_requirement, do: # ...
  defp physical_security_requirement, do: # ...
  defp operations_security_requirement, do: # ...
  defp communications_security_requirement, do: # ...
  defp system_acquisition_requirement, do: # ...
  defp supplier_relationships_requirement, do: # ...
  defp incident_management_requirement, do: # ...
  defp business_continuity_requirement, do: # ...
  defp compliance_requirement, do: # ...
end
```

#### 2. Register the Framework

Update `lib/prismatic_compliance/schema/framework.ex`:

```elixir
# In list_all/0
@spec list_all() :: [atom()]
def list_all do
  [:nis2, :zkb, :iso27001]  # Add new framework
end

# In load_from_definition/1
defp load_from_definition(:iso27001) do
  {:ok, PrismaticCompliance.Frameworks.ISO27001.definition()}
end
```

#### 3. Add Tests

Create `test/prismatic_compliance/frameworks/iso27001_test.exs`:

```elixir
defmodule PrismaticCompliance.Frameworks.ISO27001Test do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Frameworks.ISO27001
  alias PrismaticCompliance.Schema.{Framework, Requirement, Control}

  describe "definition/0" do
    test "returns valid framework" do
      framework = ISO27001.definition()

      assert %Framework{} = framework
      assert framework.id == :iso27001
      assert framework.name == "ISO/IEC 27001:2022"
    end

    test "has all required fields" do
      framework = ISO27001.definition()

      assert framework.version
      assert framework.authority
      assert framework.effective_date
      assert length(framework.requirements) > 0
    end

    test "all requirements have controls" do
      framework = ISO27001.definition()

      for req <- framework.requirements do
        assert %Requirement{} = req
        assert length(req.controls) > 0, "Requirement #{req.id} has no controls"

        for control <- req.controls do
          assert %Control{} = control
          assert String.starts_with?(control.id, "ISO27001-")
        end
      end
    end
  end
end
```

#### 4. Add Integration Tests

```elixir
defmodule PrismaticCompliance.ISO27001IntegrationTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.TestFixtures

  describe "ISO 27001 assessment" do
    test "evaluates sample IR results" do
      ir_results = TestFixtures.iso27001_ir_results()

      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :iso27001)

      assert assessment.framework.id == :iso27001
      assert length(assessment.findings) > 0
    end
  end
end
```

---

## Adding New Controls

### Control Anatomy

A control consists of:

```elixir
%Control{
  id: "FRAMEWORK-REQ-C1",           # Unique identifier
  name: "Control Name",              # Human-readable name
  description: "What this checks",   # Detailed description
  evidence_types: [:type1, :type2],  # Required evidence types
  evidence_matchers: [...],          # Declarative match rules
  weight: 1.0,                       # Weight in scoring (0.0-1.0)
  automation_level: :fully_automated, # Automation capability
  metadata: %{}                       # Additional metadata
}
```

### Evidence Matchers

Matchers define how evidence is evaluated:

```elixir
# Field exists
%{field: "data.risk_level", exists: true}

# Exact value
%{field: "status", value: :verified}

# Minimum value
%{field: "confidence", min: 0.8}

# Maximum value
%{field: "risk_score", max: 0.3}

# String contains
%{field: "agent_id", contains: "risk"}

# Value in list
%{field: "type", in: [:a, :b, :c]}
```

### Adding a New Control

```elixir
defp my_requirement do
  Requirement.new(
    id: "FW-REQ-001",
    name: "My Requirement",
    category: "Category",
    priority: :high,
    controls: [
      # Existing controls...

      # New control
      Control.new(
        id: "FW-REQ-001-C3",
        name: "New Control",
        description: "Checks for specific evidence",
        evidence_types: [:analysis, :verification],
        evidence_matchers: [
          %{field: "data.my_field", exists: true},
          %{field: "confidence", min: 0.7}
        ],
        weight: 0.9,
        automation_level: :fully_automated
      )
    ]
  )
end
```

### Automation Levels

| Level | Description | When to Use |
|-------|-------------|-------------|
| `:fully_automated` | No manual review needed | OSINT data, risk scores |
| `:semi_automated` | Some manual review | Documentation review, analysis |
| `:manual` | Requires human assessment | Policies, training records |

---

## Evidence Matchers Reference

### Field Path Syntax

Fields use dot notation to access nested data:

```elixir
# Simple field
%{field: "confidence", min: 0.8}

# Nested field
%{field: "data.risk.score", min: 0.5}

# Deeply nested
%{field: "data.analysis.threat.level", value: :high}
```

### Matcher Types

#### Exists Matcher

```elixir
%{field: "data.risk_level", exists: true}
```

Returns `true` if the field exists and is not `nil`.

#### Value Matcher

```elixir
%{field: "status", value: :verified}
%{field: "data.type", value: "business"}
```

Returns `true` if field equals the specified value exactly.

#### Min Matcher

```elixir
%{field: "confidence", min: 0.8}
%{field: "data.count", min: 10}
```

Returns `true` if field value >= specified minimum.

#### Max Matcher

```elixir
%{field: "risk_score", max: 0.3}
%{field: "data.age", max: 365}
```

Returns `true` if field value <= specified maximum.

#### Contains Matcher

```elixir
%{field: "agent_id", contains: "risk"}
%{field: "data.description", contains: "verified"}
```

Returns `true` if field (string) contains the substring.

#### In Matcher

```elixir
%{field: "type", in: [:osint_data, :analysis]}
%{field: "data.status", in: ["active", "verified"]}
```

Returns `true` if field value is in the specified list.

### Combining Matchers

Multiple matchers are ANDed together:

```elixir
evidence_matchers: [
  %{field: "artifact_type", value: :analysis},
  %{field: "data.risk_level", exists: true},
  %{field: "confidence", min: 0.7}
]
# All three must match for evidence to satisfy the control
```

### Evidence Type Filtering

Controls also filter by evidence type:

```elixir
Control.new(
  evidence_types: [:analysis, :risk_score],  # Only these types considered
  evidence_matchers: [...]
)
```

---

## API Usage Patterns

### Pattern 1: Full Framework Evaluation

```elixir
defmodule MyApp.ComplianceService do
  def evaluate_investigation(investigation_id, framework \\ :nis2) do
    case PrismaticCompliance.evaluate_framework(investigation_id, framework) do
      {:ok, result} ->
        %{
          score: result.summary.compliance_score,
          status: determine_status(result),
          findings: format_findings(result.assessment.findings),
          gaps: PrismaticCompliance.Assessment.all_gaps(result.assessment)
        }

      {:error, reason} ->
        {:error, format_error(reason)}
    end
  end

  defp determine_status(%{summary: %{compliance_score: score}}) do
    cond do
      score >= 0.9 -> :compliant
      score >= 0.5 -> :partially_compliant
      true -> :non_compliant
    end
  end

  defp format_findings(findings) do
    Enum.map(findings, fn f ->
      %{
        requirement: f.requirement_id,
        status: f.status,
        confidence: f.confidence,
        gaps: f.gaps
      }
    end)
  end
end
```

### Pattern 2: Targeted Control Evaluation

```elixir
defmodule MyApp.SpecificChecks do
  @critical_controls ~w(NIS2-RM-001-C1 NIS2-SC-001-C1 ZKB-SAN-001-C1)

  def check_critical_controls(investigation_id, framework) do
    @critical_controls
    |> Enum.map(fn control_id ->
      case PrismaticCompliance.get_control_result(investigation_id, framework, control_id) do
        {:ok, result} -> {control_id, result}
        {:error, :control_not_found} -> nil
        {:error, reason} -> {control_id, {:error, reason}}
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Map.new()
  end
end
```

### Pattern 3: Batch Evaluation

```elixir
defmodule MyApp.BatchCompliance do
  def evaluate_batch(investigation_ids, framework, opts \\ []) do
    investigation_ids
    |> Task.async_stream(
      fn id ->
        {id, PrismaticCompliance.evaluate_framework(id, framework, opts)}
      end,
      max_concurrency: System.schedulers_online() * 2,
      timeout: 60_000
    )
    |> Enum.map(fn {:ok, result} -> result end)
    |> Enum.into(%{})
  end
end
```

### Pattern 4: Multi-Framework Evaluation

```elixir
defmodule MyApp.MultiFrameworkCompliance do
  @frameworks [:nis2, :zkb]

  def evaluate_all_frameworks(investigation_id) do
    @frameworks
    |> Enum.map(fn framework ->
      case PrismaticCompliance.evaluate_framework(investigation_id, framework) do
        {:ok, result} ->
          {framework, %{
            score: result.summary.compliance_score,
            compliant: result.summary.compliant,
            total: result.summary.total_requirements
          }}
        {:error, _} ->
          {framework, nil}
      end
    end)
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end
end
```

### Pattern 5: Compliance Dashboard Data

```elixir
defmodule MyApp.ComplianceDashboard do
  def get_dashboard_data(investigation_id, framework) do
    {:ok, result} = PrismaticCompliance.evaluate_framework(investigation_id, framework)
    assessment = result.assessment

    %{
      summary: result.summary,
      by_category: PrismaticCompliance.Assessment.findings_by_category(assessment),
      by_severity: PrismaticCompliance.Assessment.findings_by_severity(assessment),
      critical_gaps: get_critical_gaps(assessment),
      recommendations: PrismaticCompliance.Assessment.all_recommendations(assessment),
      evidence_summary: summarize_evidence(assessment)
    }
  end

  defp get_critical_gaps(assessment) do
    assessment.findings
    |> Enum.filter(&(&1.status == :non_compliant))
    |> Enum.filter(&(Map.get(&1.metadata, :priority) == :critical))
    |> Enum.flat_map(& &1.gaps)
  end

  defp summarize_evidence(assessment) do
    assessment.evidence
    |> Enum.group_by(& &1.evidence_type)
    |> Enum.map(fn {type, items} ->
      {type, %{
        count: length(items),
        avg_confidence: Enum.sum(Enum.map(items, & &1.confidence)) / length(items)
      }}
    end)
    |> Map.new()
  end
end
```

---

## Testing Strategies

### Unit Testing Controls

```elixir
defmodule PrismaticCompliance.Schema.ControlTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Schema.Control

  describe "satisfied_by?/2" do
    test "matches when evidence type and matchers match" do
      control = Control.new(
        id: "TEST-001",
        name: "Test",
        evidence_types: [:analysis],
        evidence_matchers: [
          %{field: "data.risk_level", exists: true}
        ]
      )

      evidence = [
        %{evidence_type: :analysis, data: %{risk_level: :high}, confidence: 0.9}
      ]

      assert Control.satisfied_by?(control, evidence)
    end

    test "does not match when evidence type wrong" do
      control = Control.new(
        id: "TEST-001",
        name: "Test",
        evidence_types: [:analysis],
        evidence_matchers: []
      )

      evidence = [
        %{evidence_type: :osint_data, data: %{}, confidence: 0.9}
      ]

      refute Control.satisfied_by?(control, evidence)
    end
  end
end
```

### Integration Testing with Mocks

```elixir
defmodule PrismaticCompliance.IntegrationTest do
  use ExUnit.Case, async: false

  import Mox

  setup :verify_on_exit!

  describe "evaluate_framework/3" do
    test "returns assessment for valid investigation" do
      expect(MockIRContext, :fetch_investigation_results, fn "inv-123" ->
        {:ok, sample_ir_results()}
      end)

      {:ok, result} = PrismaticCompliance.evaluate_framework(
        "inv-123",
        :nis2,
        ir_context: MockIRContext
      )

      assert result.framework_id == :nis2
      assert result.summary.compliance_score >= 0.0
      assert result.summary.compliance_score <= 1.0
    end

    test "returns error for unknown investigation" do
      expect(MockIRContext, :fetch_investigation_results, fn "unknown" ->
        {:error, :not_found}
      end)

      assert {:error, %PrismaticCompliance.Errors.IRContextError{}} =
        PrismaticCompliance.evaluate_framework(
          "unknown",
          :nis2,
          ir_context: MockIRContext
        )
    end
  end

  defp sample_ir_results do
    [
      %{
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        data: %{risk_level: :medium, risk_score: 0.55},
        confidence: 0.87
      }
    ]
  end
end
```

### Property-Based Testing

```elixir
defmodule PrismaticCompliance.PropertyTest do
  use ExUnit.Case
  use PropCheck

  alias PrismaticCompliance.Schema.{Control, Evidence}

  property "match_score is always between 0.0 and 1.0" do
    forall {control, evidence} <- {control_gen(), evidence_gen()} do
      score = Control.match_score(control, evidence)
      score >= 0.0 and score <= 1.0
    end
  end

  defp control_gen do
    let id <- non_empty(utf8()) do
      Control.new(
        id: id,
        name: "Generated Control",
        evidence_types: [:osint_data, :analysis],
        evidence_matchers: []
      )
    end
  end

  defp evidence_gen do
    %{
      evidence_type: oneof([:osint_data, :analysis, :risk_score]),
      data: %{},
      confidence: float(0.0, 1.0)
    }
  end
end
```

### Test Fixtures

```elixir
defmodule PrismaticCompliance.TestFixtures do
  @moduledoc """
  Test fixtures for PrismaticCompliance testing.
  """

  def sample_ir_results do
    [
      %{
        id: "ir-001",
        agent_id: "email-intelligence-specialist",
        artifact_type: :osint_data,
        data: %{
          breaches: [%{source: "example.com", date: "2024-01-01"}],
          reputation: %{score: 0.8}
        },
        confidence: 0.87,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "ir-002",
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        data: %{
          risk_level: :medium,
          risk_score: 0.55,
          risk_factors: ["data_breach", "public_exposure"]
        },
        confidence: 0.92,
        timestamp: DateTime.utc_now()
      }
    ]
  end

  def nis2_ir_results do
    sample_ir_results() ++ [
      %{
        id: "ir-003",
        agent_id: "threat-analyzer",
        artifact_type: :analysis,
        data: %{
          vulnerabilities: [%{cve: "CVE-2024-0001", severity: :high}],
          technical_security: %{score: 0.7}
        },
        confidence: 0.85,
        timestamp: DateTime.utc_now()
      }
    ]
  end

  def zkb_ir_results do
    [
      %{
        id: "ir-zkb-001",
        agent_id: "business-intelligence-agent",
        artifact_type: :osint_data,
        data: %{
          ico: "12345678",
          ico_valid: true,
          justice_registry: %{status: "active"},
          ownership_structure: %{owners: [%{name: "John Doe", share: 100}]},
          beneficial_owners: [%{name: "John Doe", share: 100}]
        },
        confidence: 0.95,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "ir-zkb-002",
        agent_id: "sanctions-screener",
        artifact_type: :verification,
        data: %{
          sanctions_status: :clear,
          eu_sanctions: :clear,
          pep_status: :not_pep
        },
        confidence: 0.98,
        timestamp: DateTime.utc_now()
      }
    ]
  end
end
```

---

## Production Deployment

### Configuration

```elixir
# config/prod.exs
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,
  evidence_confidence_threshold: 0.8,  # Higher threshold in prod
  partial_threshold: 0.4,
  compliant_threshold: 0.9
```

### Telemetry Setup

```elixir
# lib/my_app/telemetry.ex
defmodule MyApp.Telemetry do
  def setup do
    :telemetry.attach_many(
      "compliance-metrics",
      PrismaticCompliance.Telemetry.events(),
      &handle_event/4,
      nil
    )
  end

  defp handle_event([:compliance, :framework, :evaluated], measurements, metadata, _config) do
    :telemetry.execute(
      [:my_app, :compliance, :evaluation],
      %{
        duration_ms: measurements.duration,
        finding_count: measurements.finding_count
      },
      %{
        framework: metadata.framework_id,
        score: metadata.compliance_score,
        status: metadata.status
      }
    )
  end

  defp handle_event([:compliance, :control, :evaluated], measurements, metadata, _config) do
    # Log or metric for control evaluations
    Logger.debug("""
    Control evaluated: #{metadata.control_id}
    Status: #{metadata.status}
    Duration: #{measurements.duration}ms
    """)
  end

  defp handle_event([:compliance, :api, :called], measurements, metadata, _config) do
    # Track API usage
    if metadata.result == :error do
      Logger.warning("Compliance API error: #{metadata.function}")
    end
  end
end
```

### Health Checks

```elixir
defmodule MyApp.ComplianceHealth do
  def check do
    checks = [
      check_frameworks(),
      check_ir_context()
    ]

    if Enum.all?(checks, &match?({:ok, _}, &1)) do
      {:ok, "Compliance system healthy"}
    else
      errors = Enum.filter(checks, &match?({:error, _}, &1))
      {:error, errors}
    end
  end

  defp check_frameworks do
    frameworks = PrismaticCompliance.list_frameworks()
    if length(frameworks) > 0 do
      {:ok, "#{length(frameworks)} frameworks available"}
    else
      {:error, "No frameworks available"}
    end
  end

  defp check_ir_context do
    ir_context = Application.get_env(
      :prismatic_compliance,
      :ir_context,
      PrismaticCompliance.Behaviours.IRContext.Default
    )

    case ir_context.list_investigations(limit: 1) do
      {:ok, _} -> {:ok, "IR context accessible"}
      {:error, reason} -> {:error, "IR context error: #{inspect(reason)}"}
    end
  rescue
    e -> {:error, "IR context exception: #{inspect(e)}"}
  end
end
```

### Performance Optimization

```elixir
# Batch processing for large evaluations
defmodule MyApp.BatchEvaluator do
  @batch_size 10

  def evaluate_many(investigation_ids, framework) do
    investigation_ids
    |> Enum.chunk_every(@batch_size)
    |> Enum.flat_map(fn batch ->
      batch
      |> Task.async_stream(
        &PrismaticCompliance.evaluate_framework(&1, framework),
        max_concurrency: @batch_size,
        timeout: 60_000
      )
      |> Enum.map(fn {:ok, result} -> result end)
    end)
  end
end
```

---

## Czech Compliance Context

### NIS2 Implementation in Czech Republic

The Czech Republic implements NIS2 through:

- **Zakon o kyberneticke bezpecnosti** (Cybersecurity Act)
- **NUKIB** (National Cyber and Information Security Agency) oversight
- Sector-specific regulations

### ZKB Framework Details

ZKB (Zakladni Kontrola Bezpecnosti / Basic Security Check) covers:

#### Business Identity Verification

```elixir
# ICO (Company ID) validation
%Control{
  id: "ZKB-ICO-001-C1",
  evidence_matchers: [
    %{field: "data.ico", exists: true},
    %{field: "data.ico_valid", value: true}
  ]
}

# ARES Registry check
%Control{
  id: "ZKB-BR-001-C1",
  evidence_matchers: [
    %{field: "agent_id", contains: "business-intelligence"},
    %{field: "data.ico", exists: true}
  ]
}
```

#### Beneficial Ownership (UBO)

Per Czech AML Act requirements:

```elixir
# 25% threshold for UBO
%Control{
  id: "ZKB-BO-001-C2",
  name: "UBO Identification",
  description: "Identification of ultimate beneficial owners (>25%)",
  evidence_matchers: [
    %{field: "data.beneficial_owners", exists: true}
  ]
}
```

#### Sanctions Screening

Required checks:
- EU Consolidated Sanctions List
- UN Security Council Sanctions
- OFAC (for US nexus)
- Czech National Sanctions

```elixir
%Control{
  id: "ZKB-SAN-001-C1",
  evidence_matchers: [
    %{field: "data.sanctions_status", exists: true}
  ]
}
```

### Future Czech Frameworks

Planned additions:
- **DORA** - Digital Operational Resilience Act
- **NIS2-CZ** - Czech NIS2 implementation specifics
- **GDPR-CZ** - Czech GDPR implementation

---

## Runtime Context Management

### Overview

The compliance module includes three GenServer-based context managers for stateful compliance operations:

- **ComplianceContext** - Assessment lifecycle management
- **RiskContext** - Risk register and mitigation tracking
- **IncidentContext** - Incident lifecycle and resolution

### Quick Start with Context Modules

```elixir
# Start context GenServers (typically via Application supervision tree)
{:ok, incident_ctx} = PrismaticCompliance.IncidentContext.start_link(name: :incidents)
{:ok, risk_ctx} = PrismaticCompliance.RiskContext.start_link(name: :risks)
{:ok, compliance_ctx} = PrismaticCompliance.ComplianceContext.start_link(name: :compliance)
```

### Complete Compliance Workflow Example

```elixir
# 1. Create incident from detected security event
{:ok, incident} = IncidentContext.create_incident(:incidents, %{
  title: "Suspicious login attempts detected",
  description: "Multiple failed login attempts from unusual IP ranges",
  severity: :high,
  source: "security_monitoring"
})

# 2. Create associated risk
{:ok, risk} = RiskContext.create_risk(:risks, %{
  title: "Unauthorized Access Risk",
  description: "Risk of unauthorized system access",
  category: :security,
  likelihood: :possible,
  impact: :high
})

# 3. Link risk to incident
{:ok, _linked_risk} = RiskContext.link_to_incident(:risks, risk.id, incident.id)

# 4. Update risk status with assessment
{:ok, _assessed_risk} = RiskContext.update_risk_status(:risks, risk.id, :assessed, %{
  performed_by: "security_team",
  description: "Initial risk assessment completed"
})

# 5. Add mitigation action
{:ok, _risk_with_mitigation} = RiskContext.add_mitigation_action(:risks, risk.id, %{
  action: "Implement IP-based access controls",
  due_date: Date.add(Date.utc_today(), 7),
  assigned_to: "security_team"
})

# 6. Create compliance assessment
{:ok, assessment} = ComplianceContext.create_assessment(:compliance, %{
  name: "Q4 2025 NIS2 Assessment",
  framework_id: :nis2,
  target: "system-123",
  scope: "Full system assessment"
})

# 7. Link assessment to risk
{:ok, _linked_assessment} = ComplianceContext.link_to_risk(
  :compliance,
  assessment.id,
  risk.id
)

# 8. Execute compliance evaluation
ir_results = fetch_ir_results("system-123")
{:ok, _evaluated} = ComplianceContext.assess_compliance(
  :compliance,
  assessment.id,
  :nis2,
  ir_results
)

# 9. Complete and approve assessment
{:ok, _completed} = ComplianceContext.update_assessment_status(
  :compliance,
  assessment.id,
  :completed
)

{:ok, _approved} = ComplianceContext.update_assessment_status(
  :compliance,
  assessment.id,
  :approved
)
```

### State Machines

#### Incident States
```
:open → :investigating → :resolved → :closed
```

#### Risk States
```
:draft → :identified → :assessed → :mitigating → :monitored → :closed
```

#### Assessment States
```
:draft → :in_progress → :completed → :approved
                                   → :rejected
```

### Dashboard APIs

```elixir
# Get risk dashboard with statistics
{:ok, risk_dashboard} = RiskContext.get_risk_dashboard(:risks)
# => %{
#      total_risks: 15,
#      by_status: %{draft: 2, identified: 3, assessed: 5, ...},
#      by_category: %{security: 8, operational: 4, compliance: 3},
#      high_impact_count: 6,
#      recent_activity: [...]
#    }

# Get compliance dashboard
{:ok, compliance_dashboard} = ComplianceContext.get_compliance_dashboard(:compliance)
# => %{
#      summary: %{total_assessments: 10, compliant: 7, partial: 2, ...},
#      by_framework: %{nis2: 5, zkb: 5},
#      recent_assessments: [...],
#      findings_summary: %{critical: 3, high: 8, ...}
#    }

# List incidents with filtering
{:ok, incidents} = IncidentContext.list_incidents(:incidents,
  state: :open,
  severity: :high,
  sort_by: :created_at,
  sort_order: :desc,
  limit: 10
)
```

### Cross-Module Integration Tests

```elixir
defmodule MyApp.ComplianceIntegrationTest do
  use ExUnit.Case

  alias PrismaticCompliance.{IncidentContext, RiskContext, ComplianceContext}

  setup do
    test_id = System.unique_integer([:positive])

    {:ok, incident_ctx} = IncidentContext.start_link(name: :"incidents_#{test_id}")
    {:ok, risk_ctx} = RiskContext.start_link(name: :"risks_#{test_id}")
    {:ok, compliance_ctx} = ComplianceContext.start_link(name: :"compliance_#{test_id}")

    on_exit(fn ->
      GenServer.stop(incident_ctx, :normal, 1000)
      GenServer.stop(risk_ctx, :normal, 1000)
      GenServer.stop(compliance_ctx, :normal, 1000)
    end)

    %{
      incident_ctx: incident_ctx,
      risk_ctx: risk_ctx,
      compliance_ctx: compliance_ctx
    }
  end

  test "complete compliance workflow", ctx do
    # Create incident
    {:ok, incident} = IncidentContext.create_incident(ctx.incident_ctx, %{
      title: "Test Incident",
      severity: :medium
    })
    assert incident.state == :open

    # Create and link risk
    {:ok, risk} = RiskContext.create_risk(ctx.risk_ctx, %{
      title: "Test Risk",
      category: :operational
    })
    {:ok, linked_risk} = RiskContext.link_to_incident(ctx.risk_ctx, risk.id, incident.id)
    assert length(linked_risk.linked_incidents) == 1

    # Create assessment and link to risk
    {:ok, assessment} = ComplianceContext.create_assessment(ctx.compliance_ctx, %{
      name: "Test Assessment",
      framework_id: :nis2,
      target: "test-target"
    })
    {:ok, linked_assessment} = ComplianceContext.link_to_risk(
      ctx.compliance_ctx,
      assessment.id,
      risk.id
    )
    assert length(linked_assessment.linked_risks) == 1
  end
end
```

### Configuration Options

```elixir
# IncidentContext options
IncidentContext.start_link(
  name: :incidents,
  max_incidents: 1000,           # Maximum incidents in memory
  auto_cleanup_hours: 24         # Hours after which resolved incidents are archived
)

# RiskContext options
RiskContext.start_link(
  name: :risks,
  max_risks: 500                 # Maximum risks in memory
)

# ComplianceContext options
ComplianceContext.start_link(
  name: :compliance,
  max_assessments: 200,          # Maximum assessments in memory
  ir_context: MyApp.IRContext    # Custom IR context implementation
)
```

---

## Additional Resources

- [API Documentation](API.md)
- [Architecture Guide](ARCHITECTURE.md)
- [Main README](../README.md)
- [Platform CLAUDE.md](../../../CLAUDE.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
