
# Nabla-Infinity Examples

Comprehensive examples demonstrating Nabla-Infinity confidence scoring and validation capabilities.

## Table of Contents

1. [Simple Validation](#1-simple-validation)
2. [OSINT Investigation](#2-osint-investigation)
3. [Financial Compliance](#3-financial-compliance)
4. [Sequential Bayesian Updates](#4-sequential-bayesian-updates)
5. [Multi-Source Aggregation](#5-multi-source-aggregation)
6. [Uncertainty Quantification](#6-uncertainty-quantification)
7. [Meta-Analysis & Calibration](#7-meta-analysis--calibration)
8. [MCP Integration](#8-mcp-integration)

---

## 1. Simple Validation

Basic tri-modal validation with confidence scoring.

```elixir
alias Prismatic.Validation.Orchestrator

# Start orchestrator
{:ok, _pid} = Orchestrator.start_link([])

# Simple person verification
request = %{
  investigation_id: "simple-001",
  validation_type: :tri_modal,
  inputs: %{
    prolog: %{
      facts: ["person(alice, verified)", "age(alice, 30)"],
      rules: ["adult(X) :- person(X, _), age(X, Age), Age >= 18"],
      query: "adult(alice)"
    },
    lean: %{
      theorem: "alice_is_adult",
      proof: "by age_check",
      axioms: ["age_30_implies_adult"]
    },
    nabla: %{
      claim: "Alice is an adult",
      evidence: ["birth_certificate", "government_id"],
      belief_strength: 0.95
    }
  }
}

# Execute validation
{:ok, session_id} = Orchestrator.validate(request)
{:ok, result} = Orchestrator.get_result(session_id)

# Result:
# %{
#   session_id: "val-1634567890-0",
#   status: :completed,
#   overall_confidence: 0.94,
#   individual_results: %{
#     prolog: %{status: :validated, confidence: 0.95},
#     lean: %{status: :validated, confidence: 0.95},
#     nabla: %{status: :validated, confidence: 0.92}
#   },
#   metadata: %{execution_time_ms: 125}
# }
```

---

## 2. OSINT Investigation

Person identification with multiple evidence sources and varying reliability.

```elixir
alias Prismatic.Agents.Validation.{NablaAgent, NablaEngine}

# Start NablaAgent with advanced consciousness level
{:ok, agent} = NablaAgent.start_link(
  agent_id: "osint_investigator",
  consciousness_level: :l8_epistemic_resonance
)

# OSINT findings with varying evidence quality
findings = [
  %{
    type: "person",
    name: "john_doe",
    evidence: ["passport", "utility_bill", "employment_record"],
    confidence: 0.85,
    source_reliability: 0.9,
    created_at: "2024-01-15T10:30:00Z"
  },
  %{
    type: "connection",
    name: "john_jane_connection",
    evidence: ["linkedin_profile", "mutual_contacts"],
    confidence: 0.65,
    source_reliability: 0.7,
    created_at: "2024-01-15T11:00:00Z"
  },
  %{
    type: "location",
    name: "john_residence",
    evidence: ["ip_geolocation", "social_media_checkins"],
    confidence: 0.55,
    source_reliability: 0.6,
    created_at: "2024-01-14T18:00:00Z"
  }
]

# Score confidence
task = %{
  type: "score_confidence",
  findings: findings,
  domain: "osint",
  scoring_requirements: %{
    "method" => "bayesian",
    "evidence_strength" => 1.0,
    "temporal_decay" => 0.95,
    "include_meta_analysis" => true
  }
}

{:ok, result, _state} = GenServer.call(agent, {:execute_task, task})

# Interpret results
IO.puts("Overall Confidence: #{result.overall_confidence}")
# => 0.73

IO.puts("Meta Confidence: #{result.meta_confidence}")
# => 0.81 (confidence in the confidence)

# Check individual findings
Enum.each(result.individual_scores, fn score ->
  IO.puts("#{score.finding_id}: #{score.confidence} (evidence: #{score.evidence_count})")
end)
# => person_john_doe: 0.87 (evidence: 3)
# => connection_john_jane_connection: 0.68 (evidence: 2)
# => location_john_residence: 0.61 (evidence: 2)
```

---

## 3. Financial Compliance

Financial transaction validation with high-stakes decision making.

```elixir
alias Prismatic.Validation.Orchestrator
alias Prismatic.Validation.Policy

# Configure for financial compliance (emphasize formal proof)
# In config.exs:
# config :prismatic, Prismatic.Validation.Policy,
#   confidence_weights: %{
#     prolog: 0.30,
#     lean4: 0.50,  # Higher weight for financial
#     nabla: 0.20
#   }

# Transaction validation request
request = %{
  investigation_id: "aml-check-5678",
  validation_type: :tri_modal,
  inputs: %{
    prolog: %{
      facts: [
        "transaction(tx_001, alice, bob, 50000)",
        "country(bob, high_risk)",
        "first_time_recipient(bob)",
        "threshold_amount(50000)"
      ],
      rules: [
        "suspicious(TX) :- transaction(TX, _, To, Amt), country(To, high_risk), threshold_amount(Amt)",
        "requires_review(TX) :- suspicious(TX), first_time_recipient(_)"
      ],
      query: "requires_review(tx_001)"
    },
    lean: %{
      theorem: "aml_compliance_check",
      proof: "by risk_threshold_analysis",
      axioms: [
        "high_risk_country_implies_scrutiny",
        "large_amount_requires_verification"
      ]
    },
    nabla: %{
      claim: "Transaction tx_001 requires AML review",
      evidence: [
        "high_risk_destination",
        "threshold_exceeded",
        "first_time_recipient",
        "swift_message_analyzed"
      ],
      belief_strength: 0.85
    }
  }
}

{:ok, session_id} = Orchestrator.validate(request)
{:ok, result} = Orchestrator.get_result(session_id)

# Decision making with confidence thresholds
decision = 
  cond do
    result.overall_confidence > 0.95 ->
      {:block_transaction, "High confidence - immediate block"}
    
    result.overall_confidence > 0.80 ->
      {:manual_review, "Medium-high confidence - manual review required"}
    
    result.overall_confidence > 0.60 ->
      {:enhanced_monitoring, "Medium confidence - enhanced monitoring"}
    
    true ->
      {:allow_with_logging, "Low confidence - allow but log"}
  end

IO.inspect(decision)
# => {:manual_review, "Medium-high confidence - manual review required"}
```

---

## 4. Sequential Bayesian Updates

Update confidence as new evidence arrives during investigation.

```elixir
alias Prismatic.Agents.Validation.NablaEngine

{:ok, engine} = NablaEngine.start_link()

# Initial findings (low confidence)
initial_findings = [
  %{
    type: "identity",
    name: "target_person",
    confidence: 0.55,
    evidence: ["social_media_profile"],
    source_reliability: 0.6
  }
]

# Step 1: Score initial confidence
{:ok, step1} = NablaEngine.score_confidence(
  engine,
  initial_findings,
  method: :bayesian
)

IO.puts("Step 1 - Initial: #{step1.overall_confidence}")
# => 0.55

# Step 2: Email verification arrives
email_evidence = %{
  finding_id: "identity_target_person",
  type: "email_verification",
  result: :confirmed,
  confidence: 0.85,
  source: "email_provider_api",
  timestamp: DateTime.utc_now()
}

{:ok, step2} = NablaEngine.bayesian_update(
  engine,
  initial_findings,
  email_evidence,
  evidence_weight: 0.7
)

IO.puts("Step 2 - After email: #{List.first(step2.updated_findings).confidence}")
# => 0.67 (updated from 0.55)

# Step 3: Government database confirmation
gov_evidence = %{
  finding_id: "identity_target_person",
  type: "document_verification",
  result: :confirmed,
  confidence: 0.95,
  source: "government_database",
  timestamp: DateTime.utc_now()
}

{:ok, step3} = NablaEngine.bayesian_update(
  engine,
  step2.updated_findings,
  gov_evidence,
  evidence_weight: 0.9,
  temporal_factor: 0.98
)

IO.puts("Step 3 - After gov DB: #{List.first(step3.updated_findings).confidence}")
# => 0.84 (updated from 0.67)

# Step 4: Biometric confirmation
bio_evidence = %{
  finding_id: "identity_target_person",
  type: "biometric_verification",
  result: :confirmed,
  confidence: 0.98,
  source: "biometric_system",
  timestamp: DateTime.utc_now()
}

{:ok, step4} = NablaEngine.bayesian_update(
  engine,
  step3.updated_findings,
  bio_evidence,
  evidence_weight: 0.95
)

IO.puts("Step 4 - After biometric: #{List.first(step4.updated_findings).confidence}")
# => 0.93 (updated from 0.84)

# Confidence progression: 0.55 → 0.67 → 0.84 → 0.93
```

---

## 5. Multi-Source Aggregation

Combine confidence from multiple validation agents with conflict detection.

```elixir
alias Prismatic.Agents.Validation.NablaEngine

{:ok, engine} = NablaEngine.start_link()

# Multiple validation sources with different perspectives
confidence_sources = [
  %{
    source: "prolog_logical_validation",
    confidence: 0.88,
    weight: 0.25,
    reliability: 0.95,
    timestamp: "2024-01-15T10:30:00Z"
  },
  %{
    source: "lean4_formal_verification",
    confidence: 0.94,
    weight: 0.35,
    reliability: 0.98,
    timestamp: "2024-01-15T10:32:00Z"
  },
  %{
    source: "human_expert_assessment",
    confidence: 0.72,  # Lower - potential conflict
    weight: 0.20,
    reliability: 0.85,
    timestamp: "2024-01-15T11:15:00Z"
  },
  %{
    source: "automated_osint_analysis",
    confidence: 0.65,  # Lower - potential conflict
    weight: 0.20,
    reliability: 0.75,
    timestamp: "2024-01-15T09:45:00Z"
  }
]

# Aggregate with conflict detection
{:ok, result} = NablaEngine.aggregate_confidence(
  engine,
  confidence_sources,
  aggregation_method: :weighted_average,
  conflict_resolution: :downweight
)

IO.inspect(result, label: "Aggregation Result")
# %{
#   aggregated_confidence: 0.84,
#   aggregation_method: :weighted_average,
#   source_count: 4,
#   conflicts_detected: 1,  # Detected conflict between formal (0.94) and human (0.72)
#   conflicts_resolved: [
#     %{
#       sources: ["lean4_formal_verification", "human_expert_assessment"],
#       confidence_difference: 0.22,
#       type: :confidence_conflict
#     }
#   ],
#   source_contributions: [
#     %{source: "prolog_logical_validation", contribution: 0.25, weight: 0.25},
#     %{source: "lean4_formal_verification", contribution: 0.35, weight: 0.35},
#     %{source: "human_expert_assessment", contribution: 0.10, weight: 0.10},  # Downweighted
#     %{source: "automated_osint_analysis", contribution: 0.10, weight: 0.10}   # Downweighted
#   ]
# }

# Calculate weighted average manually to verify
weighted_sum = 
  (0.88 * 0.25) +   # prolog
  (0.94 * 0.35) +   # lean4
  (0.72 * 0.10) +   # human (downweighted from 0.20)
  (0.65 * 0.10)     # osint (downweighted from 0.20)

IO.puts("Manual calculation: #{weighted_sum / 0.80}")
# => 0.84 (matches result)
```

---

## 6. Uncertainty Quantification

Comprehensive uncertainty analysis with all four uncertainty types.

```elixir
alias Prismatic.Agents.Validation.NablaEngine

{:ok, engine} = NablaEngine.start_link(
  calibration_samples: 20_000  # More samples for better accuracy
)

# Findings with varying uncertainty
findings = [
  %{
    type: "threat_indicator",
    confidence: 0.75,
    evidence: ["network_traffic", "malware_signature"],
    source_reliability: 0.85,
    created_at: DateTime.utc_now()
  },
  %{
    type: "attribution",
    confidence: 0.45,  # Low confidence
    evidence: ["ip_geolocation"],
    source_reliability: 0.6,  # Low reliability
    created_at: DateTime.add(DateTime.utc_now(), -48, :hour)  # Old evidence
  },
  %{
    type: "impact_assessment",
    confidence: 0.60,
    evidence: ["system_logs", "vulnerability_scan"],
    source_reliability: 0.75,
    created_at: DateTime.utc_now()
  }
]

# Quantify all uncertainty types
{:ok, uncertainty} = NablaEngine.quantify_uncertainty(
  engine,
  findings,
  uncertainty_types: [:aleatory, :epistemic, :model, :measurement],
  propagation_method: :monte_carlo,
  confidence_intervals: [0.68, 0.90, 0.95, 0.99],
  samples: 50_000
)

IO.inspect(uncertainty, label: "Uncertainty Analysis")
# %{
#   aleatory_uncertainty: 0.18,      # Random variation in data
#   epistemic_uncertainty: 0.28,     # Lack of knowledge (higher due to low evidence)
#   model_uncertainty: 0.10,         # Uncertainty in scoring model
#   measurement_uncertainty: 0.22,   # Observation uncertainty (low reliability sources)
#   total_uncertainty: 0.39,         # Combined: sqrt(0.18² + 0.28² + 0.10² + 0.22²)
#   propagation_method: :monte_carlo,
#   confidence_intervals: %{
#     0.68 => [0.48, 0.87],  # 68% chance true confidence is in this range
#     0.90 => [0.38, 0.92],
#     0.95 => [0.32, 0.96],
#     0.99 => [0.21, 0.99]
#   },
#   samples_used: 50_000,
#   computation_time_ms: 387
# }

# Interpretation
IO.puts("Total uncertainty: #{uncertainty.total_uncertainty}")
IO.puts("95% CI: #{inspect(uncertainty.confidence_intervals[0.95])}")
# With 95% confidence, true confidence is between 0.32 and 0.96
# This wide interval reflects high uncertainty in the analysis
```

---

## 7. Meta-Analysis & Calibration

Analyze historical confidence scores to ensure calibration.

```elixir
alias Prismatic.Agents.Validation.NablaEngine

{:ok, engine} = NablaEngine.start_link()

# Historical validation data with actual outcomes
historical_confidence_data = [
  # High confidence predictions
  %{confidence: 0.90, actual_outcome: true, finding_type: "identity"},
  %{confidence: 0.88, actual_outcome: true, finding_type: "identity"},
  %{confidence: 0.85, actual_outcome: true, finding_type: "connection"},
  
  # Medium confidence predictions
  %{confidence: 0.75, actual_outcome: true, finding_type: "transaction"},
  %{confidence: 0.70, actual_outcome: false, finding_type: "connection"},
  %{confidence: 0.65, actual_outcome: true, finding_type: "location"},
  
  # Low confidence predictions
  %{confidence: 0.50, actual_outcome: false, finding_type: "transaction"},
  %{confidence: 0.45, actual_outcome: false, finding_type: "attribution"},
  %{confidence: 0.40, actual_outcome: false, finding_type: "connection"},
  %{confidence: 0.35, actual_outcome: true, finding_type: "threat"},  # Should be false - miscalibration
  
  # More data points...
  %{confidence: 0.92, actual_outcome: true, finding_type: "legal_entity"},
  %{confidence: 0.78, actual_outcome: true, finding_type: "financial"},
  %{confidence: 0.55, actual_outcome: false, finding_type: "threat"},
  %{confidence: 0.83, actual_outcome: true, finding_type: "identity"},
  %{confidence: 0.48, actual_outcome: false, finding_type: "location"}
]

# Perform comprehensive meta-analysis
{:ok, analysis} = NablaEngine.meta_analysis(
  engine,
  historical_confidence_data,
  analysis_types: [:calibration, :overconfidence, :underconfidence, :reliability],
  calibration_bins: 10,
  bootstrap_samples: 5000
)

IO.inspect(analysis, label: "Meta-Analysis")
# %{
#   data_points: 15,
#   calibration_score: 0.87,        # Good calibration
#   overconfidence_bias: 0.08,      # Slight overconfidence
#   underconfidence_bias: 0.03,     # Minimal underconfidence  
#   reliability_index: 0.85,        # Good overall reliability
#   brier_score: 0.15,             # Reasonably accurate predictions
#   analysis_types: [:calibration, :overconfidence, :underconfidence, :reliability],
#   computation_time_ms: 423
# }

# Interpretation
if analysis.calibration_score > 0.85 do
  IO.puts("✓ System is well-calibrated")
else
  IO.puts("⚠ Calibration adjustment needed")
end

if analysis.overconfidence_bias > 0.1 do
  IO.puts("⚠ System shows overconfidence - consider reducing confidence scores by #{analysis.overconfidence_bias * 100}%")
end

# Brier score interpretation (lower is better)
# 0.00 = perfect predictions
# 0.25 = random guessing
# 0.50 = worst possible
if analysis.brier_score < 0.2 do
  IO.puts("✓ Good prediction accuracy")
end
```

---

## 8. MCP Integration

Using Nabla-Infinity via Model Context Protocol tools.

### MCP Tool: nabla.score_confidence

```javascript
// JavaScript MCP client example
const result = await mcp_client.call_tool("nabla.score_confidence", {
  "findings": [
    {
      "type": "person",
      "name": "alice",
      "evidence": ["email", "social_media", "government_id"],
      "confidence": 0.8,
      "source_reliability": 0.9,
      "created_at": "2024-01-15T10:30:00Z"
    },
    {
      "type": "connection",
      "name": "alice_bob_connection",
      "evidence": ["linkedin_profile"],
      "confidence": 0.6,
      "source_reliability": 0.7,
      "created_at": "2024-01-15T11:00:00Z"
    }
  ],
  "method": "bayesian",
  "domain": "osint",
  "prior_knowledge": {
    "person_alice": 0.7
  },
  "evidence_strength": 1.2,
  "temporal_decay": 0.95,
  "include_meta_analysis": true
});

console.log("Overall Confidence:", result.overall_confidence);
// => 0.87

console.log("Meta Confidence:", result.meta_confidence);
// => 0.84
```

### MCP Tool: nabla.quantify_uncertainty

```javascript
const uncertainty = await mcp_client.call_tool("nabla.quantify_uncertainty", {
  "findings": [
    {
      "type": "person",
      "confidence": 0.8,
      "evidence": ["email", "social"],
      "source_reliability": 0.85
    },
    {
      "type": "transaction",
      "confidence": 0.6,
      "evidence": ["bank_record"],
      "source_reliability": 0.9
    }
  ],
  "uncertainty_types": ["aleatory", "epistemic", "model", "measurement"],
  "propagation_method": "monte_carlo",
  "confidence_intervals": [0.68, 0.95, 0.99],
  "samples": 10000
});

console.log("Total Uncertainty:", uncertainty.total_uncertainty);
// => 0.31

console.log("95% Confidence Interval:", uncertainty.confidence_intervals["0.95"]);
// => [0.41, 0.89]
```

### MCP Tool: nabla.bayesian_update

```javascript
const update = await mcp_client.call_tool("nabla.bayesian_update", {
  "prior_findings": [
    {
      "type": "person",
      "name": "alice",
      "confidence": 0.7
    }
  ],
  "new_evidence": {
    "finding_id": "person_alice",
    "type": "verification",
    "result": "confirmed",
    "confidence": 0.95,
    "source": "official_document",
    "timestamp": "2024-01-15T10:30:00Z"
  },
  "update_method": "standard",
  "evidence_weight": 0.8,
  "temporal_factor": 0.95
});

console.log("Updated Confidence:", update.updated_findings[0].confidence);
// => 0.83 (from 0.7)
```

### MCP Tool: nabla.aggregate_confidence

```javascript
const aggregated = await mcp_client.call_tool("nabla.aggregate_confidence", {
  "confidence_sources": [
    {
      "source": "prolog_agent",
      "confidence": 0.85,
      "weight": 0.3,
      "reliability": 0.95
    },
    {
      "source": "lean4_agent",
      "confidence": 0.92,
      "weight": 0.4,
      "reliability": 0.98
    },
    {
      "source": "human_expert",
      "confidence": 0.78,
      "weight": 0.3,
      "reliability": 0.85
    }
  ],
  "aggregation_method": "bayesian_fusion",
  "conflict_resolution": "downweight"
});

console.log("Aggregated Confidence:", aggregated.aggregated_confidence);
// => 0.86
```

---

## 9. Complete Investigation Workflow

End-to-end workflow showing all Nabla capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
