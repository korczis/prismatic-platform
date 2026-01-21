# Prismatic Compliance

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Compliance Framework Mapping for IR/PVM Investigation Results**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Investigation engine

---

PrismaticCompliance provides automated compliance assessment by mapping OSINT investigation results from the IR/PVM system to regulatory frameworks such as NIS2 (EU Cybersecurity Directive) and ZKB (Czech Business Due Diligence).

## Table of Contents

- [Overview](#overview)
- [Quick Start](#quick-start)
- [Core Concepts](#core-concepts)
- [Supported Frameworks](#supported-frameworks)
- [API Reference](#api-reference)
- [Configuration](#configuration)
- [Integration with IR/PVM](#integration-with-irpvm)
- [Extending the Framework](#extending-the-framework)
- [Production Deployment](#production-deployment)
- [Troubleshooting](#troubleshooting)

## Overview

### Problem Statement

Organizations conducting OSINT investigations need to assess whether their targets meet compliance requirements from various regulatory frameworks. Manually mapping investigation results to compliance controls is time-consuming, error-prone, and inconsistent.

### Solution

PrismaticCompliance automates this mapping by:

1. **Extracting evidence** from IR/PVM investigation results
2. **Matching evidence** against declarative compliance controls
3. **Generating findings** with compliance status, gaps, and recommendations
4. **Producing reports** for compliance officers and auditors

### Key Features

- **Read-only integration** - No modifications to existing IR/PVM code
- **Declarative controls** - Define compliance rules as data, not code
- **Extensible frameworks** - Add new compliance frameworks easily
- **Behaviour-based testing** - Mock IR context for reliable tests
- **Rich telemetry** - Built-in observability for production monitoring
- **Czech compliance focus** - Native support for NIS2 and ZKB requirements

## Quick Start

### Basic Usage

```elixir
# Evaluate an investigation against NIS2
{:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)

# Check compliance score
result.summary.compliance_score
#=> 0.72

# View findings
result.assessment.findings
|> Enum.filter(&(&1.status == :non_compliant))
|> Enum.map(& &1.requirement_id)
#=> ["NIS2-RM-001", "NIS2-SC-001"]
```

### Full Evaluation Workflow

```elixir
# 1. Evaluate framework
{:ok, evaluation} = PrismaticCompliance.evaluate_framework(
  "investigation-12345",
  :nis2,
  confidence_threshold: 0.75
)

# 2. Get summary statistics
summary = evaluation.summary
IO.puts("Compliance Score: #{summary.compliance_score * 100}%")
IO.puts("Compliant: #{summary.compliant}/#{summary.total_requirements}")
IO.puts("Non-compliant: #{summary.non_compliant}")

# 3. List specific findings
{:ok, critical_findings} = PrismaticCompliance.list_findings(
  "investigation-12345",
  :nis2,
  status: :non_compliant,
  priority: :critical
)

# 4. Get details for a specific control
{:ok, control_result} = PrismaticCompliance.get_control_result(
  "investigation-12345",
  :nis2,
  "NIS2-RM-001-C1"
)

IO.puts("Control Status: #{control_result.status}")
IO.puts("Confidence: #{control_result.confidence}")
IO.puts("Gaps: #{inspect(control_result.gaps)}")
```

### Working with ZKB (Czech Due Diligence)

```elixir
# Evaluate Czech business compliance
{:ok, zkb_result} = PrismaticCompliance.evaluate_framework("ico-12345678", :zkb)

# Check beneficial ownership compliance
{:ok, bo_result} = PrismaticCompliance.get_control_result(
  "ico-12345678",
  :zkb,
  "ZKB-BO-001-C1"
)

# Check sanctions screening
{:ok, sanctions_result} = PrismaticCompliance.get_control_result(
  "ico-12345678",
  :zkb,
  "ZKB-SAN-001-C1"
)
```

## Core Concepts

### Architecture

```
+-------------------+     +-------------------+     +-------------------+
|   IR/PVM System   | --> |  PrismaticCompliance | --> |   Assessment    |
|  (Investigation   |     |  (Read-only)      |     |   (Findings +    |
|   Results)        |     |                   |     |    Evidence)     |
+-------------------+     +-------------------+     +-------------------+
        |                         |                         |
        v                         v                         v
+-------------------+     +-------------------+     +-------------------+
|  Evidence Items   |     |  Framework        |     |  Compliance       |
|  (OSINT, Risk,    |     |  (NIS2, ZKB,      |     |  Report           |
|   Analysis)       |     |   ISO27001)       |     |  (PDF, JSON)      |
+-------------------+     +-------------------+     +-------------------+
```

### Data Flow

1. **IRContext** fetches investigation results from IR/PVM
2. **EvidenceExtractor** normalizes IR results into Evidence structs
3. **ControlMatcher** evaluates evidence against Framework controls
4. **Assessment** aggregates findings with compliance status
5. **ReportGenerator** produces human-readable reports

### Key Schemas

#### Framework

Represents a compliance framework (NIS2, ZKB):

```elixir
%Framework{
  id: :nis2,
  name: "NIS2 Directive",
  version: "2.0.0",
  authority: "European Union",
  effective_date: ~D[2024-10-17],
  requirements: [%Requirement{}, ...]
}
```

#### Requirement

A single compliance requirement:

```elixir
%Requirement{
  id: "NIS2-RM-001",
  name: "Risk Analysis and Information System Security",
  category: "Risk Management",
  priority: :critical,
  controls: [%Control{}, ...],
  references: ["Article 21(2)(a)"]
}
```

#### Control

Declarative assessment rule:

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

#### Evidence

Normalized data from IR results:

```elixir
%Evidence{
  id: "ev-001",
  source_id: "ir-result-123",
  evidence_type: :analysis,
  data: %{risk_level: :medium, risk_score: 0.55},
  confidence: 0.87,
  agent_id: "risk-intelligence-commander"
}
```

#### Finding

Compliance assessment result:

```elixir
%Finding{
  id: "find-001",
  requirement_id: "NIS2-RM-001",
  status: :partial,  # :compliant | :partial | :non_compliant | :not_assessed
  confidence: 0.75,
  supporting_evidence: [%Evidence{}, ...],
  gaps: ["Missing documented risk assessment procedure"],
  recommendations: ["Implement formal risk assessment process"]
}
```

### Compliance Status Values

| Status | Score Range | Description |
|--------|-------------|-------------|
| `:compliant` | >= 0.9 | All required controls satisfied |
| `:partial` | 0.3 - 0.9 | Some controls satisfied |
| `:non_compliant` | < 0.3 | Controls not satisfied |
| `:not_assessed` | N/A | Insufficient evidence |

## Supported Frameworks

### NIS2 Directive (`:nis2`)

EU Network and Information Security Directive 2 (Directive (EU) 2022/2555)

**Scope**: Essential and important entities in the EU

**Categories**:
- Risk Management (Article 21.2.a)
- Incident Handling (Article 21.2.b)
- Business Continuity (Article 21.2.c)
- Supply Chain Security (Article 21.2.d)
- Network Security (Article 21.2.e)
- Vulnerability Management (Article 21.2.f)
- Security Assessment (Article 21.2.g)
- Cryptography (Article 21.2.h)
- Access Control (Article 21.2.i)
- Asset Management (Article 21.2.i)
- Incident Reporting (Article 23)
- Governance (Article 20)
- Awareness Training (Article 21.2.j)

**Key Requirements**: 13 requirements, 18 controls

### ZKB Czech Due Diligence (`:zkb`)

Czech business compliance requirements for AML/KYC

**Scope**: Financial services, business services in Czech Republic

**Categories**:
- Business Identity (ICO, ARES, Justice Registry)
- Beneficial Ownership (UBO identification)
- AML/KYC (Sanctions, PEP, Adverse Media)
- Risk Assessment
- Ongoing Monitoring

**Key Requirements**: 10 requirements, 15 controls

**Legal References**:
- Czech AML Act (Act No. 253/2008 Coll.)
- EU AML Directives (AMLD4, AMLD5, AMLD6)

## API Reference

### High-Level API

#### `evaluate_framework/3`

Complete framework evaluation:

```elixir
@spec evaluate_framework(target, framework_id, opts) ::
        {:ok, evaluation_result} | {:error, term}

# Options:
# - :confidence_threshold - Minimum evidence confidence (default: 0.7)
# - :include_partial - Include partial matches (default: true)
# - :ir_context - Custom IRContext module
# - :timeout - Evaluation timeout in ms (default: 30_000)

{:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)
```

#### `list_findings/3`

List findings with filters:

```elixir
@spec list_findings(target, framework_id, opts) ::
        {:ok, [Finding.t()]} | {:error, term}

# Options:
# - :status - Filter by status
# - :category - Filter by requirement category
# - :priority - Filter by requirement priority

{:ok, findings} = PrismaticCompliance.list_findings("inv-123", :nis2,
  status: :non_compliant,
  category: "Risk Management"
)
```

#### `get_control_result/4`

Get specific control result:

```elixir
@spec get_control_result(target, framework_id, control_id, opts) ::
        {:ok, control_result} | {:error, term}

{:ok, result} = PrismaticCompliance.get_control_result(
  "inv-123",
  :nis2,
  "NIS2-RM-001-C1"
)
```

### Core Assessment API

#### `assess/3`

Direct assessment without IR fetch:

```elixir
@spec assess(ir_results, framework_id, opts) ::
        {:ok, Assessment.t()} | {:error, term}

{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2,
  confidence_threshold: 0.85
)
```

#### `summarize/1`

Get summary statistics:

```elixir
@spec summarize(Assessment.t()) :: map()

summary = PrismaticCompliance.summarize(assessment)
# => %{
#   framework: :nis2,
#   total_requirements: 13,
#   compliant: 8,
#   non_compliant: 2,
#   partial: 2,
#   not_assessed: 1,
#   compliance_score: 0.72
# }
```

### Framework Management

```elixir
# List available frameworks
PrismaticCompliance.list_frameworks()
#=> [:nis2, :zkb]

# Load framework definition
{:ok, framework} = PrismaticCompliance.load_framework(:nis2)

# Find requirement
{:ok, req} = PrismaticCompliance.Schema.Framework.find_requirement(
  framework,
  "NIS2-RM-001"
)

# Group by category
categories = PrismaticCompliance.Schema.Framework.group_by_category(framework)
```

## Configuration

### Application Configuration

```elixir
# config/config.exs
config :prismatic_compliance,
  # Default IR context implementation
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,

  # Default framework for operations
  default_framework: :nis2,

  # Minimum evidence confidence threshold
  evidence_confidence_threshold: 0.7,

  # Control evaluation thresholds
  partial_threshold: 0.3,
  compliant_threshold: 0.9
```

### Environment-Specific Configuration

```elixir
# config/dev.exs
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Mock

# config/prod.exs
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,
  evidence_confidence_threshold: 0.8
```

### Runtime Configuration

```elixir
# Override at runtime
{:ok, result} = PrismaticCompliance.evaluate_framework(
  "inv-123",
  :nis2,
  ir_context: MyApp.CustomIRContext,
  confidence_threshold: 0.9
)
```

## Integration with IR/PVM

### IRContext Behaviour

The `IRContext` behaviour abstracts IR/PVM data access:

```elixir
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
```

### Expected IR Result Structure

```elixir
%{
  agent_id: "email-intelligence-specialist",
  artifact_type: :osint_data,  # or :analysis, :risk_score, :verification
  data: %{
    # Agent-specific data
    breaches: [...],
    reputation: %{score: 0.8}
  },
  confidence: 0.87,
  timestamp: ~U[2025-01-15 10:30:00Z]
}
```

### Implementing Custom IRContext

```elixir
defmodule MyApp.CustomIRContext do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  def fetch_investigation_results(investigation_id) do
    case MyApp.Investigations.get_results(investigation_id) do
      nil -> {:error, :not_found}
      results -> {:ok, normalize_results(results)}
    end
  end

  @impl true
  def fetch_case(case_id) do
    case MyApp.Cases.get(case_id) do
      nil -> {:error, :not_found}
      case_data -> {:ok, case_data}
    end
  end

  @impl true
  def fetch_run(run_id) do
    case MyApp.Runs.get(run_id) do
      nil -> {:error, :not_found}
      run_data -> {:ok, run_data}
    end
  end

  defp normalize_results(results) do
    Enum.map(results, fn result ->
      %{
        agent_id: result.agent_name,
        artifact_type: result.type,
        data: result.payload,
        confidence: result.score,
        timestamp: result.created_at
      }
    end)
  end
end
```

## Extending the Framework

### Adding a New Compliance Framework

See the detailed guide in [docs/DEVELOPER_GUIDE.md](docs/DEVELOPER_GUIDE.md#adding-new-frameworks).

**Quick Overview**:

1. Create framework module in `lib/prismatic_compliance/frameworks/`:

```elixir
defmodule PrismaticCompliance.Frameworks.ISO27001 do
  alias PrismaticCompliance.Schema.{Framework, Requirement, Control}

  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :iso27001,
      name: "ISO/IEC 27001:2022",
      version: "2022",
      description: "Information security management systems",
      authority: "ISO",
      effective_date: ~D[2022-10-25],
      requirements: requirements()
    )
  end

  defp requirements do
    [
      access_control_requirement(),
      cryptography_requirement(),
      # ... more requirements
    ]
  end

  defp access_control_requirement do
    Requirement.new(
      id: "ISO27001-A5",
      name: "Access Control",
      category: "A.5 Organizational Controls",
      priority: :high,
      controls: [
        Control.new(
          id: "ISO27001-A5-C1",
          name: "Access Control Policy",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.access_control", exists: true}
          ]
        )
      ]
    )
  end
end
```

2. Register in `Framework.load/1` and `Framework.list_all/0`

3. Add tests

### Adding Custom Controls

Controls are defined declaratively using evidence matchers:

```elixir
Control.new(
  id: "CUSTOM-001-C1",
  name: "Custom Control",
  description: "Example custom control",
  evidence_types: [:osint_data, :analysis],
  evidence_matchers: [
    # Field exists
    %{field: "data.custom_field", exists: true},

    # Exact value match
    %{field: "status", value: :verified},

    # Numeric range
    %{field: "confidence", min: 0.8},
    %{field: "risk_score", max: 0.3},

    # String contains
    %{field: "agent_id", contains: "risk"},

    # Value in list
    %{field: "type", in: [:a, :b, :c]}
  ],
  weight: 1.0,
  automation_level: :fully_automated
)
```

## Production Deployment

### Health Checks

```elixir
# Check framework availability
case PrismaticCompliance.load_framework(:nis2) do
  {:ok, _} -> :ok
  {:error, reason} -> {:error, "Framework unavailable: #{reason}"}
end

# Verify IR context connectivity
ir_context = Application.get_env(:prismatic_compliance, :ir_context)
case ir_context.list_investigations(limit: 1) do
  {:ok, _} -> :ok
  {:error, reason} -> {:error, "IR context unavailable: #{reason}"}
end
```

### Telemetry Integration

Attach handlers for observability:

```elixir
# In application startup
:telemetry.attach_many(
  "compliance-metrics",
  PrismaticCompliance.Telemetry.events(),
  &MyApp.TelemetryHandler.handle_event/4,
  %{}
)
```

Emitted events:
- `[:compliance, :framework, :evaluated]` - Framework evaluation completed
- `[:compliance, :control, :evaluated]` - Control evaluation completed
- `[:compliance, :api, :called]` - API function called

### Performance Considerations

1. **Evidence caching**: Cache frequently-used investigation results
2. **Parallel evaluation**: Controls are evaluated concurrently
3. **Confidence filtering**: Higher thresholds reduce processing
4. **Framework caching**: Frameworks are cached in Registry

### Recommended Timeouts

```elixir
# Large investigations
{:ok, result} = PrismaticCompliance.evaluate_framework(
  "large-investigation",
  :nis2,
  timeout: 60_000  # 60 seconds
)
```

## Troubleshooting

### Common Issues

#### "Unknown framework 'xxx'"

**Cause**: Requested framework is not registered.

**Solution**: Check available frameworks with `PrismaticCompliance.list_frameworks/0`.

#### "IR/PVM fetch failed"

**Cause**: IRContext cannot retrieve investigation results.

**Solutions**:
1. Verify investigation ID exists
2. Check IRContext configuration
3. Ensure IR/PVM service is accessible

#### Low compliance scores despite evidence

**Causes**:
1. Evidence confidence below threshold
2. Evidence types don't match controls
3. Evidence matchers not matching

**Debug**:
```elixir
# Check evidence extraction
{:ok, evidence} = PrismaticCompliance.Mapping.EvidenceExtractor.extract(
  ir_results,
  include_low_confidence: true
)

# Check control matching details
details = PrismaticCompliance.Mapping.ControlMatcher.match_details(
  requirement,
  evidence
)
IO.inspect(details, label: "Match Details")
```

#### All findings are `:not_assessed`

**Cause**: No evidence matches any controls.

**Solutions**:
1. Lower confidence threshold
2. Verify IR results have required fields
3. Check evidence_types match

### Debug Mode

```elixir
# Enable debug logging
Logger.configure(level: :debug)

# Detailed evaluation
{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

# Inspect evidence
assessment.evidence
|> Enum.group_by(& &1.evidence_type)
|> IO.inspect(label: "Evidence by Type")

# Inspect findings
assessment.findings
|> Enum.map(&{&1.requirement_id, &1.status, &1.confidence})
|> IO.inspect(label: "Finding Summary")
```

## Links

- [Developer Guide](docs/DEVELOPER_GUIDE.md) - Detailed development documentation
- [API Documentation](docs/API.md) - Complete API reference
- [Architecture Guide](docs/ARCHITECTURE.md) - System architecture details
- [Main CLAUDE.md](../../CLAUDE.md) - Platform documentation
- [IR/PVM Documentation](../prismatic_ir_pvm/README.md) - IR/PVM integration

## License

Copyright (c) 2025 Prismatic Platform. All rights reserved.
