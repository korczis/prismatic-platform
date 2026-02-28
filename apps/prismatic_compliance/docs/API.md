# API Documentation - PrismaticCompliance

Complete API reference for PrismaticCompliance module functions, types, and schemas.

## Table of Contents

- [Main Module](#main-module-prismaticompliance)
- [Assessment Module](#assessment-module)
- [Schema Modules](#schema-modules)
- [Mapping Modules](#mapping-modules)
- [Engine Modules](#engine-modules)
- [Error Types](#error-types)
- [Telemetry Events](#telemetry-events)
- [Types Reference](#types-reference)

---

## Main Module: PrismaticCompliance

The primary API for compliance framework evaluation.

### Types

```elixir
@type framework_id :: :nis2 | :zkb | atom()
@type target :: String.t() | binary()
@type ir_results :: [map()]
@type assessment_opts :: keyword()
@type control_id :: String.t()

@type evaluation_result :: %{
  framework_id: framework_id(),
  target: target(),
  assessment: Assessment.t(),
  summary: map(),
  evaluated_at: DateTime.t()
}

@type control_result :: %{
  control_id: control_id(),
  status: Finding.status(),
  score: float(),
  confidence: float(),
  evidence: [map()],
  gaps: [String.t()],
  evaluated_at: DateTime.t()
}
```

### Functions

#### `evaluate_framework/3`

Evaluates all controls in a framework against a target.

```elixir
@spec evaluate_framework(target(), framework_id(), assessment_opts()) ::
        {:ok, evaluation_result()} | {:error, term()}

def evaluate_framework(target, framework, opts \\ [])
```

**Parameters:**
- `target` - Target identifier (investigation ID, case ID, etc.)
- `framework` - Framework ID (`:nis2`, `:zkb`, etc.)
- `opts` - Evaluation options

**Options:**
| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `:confidence_threshold` | `float()` | `0.7` | Minimum evidence confidence |
| `:include_partial` | `boolean()` | `true` | Include partial matches |
| `:ir_context` | `module()` | from config | Custom IRContext module |
| `:timeout` | `integer()` | `30_000` | Evaluation timeout (ms) |

**Returns:**
- `{:ok, evaluation_result}` - Successful evaluation
- `{:error, %InvalidTargetError{}}` - Target is invalid
- `{:error, %UnknownFrameworkError{}}` - Framework not found
- `{:error, %IRContextError{}}` - Failed to fetch IR results

**Telemetry:**
Emits `[:compliance, :framework, :evaluated]`

**Example:**
```elixir
{:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)
result.summary.compliance_score
#=> 0.72

{:ok, result} = PrismaticCompliance.evaluate_framework(
  "inv-456",
  :zkb,
  confidence_threshold: 0.85,
  timeout: 60_000
)
```

---

#### `list_findings/3`

Lists all findings for a target/framework combination.

```elixir
@spec list_findings(target(), framework_id(), keyword()) ::
        {:ok, [Finding.t()]} | {:error, term()}

def list_findings(target, framework, opts \\ [])
```

**Parameters:**
- `target` - Target identifier
- `framework` - Framework ID
- `opts` - Query options

**Options:**
| Option | Type | Description |
|--------|------|-------------|
| `:status` | `atom()` | Filter by status (`:compliant`, `:partial`, `:non_compliant`, `:not_assessed`) |
| `:category` | `String.t()` | Filter by requirement category |
| `:priority` | `atom()` | Filter by requirement priority |
| `:confidence_threshold` | `float()` | Minimum evidence confidence |

**Returns:**
- `{:ok, [Finding.t()]}` - List of findings
- `{:error, reason}` - Evaluation failed

**Telemetry:**
Emits `[:compliance, :api, :called]` with function `:list_findings`

**Example:**
```elixir
{:ok, findings} = PrismaticCompliance.list_findings("inv-123", :nis2)

{:ok, non_compliant} = PrismaticCompliance.list_findings(
  "inv-123",
  :nis2,
  status: :non_compliant
)

{:ok, security_findings} = PrismaticCompliance.list_findings(
  "inv-123",
  :nis2,
  category: "Security Measures"
)
```

---

#### `get_control_result/4`

Gets the result for a specific control.

```elixir
@spec get_control_result(target(), framework_id(), control_id(), keyword()) ::
        {:ok, control_result()} | {:error, term()}

def get_control_result(target, framework, control_id, opts \\ [])
```

**Parameters:**
- `target` - Target identifier
- `framework` - Framework ID
- `control_id` - Control identifier (e.g., `"NIS2-RM-001-C1"`)
- `opts` - Evaluation options

**Returns:**
- `{:ok, control_result}` - Control evaluation result
- `{:error, :control_not_found}` - Control ID not found
- `{:error, reason}` - Evaluation failed

**Telemetry:**
Emits `[:compliance, :control, :evaluated]`

**Example:**
```elixir
{:ok, result} = PrismaticCompliance.get_control_result(
  "inv-123",
  :nis2,
  "NIS2-RM-001-C1"
)

result.status
#=> :compliant

result.score
#=> 0.95

result.gaps
#=> []
```

---

#### `assess/3`

Assesses IR/PVM investigation results against a compliance framework.

```elixir
@spec assess(ir_results(), framework_id(), assessment_opts()) ::
        {:ok, Assessment.t()} | {:error, term()}

def assess(ir_results, framework_id, opts \\ [])
```

**Parameters:**
- `ir_results` - List of IR result maps
- `framework_id` - Framework ID
- `opts` - Assessment options

**Options:**
| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `:confidence_threshold` | `float()` | `0.7` | Minimum confidence |
| `:include_partial` | `boolean()` | `true` | Include partial matches |
| `:validate_evidence` | `boolean()` | `true` | Validate evidence schemas |

**Returns:**
- `{:ok, Assessment.t()}` - Assessment result
- `{:error, reason}` - Assessment failed

**Example:**
```elixir
ir_results = [
  %{
    agent_id: "risk-commander",
    artifact_type: :analysis,
    data: %{risk_level: :medium},
    confidence: 0.87
  }
]

{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)
```

---

#### `list_frameworks/0`

Lists all available compliance frameworks.

```elixir
@spec list_frameworks() :: [framework_id()]

def list_frameworks()
```

**Returns:**
- `[atom()]` - List of framework IDs

**Example:**
```elixir
PrismaticCompliance.list_frameworks()
#=> [:nis2, :zkb]
```

---

#### `load_framework/1`

Loads a specific compliance framework by ID.

```elixir
@spec load_framework(framework_id()) :: {:ok, Framework.t()} | {:error, :not_found}

def load_framework(framework_id)
```

**Parameters:**
- `framework_id` - Framework ID atom

**Returns:**
- `{:ok, Framework.t()}` - Framework definition
- `{:error, :not_found}` - Framework not found

**Example:**
```elixir
{:ok, framework} = PrismaticCompliance.load_framework(:nis2)
framework.name
#=> "NIS2 Directive"
```

---

#### `summarize/1`

Returns summary statistics for an assessment.

```elixir
@spec summarize(Assessment.t()) :: map()

def summarize(%Assessment{} = assessment)
```

**Parameters:**
- `assessment` - Assessment struct

**Returns:**
```elixir
%{
  framework: atom(),
  framework_name: String.t(),
  total_requirements: integer(),
  compliant: integer(),
  non_compliant: integer(),
  partial: integer(),
  not_assessed: integer(),
  compliance_score: float(),
  assessed_at: DateTime.t()
}
```

**Example:**
```elixir
summary = PrismaticCompliance.summarize(assessment)
#=> %{
#     framework: :nis2,
#     total_requirements: 13,
#     compliant: 8,
#     non_compliant: 2,
#     partial: 2,
#     not_assessed: 1,
#     compliance_score: 0.72
#   }
```

---

#### `validate_ir_results/1`

Validates that IR results have the required structure for compliance mapping.

```elixir
@spec validate_ir_results(ir_results()) :: :ok | {:error, [String.t()]}

def validate_ir_results(ir_results)
```

**Parameters:**
- `ir_results` - List of IR result maps

**Returns:**
- `:ok` - Valid structure
- `{:error, errors}` - List of validation errors

**Example:**
```elixir
:ok = PrismaticCompliance.validate_ir_results(valid_results)

{:error, errors} = PrismaticCompliance.validate_ir_results(invalid_results)
#=> {:error, ["Result 0: missing required field artifact_type"]}
```

---

## Assessment Module

`PrismaticCompliance.Assessment` - Assessment result container.

### Types

```elixir
@type t :: %Assessment{
  id: String.t(),
  framework: Framework.t(),
  findings: [Finding.t()],
  evidence: [Evidence.t()],
  assessed_at: DateTime.t(),
  options: keyword(),
  metadata: map()
}
```

### Functions

#### `new/4`

Creates a new Assessment struct.

```elixir
@spec new(Framework.t(), [Finding.t()], [Evidence.t()], keyword()) :: t()
```

---

#### `findings_by_status/2`

Returns findings filtered by status.

```elixir
@spec findings_by_status(t(), Finding.status()) :: [Finding.t()]

Assessment.findings_by_status(assessment, :non_compliant)
#=> [%Finding{status: :non_compliant, ...}]
```

---

#### `overall_status/1`

Returns the overall compliance status.

```elixir
@spec overall_status(t()) :: Finding.status()

Assessment.overall_status(assessment)
#=> :partial
```

Returns:
- `:compliant` - All requirements compliant
- `:partial` - Some non-compliant or partial
- `:non_compliant` - Critical requirements non-compliant
- `:not_assessed` - No findings

---

#### `compliance_score/1`

Calculates the overall compliance score (0.0 - 1.0).

```elixir
@spec compliance_score(t()) :: float()

Assessment.compliance_score(assessment)
#=> 0.72
```

---

#### `all_gaps/1`

Returns all identified gaps across findings.

```elixir
@spec all_gaps(t()) :: [String.t()]

Assessment.all_gaps(assessment)
#=> ["Missing documentation", "Incomplete process"]
```

---

#### `all_recommendations/1`

Returns all recommendations across findings.

```elixir
@spec all_recommendations(t()) :: [String.t()]

Assessment.all_recommendations(assessment)
#=> ["Implement risk assessment", "Document procedures"]
```

---

#### `findings_by_category/1`

Groups findings by requirement category.

```elixir
@spec findings_by_category(t()) :: %{String.t() => [Finding.t()]}

Assessment.findings_by_category(assessment)
#=> %{
#     "Security Measures" => [%Finding{...}],
#     "Incident Reporting" => [%Finding{...}]
#   }
```

---

#### `findings_by_severity/1`

Returns findings sorted by severity (most severe first).

```elixir
@spec findings_by_severity(t()) :: [Finding.t()]
```

---

#### `summary/1`

Returns a summary map of the assessment.

```elixir
@spec summary(t()) :: map()
```

---

## Schema Modules

### Framework (`PrismaticCompliance.Schema.Framework`)

```elixir
@type t :: %Framework{
  id: atom(),
  name: String.t(),
  version: String.t(),
  description: String.t() | nil,
  authority: String.t() | nil,
  effective_date: Date.t() | nil,
  requirements: [Requirement.t()],
  metadata: map()
}
```

#### Functions

- `new(keyword())` - Create new Framework
- `list_all()` - List all framework IDs
- `load(atom())` - Load framework by ID
- `requirement_count(t())` - Count requirements
- `find_requirement(t(), String.t())` - Find requirement by ID
- `group_by_category(t())` - Group requirements by category

---

### Requirement (`PrismaticCompliance.Schema.Requirement`)

```elixir
@type priority :: :critical | :high | :medium | :low

@type t :: %Requirement{
  id: String.t(),
  name: String.t(),
  description: String.t() | nil,
  category: String.t(),
  priority: priority(),
  controls: [Control.t()],
  references: [String.t()] | nil,
  metadata: map()
}
```

#### Functions

- `new(keyword())` - Create new Requirement
- `control_count(t())` - Count controls
- `has_satisfied_control?(t(), [map()])` - Check if any control satisfied
- `satisfied_controls(t(), [map()])` - Get satisfied controls
- `compliance_score(t(), [map()])` - Calculate compliance score

---

### Control (`PrismaticCompliance.Schema.Control`)

```elixir
@type evidence_type :: :osint_data | :analysis | :risk_score | :verification | :documentation
@type automation_level :: :fully_automated | :semi_automated | :manual
@type evidence_matcher :: map()

@type t :: %Control{
  id: String.t(),
  name: String.t(),
  description: String.t() | nil,
  evidence_types: [evidence_type()],
  evidence_matchers: [evidence_matcher()],
  weight: float(),
  automation_level: automation_level(),
  metadata: map()
}
```

#### Functions

- `new(keyword())` - Create new Control
- `satisfied_by?(t(), [map()])` - Check if evidence satisfies control
- `matching_evidence(t(), [map()])` - Get matching evidence items
- `match_score(t(), map())` - Calculate match score (0.0-1.0)
- `automatable?(t())` - Check if fully automatable

---

### Evidence (`PrismaticCompliance.Schema.Evidence`)

```elixir
@type evidence_type :: :osint_data | :analysis | :risk_score | :verification | :documentation

@type t :: %Evidence{
  id: String.t(),
  source_id: String.t(),
  evidence_type: evidence_type(),
  data: map(),
  confidence: float(),
  agent_id: String.t() | nil,
  timestamp: DateTime.t() | nil,
  metadata: map()
}
```

#### Functions

- `new(keyword())` - Create new Evidence
- `from_ir_result(map())` - Create from IR result
- `meets_confidence_threshold?(t(), float())` - Check threshold
- `from_agent?(t(), String.t())` - Check agent source
- `get_data_field(t(), String.t())` - Get nested field
- `compare_timestamp(t(), t())` - Compare for sorting

---

### Finding (`PrismaticCompliance.Schema.Finding`)

```elixir
@type status :: :compliant | :partial | :non_compliant | :not_assessed

@type t :: %Finding{
  id: String.t(),
  requirement_id: String.t(),
  requirement_name: String.t() | nil,
  status: status(),
  confidence: float(),
  supporting_evidence: [Evidence.t()],
  gaps: [String.t()],
  recommendations: [String.t()],
  assessed_at: DateTime.t() | nil,
  metadata: map()
}
```

#### Functions

- `new(keyword())` - Create new Finding
- `compliant(String.t(), [Evidence.t()], keyword())` - Create compliant finding
- `non_compliant(String.t(), keyword())` - Create non-compliant finding
- `partial(String.t(), [Evidence.t()], keyword())` - Create partial finding
- `not_assessed(String.t(), keyword())` - Create not-assessed finding
- `compliant?(t())` - Check if compliant
- `non_compliant?(t())` - Check if non-compliant
- `evidence_count(t())` - Count evidence items
- `gap_count(t())` - Count gaps
- `severity_score(t())` - Calculate severity (0.0-1.0)

---

## Mapping Modules

### EvidenceExtractor (`PrismaticCompliance.Mapping.EvidenceExtractor`)

Extracts and normalizes evidence from IR/PVM results.

#### Functions

```elixir
@spec extract([map()], keyword()) :: {:ok, [Evidence.t()]} | {:error, term()}

EvidenceExtractor.extract(ir_results, confidence_threshold: 0.8)
```

**Options:**
| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `:confidence_threshold` | `float()` | `0.7` | Minimum confidence |
| `:include_low_confidence` | `boolean()` | `false` | Include all evidence |
| `:evidence_types` | `[atom()]` | all | Filter by types |
| `:agent_ids` | `[String.t()]` | all | Filter by agents |

---

```elixir
@spec extract_single(map()) :: Evidence.t() | nil

EvidenceExtractor.extract_single(ir_result)
```

---

```elixir
@spec group_by_type([Evidence.t()]) :: %{atom() => [Evidence.t()]}

EvidenceExtractor.group_by_type(evidence_list)
#=> %{osint_data: [...], analysis: [...]}
```

---

```elixir
@spec group_by_agent([Evidence.t()]) :: %{String.t() => [Evidence.t()]}

EvidenceExtractor.group_by_agent(evidence_list)
#=> %{"risk-commander" => [...]}
```

---

```elixir
@spec best_by_type([Evidence.t()]) :: %{atom() => Evidence.t()}

EvidenceExtractor.best_by_type(evidence_list)
#=> %{osint_data: %Evidence{confidence: 0.95, ...}}
```

---

### ControlMatcher (`PrismaticCompliance.Mapping.ControlMatcher`)

Matches evidence against framework controls.

#### Functions

```elixir
@spec match([Evidence.t()], Framework.t(), keyword()) ::
        {:ok, [Finding.t()]} | {:error, term()}

ControlMatcher.match(evidence, framework, partial_threshold: 0.4)
```

**Options:**
| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `:partial_threshold` | `float()` | `0.3` | Threshold for partial compliance |
| `:compliant_threshold` | `float()` | `0.9` | Threshold for full compliance |
| `:include_partial` | `boolean()` | `true` | Include partial findings |

---

```elixir
@spec match_requirement(Requirement.t(), [Evidence.t()], keyword()) :: Finding.t()

ControlMatcher.match_requirement(requirement, evidence)
```

---

```elixir
@spec evaluate_control(Control.t(), [Evidence.t()]) :: {float(), [Evidence.t()]}

{score, matching} = ControlMatcher.evaluate_control(control, evidence)
```

---

```elixir
@spec match_details(Requirement.t(), [Evidence.t()]) :: map()

details = ControlMatcher.match_details(requirement, evidence)
#=> %{
#     requirement_id: "NIS2-SEC-001",
#     controls: [
#       %{control_id: "C1", score: 0.95, evidence_count: 2},
#       ...
#     ],
#     overall_score: 0.87
#   }
```

---

## Engine Modules

### ControlEvaluator (`PrismaticCompliance.Engine.ControlEvaluator`)

Core engine for evaluating compliance controls.

#### Functions

```elixir
@spec evaluate(String.t(), atom(), keyword()) ::
        {:ok, Assessment.t()} | {:error, term()}

ControlEvaluator.evaluate("inv-123", :nis2, confidence_threshold: 0.8)
```

---

```elixir
@spec evaluate_control(Control.t(), [Evidence.t()], keyword()) ::
        {:ok, evaluation_result()} | {:error, term()}

{:ok, result} = ControlEvaluator.evaluate_control(control, evidence)
```

---

```elixir
@spec evaluate_controls([Control.t()], [Evidence.t()], keyword()) ::
        {:ok, [evaluation_result()]} | {:error, term()}

{:ok, results} = ControlEvaluator.evaluate_controls(controls, evidence)
```

---

```elixir
@spec quick_check(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, term()}

{:ok, summary} = ControlEvaluator.quick_check("inv-123", :nis2)
#=> %{
#     investigation_id: "inv-123",
#     framework: :nis2,
#     overall_status: :partial,
#     compliance_score: 0.72,
#     compliant_count: 8,
#     partial_count: 2,
#     non_compliant_count: 2,
#     not_assessed_count: 1,
#     total_requirements: 13,
#     gaps_count: 4,
#     checked_at: ~U[2025-01-15 10:30:00Z]
#   }
```

---

## Error Types

### InvalidTargetError

```elixir
%InvalidTargetError{
  message: String.t(),
  target: term(),
  reason: String.t()
}
```

Raised when target is invalid or malformed.

---

### UnknownFrameworkError

```elixir
%UnknownFrameworkError{
  message: String.t(),
  framework_id: atom(),
  available_frameworks: [atom()]
}
```

Raised when requested framework does not exist.

---

### IRContextError

```elixir
%IRContextError{
  message: String.t(),
  operation: atom(),
  reason: term(),
  target: term()
}
```

Raised when IR/PVM connection or data retrieval fails.

---

### ControlEvaluationError

```elixir
%ControlEvaluationError{
  message: String.t(),
  control_id: String.t(),
  reason: term()
}
```

Raised when control evaluation fails.

---

### ValidationError

```elixir
%ValidationError{
  message: String.t(),
  field: atom(),
  reason: String.t(),
  value: term()
}
```

Raised when input validation fails.

---

### Error Helper Functions

```elixir
# Create errors
Errors.invalid_target("", "cannot be empty")
Errors.unknown_framework(:invalid, [:nis2, :zkb])
Errors.ir_context_error(:fetch, "inv-123", :not_found)
Errors.control_evaluation_error("NIS2-C1", :timeout)
Errors.validation_error(:framework_id, "must be atom", "string")

# Convert to string
Errors.to_string(error)

# Wrap in tuple
Errors.wrap_error(error)
#=> {:error, error}
```

---

## Telemetry Events

### Framework Evaluated

```elixir
[:compliance, :framework, :evaluated]
```

**Measurements:**
- `duration` - Duration in milliseconds
- `finding_count` - Number of findings
- `evidence_count` - Number of evidence items

**Metadata:**
- `framework_id` - Framework evaluated
- `target` - Target identifier
- `compliance_score` - Final score
- `status` - `:success` or `:error`

---

### Control Evaluated

```elixir
[:compliance, :control, :evaluated]
```

**Measurements:**
- `duration` - Duration in milliseconds
- `evidence_matched` - Evidence items matched

**Metadata:**
- `control_id` - Control identifier
- `status` - Result status
- `score` - Match score

---

### API Called

```elixir
[:compliance, :api, :called]
```

**Measurements:**
- `duration` - Duration in milliseconds

**Metadata:**
- `function` - Function name
- `result` - `:ok` or `:error`
- Additional context

---

### Telemetry Helper Functions

```elixir
# Emit events
Telemetry.emit_framework_evaluated(:nis2, "inv-123", 150, %{...})
Telemetry.emit_control_evaluated("NIS2-C1", 5, :compliant, %{...})
Telemetry.emit_api_called(:evaluate_framework, 200, :ok, %{...})

# Wrap with timing
result = Telemetry.span(:my_operation, %{context: "..."}, fn ->
  # operation
end)

# Get all events for attachment
events = Telemetry.events()
#=> [[:compliance, :framework, :evaluated], ...]
```

---

## Types Reference

### Status Types

```elixir
@type status :: :compliant | :partial | :non_compliant | :not_assessed
```

| Status | Score Range | Description |
|--------|-------------|-------------|
| `:compliant` | >= 0.9 | All controls satisfied |
| `:partial` | 0.3 - 0.9 | Some controls satisfied |
| `:non_compliant` | < 0.3 | Controls not satisfied |
| `:not_assessed` | N/A | Insufficient evidence |

---

### Priority Types

```elixir
@type priority :: :critical | :high | :medium | :low
```

| Priority | Impact | Action |
|----------|--------|--------|
| `:critical` | Blocks compliance | Immediate action |
| `:high` | Significant impact | Priority action |
| `:medium` | Moderate impact | Planned action |
| `:low` | Minimal impact | Optional |

---

### Evidence Types

```elixir
@type evidence_type :: :osint_data | :analysis | :risk_score | :verification | :documentation
```

| Type | Description | Source Examples |
|------|-------------|-----------------|
| `:osint_data` | Raw OSINT collection | email-intelligence, business-intelligence |
| `:analysis` | Processed analysis | risk-commander, threat-analyzer |
| `:risk_score` | Quantitative scores | risk-scorer, threat-scorer |
| `:verification` | Verification results | identity-verifier, document-checker |
| `:documentation` | Documentation artifacts | report-generator, audit-logger |

---

### Automation Levels

```elixir
@type automation_level :: :fully_automated | :semi_automated | :manual
```

| Level | Description | Use Case |
|-------|-------------|----------|
| `:fully_automated` | No manual review | OSINT, risk scores |
| `:semi_automated` | Some manual review | Documentation, analysis |
| `:manual` | Requires human | Policies, training records |

---

### Evidence Matchers

```elixir
@type evidence_matcher ::
  %{field: String.t(), exists: true} |
  %{field: String.t(), value: term()} |
  %{field: String.t(), min: number()} |
  %{field: String.t(), max: number()} |
  %{field: String.t(), contains: String.t()} |
  %{field: String.t(), in: list()}
```

| Matcher | Example | Description |
|---------|---------|-------------|
| `exists` | `%{field: "data.x", exists: true}` | Field must exist |
| `value` | `%{field: "status", value: :ok}` | Exact value match |
| `min` | `%{field: "score", min: 0.8}` | Minimum value |
| `max` | `%{field: "risk", max: 0.3}` | Maximum value |
| `contains` | `%{field: "agent", contains: "risk"}` | String contains |
| `in` | `%{field: "type", in: [:a, :b]}` | Value in list |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
