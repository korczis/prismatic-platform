# Nabla-Infinity Quickstart Guide

Get started with Nabla-Infinity confidence scoring in 5 minutes.

## What is Nabla-Infinity?

Nabla-Infinity (∇∞) is Prismatic's epistemic confidence scoring framework. Instead of binary validation (pass/fail), it provides **confidence scores** and **uncertainty measurements**.

**Use cases:**
- OSINT investigations with multiple evidence sources
- Financial compliance decisions requiring risk quantification
- Legal reasoning with varying evidence quality
- Any scenario where "how confident are we?" matters

## Quick Start

### 1. Start the Validation Orchestrator

```elixir
# In IEx or your application
{:ok, orchestrator} = Prismatic.Validation.Orchestrator.start_link([])
```

### 2. Create a Validation Request

```elixir
request = %{
  investigation_id: "quick-test-001",
  validation_type: :tri_modal,
  inputs: %{
    prolog: %{
      facts: ["person(alice, verified)"],
      rules: [],
      query: "person(alice, verified)"
    },
    lean: %{
      theorem: "alice_verified",
      proof: "by_assumption",
      axioms: ["alice_is_verified"]
    },
    nabla: %{
      claim: "Alice is a verified person",
      evidence: ["government_id", "utility_bill"],
      belief_strength: 0.85
    }
  }
}
```

### 3. Submit and Get Results

```elixir
# Submit validation
{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(request)

# Get result
{:ok, result} = Prismatic.Validation.Orchestrator.get_result(session_id)

# Inspect confidence
IO.puts("Overall Confidence: #{result.overall_confidence}")
# => Overall Confidence: 0.91
```

### 4. Interpret Results

```elixir
# Check if confidence meets your threshold
if result.overall_confidence > 0.85 do
  IO.puts("✓ High confidence - proceed")
else
  IO.puts("⚠ Low confidence - investigate further")
end

# Inspect individual validator results
IO.inspect(result.individual_results.prolog)
# => %{status: :validated, confidence: 0.95, query_result: true}

IO.inspect(result.individual_results.lean)
# => %{status: :validated, confidence: 0.92, proof_valid: true}

IO.inspect(result.individual_results.nabla)
# => %{status: :validated, confidence: 0.88, epistemic_strength: :high}
```

## Using the NablaEngine Directly

For just confidence scoring without tri-modal validation:

```elixir
# 1. Start NablaEngine
{:ok, engine} = Prismatic.Agents.Validation.NablaEngine.start_link()

# 2. Score confidence for findings
findings = [
  %{
    type: "person",
    name: "alice",
    evidence: ["email", "social_media"],
    confidence: 0.8
  }
]

{:ok, result} = Prismatic.Agents.Validation.NablaEngine.score_confidence(
  engine,
  findings,
  method: :bayesian
)

# 3. Inspect result
IO.inspect(result.overall_confidence)
# => 0.82
```

## Next Steps

- **[Full Architecture Documentation](../NABLA_INFINITY_ARCHITECTURE.md)** - Complete system details
- **[Examples Guide](./EXAMPLES.md)** - Comprehensive usage examples
- **[FAQ](./FAQ.md)** - Common questions and answers
- **[Theory Documentation](./theory/)** - Detailed theoretical background

## Common Patterns

### Pattern 1: Simple Tri-Modal Validation

```elixir
# Validate a single claim across all three validators
def validate_claim(claim, evidence) do
  request = %{
    investigation_id: "claim-#{:rand.uniform(10000)}",
    validation_type: :tri_modal,
    inputs: build_tri_modal_inputs(claim, evidence)
  }
  
  {:ok, session_id} = Orchestrator.validate(request)
  Orchestrator.get_result(session_id)
end
```

### Pattern 2: Confidence Scoring with Updates

```elixir
# Initial scoring
{:ok, engine} = NablaEngine.start_link()
{:ok, initial} = NablaEngine.score_confidence(engine, findings)

# Update as new evidence arrives
new_evidence = %{
  finding_id: "person_alice",
  type: "verification",
  result: :confirmed,
  confidence: 0.95
}

{:ok, updated} = NablaEngine.bayesian_update(
  engine,
  findings,
  new_evidence,
  evidence_weight: 0.8
)
```

### Pattern 3: Meta-Analysis for Calibration

```elixir
# Collect historical validation data
historical = collect_past_validations()

# Analyze calibration
{:ok, analysis} = NablaEngine.meta_analysis(
  engine,
  historical,
  analysis_types: [:calibration, :reliability]
)

# Check if well-calibrated
if analysis.calibration_score > 0.85 do
  IO.puts("✓ System is well-calibrated")
else
  IO.puts("⚠ Calibration needed")
end
```

## Typical Workflow

```elixir
# Investigation workflow with Nabla validation
defmodule InvestigationWorkflow do
  alias Prismatic.Validation.Orchestrator
  alias Prismatic.Agents.Validation.NablaEngine
  
  def run(investigation_id, initial_findings) do
    # 1. Initial validation
    {:ok, session} = validate_findings(investigation_id, initial_findings)
    
    # 2. Check confidence
    {:ok, result} = Orchestrator.get_result(session)
    
    # 3. Decision based on confidence
    cond do
      result.overall_confidence > 0.9 ->
        {:proceed, :high_confidence}
      
      result.overall_confidence > 0.7 ->
        {:proceed, :medium_confidence}
      
      true ->
        {:investigate_further, :low_confidence}
    end
  end
  
  defp validate_findings(investigation_id, findings) do
    request = %{
      investigation_id: investigation_id,
      validation_type: :tri_modal,
      inputs: convert_to_validation_inputs(findings)
    }
    
    Orchestrator.validate(request)
  end
  
  defp convert_to_validation_inputs(findings) do
    %{
      prolog: build_prolog_input(findings),
      lean: build_lean_input(findings),
      nabla: build_nabla_input(findings)
    }
  end
end
```

## Configuration Quick Reference

```elixir
# config/config.exs

# Adjust validator weights
config :prismatic, Prismatic.Validation.Policy,
  confidence_weights: %{
    prolog: 0.35,  # Logical consistency
    lean4: 0.40,   # Formal proof (highest weight)
    nabla: 0.25    # Epistemic analysis
  }

# Engine configuration
config :prismatic, Prismatic.Agents.Validation.NablaEngine,
  timeout: 30_000,
  memory_limit: 512 * 1024 * 1024,
  max_network_size: 1000
```

## Help & Support

- **Issues**: Check [Troubleshooting](../NABLA_INFINITY_ARCHITECTURE.md#troubleshooting)
- **Examples**: See [EXAMPLES.md](./EXAMPLES.md)
- **Theory**: Read [theory documentation](./theory/)
- **Questions**: Check [FAQ.md](./FAQ.md)

---

**Next:** [Complete Examples Guide →](./EXAMPLES.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
