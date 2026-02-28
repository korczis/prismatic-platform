# Validation Orchestrator - Quick Start Guide

## 5-Minute Quick Start

### 1. Start the Application

```bash
# Terminal 1: Start Phoenix server
mix phx.server

# Application starts on http://localhost:4000
```

### 2. Submit Your First Validation

```bash
# Terminal 2: Submit via curl
curl -X POST http://localhost:4000/api/validation \
  -H "Content-Type: application/json" \
  -d '{
    "investigation_id": "quickstart-001",
    "validation_type": "tri_modal",
    "inputs": {
      "prolog": {
        "facts": [
          "company(navigara, active)",
          "location(navigara, amsterdam)"
        ],
        "rules": [
          "verified(X) :- company(X, active), location(X, Y)"
        ],
        "query": "verified(navigara)"
      },
      "lean": {
        "theorem": "theorem navigara_verified (x : Nat) : x = x",
        "proof": "by refl"
      },
      "nabla": {
        "claim": "Investigator knows that Navigara is an active company",
        "evidence": ["company_registry", "website", "linkedin", "physical_office"],
        "belief_strength": 0.98,
        "justification": "strong"
      }
    }
  }'
```

**Expected Response:**

```json
{
  "session_id": "val-1696789012345-0",
  "status": "queued",
  "message": "Validation request accepted and queued for processing"
}
```

### 3. Check the Result

```bash
# Replace SESSION_ID with the value from step 2
curl http://localhost:4000/api/validation/val-1696789012345-0
```

**Expected Response:**

```json
{
  "session_id": "val-1696789012345-0",
  "status": "completed",
  "overall_confidence": 0.92,
  "individual_results": {
    "prolog": {
      "status": "validated",
      "confidence": 0.95,
      "query_result": true
    },
    "lean": {
      "status": "validated",
      "confidence": 1.0,
      "proof_valid": true
    },
    "nabla": {
      "status": "validated",
      "confidence": 0.85,
      "epistemic_valid": true
    }
  }
}
```

## Common Use Cases

### Use Case 1: Prolog-Only Validation (Logical Consistency)

```bash
curl -X POST http://localhost:4000/api/validation \
  -H "Content-Type: application/json" \
  -d '{
    "investigation_id": "prolog-only-001",
    "validation_type": "prolog_only",
    "inputs": {
      "prolog": {
        "facts": [
          "parent(tom, bob)",
          "parent(tom, liz)",
          "parent(bob, ann)",
          "parent(bob, pat)"
        ],
        "rules": [
          "grandparent(X, Z) :- parent(X, Y), parent(Y, Z)"
        ],
        "query": "grandparent(tom, ann)"
      }
    }
  }'
```

### Use Case 2: Lean4-Only Validation (Formal Proof)

```bash
curl -X POST http://localhost:4000/api/validation \
  -H "Content-Type: application/json" \
  -d '{
    "investigation_id": "lean-only-001",
    "validation_type": "lean_only",
    "inputs": {
      "lean": {
        "theorem": "theorem add_comm (a b : Nat) : a + b = b + a",
        "proof": "by rw [Nat.add_comm]"
      }
    }
  }'
```

### Use Case 3: Nabla-Only Validation (Epistemic)

```bash
curl -X POST http://localhost:4000/api/validation \
  -H "Content-Type: application/json" \
  -d '{
    "investigation_id": "nabla-only-001",
    "validation_type": "nabla_only",
    "inputs": {
      "nabla": {
        "claim": "Alice believes that the company is trustworthy",
        "evidence": ["financial_audit", "customer_reviews", "legal_compliance"],
        "belief_strength": 0.85,
        "justification": "strong"
      }
    }
  }'
```

## Using the Elixir API

### IEx Console

```bash
# Start IEx with your application
iex -S mix phx.server
```

```elixir
# Submit validation
request = %{
  investigation_id: "iex-001",
  validation_type: :tri_modal,
  inputs: %{
    prolog: %{
      facts: ["company(acme, active)"],
      rules: ["trustworthy(X) :- company(X, active)"],
      query: "trustworthy(acme)"
    },
    lean: %{
      theorem: "theorem acme_valid (x : Nat) : x = x",
      proof: "by refl"
    },
    nabla: %{
      claim: "Investigator knows ACME is trustworthy",
      evidence: ["audit", "reviews"],
      belief_strength: 0.90,
      justification: "strong"
    }
  }
}

{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(request)

# Wait a moment for processing
Process.sleep(500)

# Get result
{:ok, result} = Prismatic.Validation.Orchestrator.get_result(session_id)

# Check confidence
result.overall_confidence
# => 0.91

# Check individual results
result.individual_results.prolog
# => %{status: :validated, confidence: 0.95, ...}
```

### In Your Application Code

```elixir
defmodule MyApp.CompanyValidator do
  alias Prismatic.Validation.Orchestrator

  def validate_company(company_name, facts) do
    request = %{
      investigation_id: "company-#{company_name}",
      validation_type: :tri_modal,
      inputs: build_inputs(company_name, facts)
    }

    with {:ok, session_id} <- Orchestrator.validate(request),
         {:ok, result} <- wait_for_result(session_id) do
      {:ok, result.overall_confidence}
    end
  end

  defp build_inputs(company_name, facts) do
    %{
      prolog: %{
        facts: facts,
        rules: ["verified(X) :- company(X, active)"],
        query: "verified(#{company_name})"
      },
      lean: %{
        theorem: "theorem #{company_name}_verified (x : Nat) : x = x",
        proof: "by refl"
      },
      nabla: %{
        claim: "Company #{company_name} is verified",
        evidence: extract_evidence(facts),
        belief_strength: 0.9,
        justification: "strong"
      }
    }
  end

  defp wait_for_result(session_id, attempts \\ 10) do
    case Orchestrator.get_result(session_id) do
      {:ok, %{status: :completed} = result} -> {:ok, result}
      {:ok, _} when attempts > 0 ->
        Process.sleep(500)
        wait_for_result(session_id, attempts - 1)
      _ -> {:error, :timeout}
    end
  end

  defp extract_evidence(facts) do
    facts
    |> Enum.filter(&String.contains?(&1, "evidence"))
    |> Enum.map(&String.split(&1, "(") |> List.last() |> String.trim_trailing(")"))
  end
end

# Usage
MyApp.CompanyValidator.validate_company("navigara", [
  "company(navigara, active)",
  "location(navigara, amsterdam)",
  "evidence(company_registry)",
  "evidence(website)"
])
# => {:ok, 0.92}
```

## Health Monitoring

### Check System Health

```bash
curl http://localhost:4000/api/validation/health/status
```

**Healthy Response:**

```json
{
  "status": "healthy",
  "active_sessions": 2,
  "total_sessions": 150,
  "adapter_states": {
    "prolog": "healthy",
    "lean": "healthy",
    "nabla": "healthy"
  },
  "circuit_breakers": {
    "prolog": "closed",
    "lean": "closed",
    "nabla": "closed"
  },
  "failure_counts": {
    "prolog": 0,
    "lean": 0,
    "nabla": 0
  }
}
```

### Monitor with LiveView Dashboard

1. Navigate to: http://localhost:4000/validation
1. View real-time validation sessions
1. Monitor adapter health
1. Submit new validations via UI

## Troubleshooting

### Problem: "Session not found"

**Cause**: Session may have expired (TTL: 5 minutes)

**Solution**: Increase TTL or query results sooner

### Problem: "Adapter timeout"

**Cause**: Validation taking > 30 seconds

**Solution**: Simplify inputs or increase timeout in config

### Problem: Circuit breaker open

**Cause**: Adapter failing repeatedly

**Solution**:

1. Check logs for adapter errors
1. Fix underlying issue
1. Wait for automatic recovery (circuit reopens after timeout)

## Next Steps

1. **Read the full documentation**: [VALIDATION_ORCHESTRATOR.md](./VALIDATION_ORCHESTRATOR.md)
1. **Explore adapter details**:
  - [Prolog Adapter](../apps/prismatic/lib/prismatic/validation/adapters/reference_prolog_adapter.ex)
  - [Lean4 Adapter](../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex)
  - [Nabla Adapter](../apps/prismatic/lib/prismatic/validation/adapters/reference_nabla_adapter.ex)
1. **Set up monitoring**: Add telemetry handlers for your metrics system
1. **Tune performance**: Adjust timeouts and concurrency for your workload

## Example Projects

### Minimal Example

```elixir
# lib/minimal_example.ex
defmodule MinimalExample do
  alias Prismatic.Validation.Orchestrator

  def run do
    # Simple tri-modal validation
    request = %{
      investigation_id: "example-001",
      validation_type: :tri_modal,
      inputs: %{
        prolog: %{
          facts: ["true"],
          rules: [],
          query: "true"
        },
        lean: %{
          theorem: "theorem example (x : Nat) : x = x",
          proof: "by refl"
        },
        nabla: %{
          claim: "This is true",
          evidence: ["axiom"],
          belief_strength: 1.0,
          justification: "certain"
        }
      }
    }

    {:ok, session_id} = Orchestrator.validate(request)
    Process.sleep(500)
    {:ok, result} = Orchestrator.get_result(session_id)

    IO.puts("Overall confidence: #{result.overall_confidence}")
    IO.inspect(result, label: "Full result")
  end
end

# Run it
MinimalExample.run()
```

### Company Verification Example

See the complete example in [examples/company_validator.exs](../examples/company_validator.exs)

## Performance Tips

1. **Use single-adapter validation** when only one type of validation is needed
1. **Batch multiple validations** in parallel for better throughput
1. **Monitor telemetry** to identify slow adapters
1. **Set appropriate timeouts** based on complexity
1. **Use circuit breakers** to prevent cascading failures

## Support

- **Documentation**: [docs/VALIDATION_ORCHESTRATOR.md](./VALIDATION_ORCHESTRATOR.md)
- **Issues**: Create an issue in the repository
- **Examples**: Check the `examples/` directory for more use cases

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
