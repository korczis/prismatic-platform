# Nabla-Infinity FAQ

Frequently asked questions about the Nabla-Infinity (∇∞) framework.

## General Questions

### What is Nabla-Infinity?

Nabla-Infinity (∇∞) is Prismatic's epistemic confidence scoring and multi-modal validation framework. It quantifies confidence and uncertainty in validation results, going beyond simple pass/fail outcomes.

### Why "Nabla-Infinity"?

- **Nabla (∇)**: Mathematical symbol for gradient/change - represents continuous confidence measurement
- **Infinity (∞)**: Represents the infinite regress of meta-epistemic analysis (confidence in confidence in confidence...)

### How is it different from regular validation?

Traditional validation:
```elixir
validate(claim) => {:ok, true} | {:error, false}
```

Nabla-Infinity validation:
```elixir
validate(claim) => {:ok, %{
  status: :validated,
  confidence: 0.87,        # How confident?
  uncertainty: 0.13,       # How uncertain?
  meta_confidence: 0.85    # How confident in the confidence?
}}
```

### When should I use Nabla-Infinity?

**Use Nabla when:**
- Decisions require risk quantification (e.g., financial compliance, legal reasoning)
- Evidence comes from multiple sources with varying reliability
- You need to track uncertainty explicitly
- Historical calibration is important
- Evidence accumulates over time and confidence needs updating

**Don't use Nabla when:**
- Simple binary validation is sufficient
- Performance is critical and confidence is unnecessary
- Rules are deterministic (no uncertainty)

---

## Tri-Modal Validation

### What are the three validation modes?

1. **Prolog (35% weight)**: Logical consistency checking via forward-chaining inference
2. **Lean4 (40% weight)**: Formal proof verification with type checking
3. **Nabla (25% weight)**: Epistemic confidence assessment

### Why these specific weights?

- **Lean4 (40%)**: Highest weight because formal proofs provide strongest guarantees
- **Prolog (35%)**: Second highest for logical consistency
- **Nabla (25%)**: Supplementary epistemic analysis

Weights are configurable and can be adjusted per domain:
```elixir
# OSINT investigations (emphasize epistemic confidence)
%{prolog: 0.25, lean4: 0.35, nabla: 0.40}

# Financial compliance (emphasize formal proof)
%{prolog: 0.30, lean4: 0.50, nabla: 0.20}
```

### Can I use only one validator?

Yes! Specify `validation_type`:
```elixir
%{validation_type: :prolog_only}  # Only Prolog
%{validation_type: :lean_only}    # Only Lean4
%{validation_type: :nabla_only}   # Only Nabla
%{validation_type: :tri_modal}    # All three (default)
```

### What happens if one validator fails?

The system uses **graceful degradation**:
1. Circuit breaker opens for the failing validator
2. Validation continues with remaining validators
3. Confidence is recalculated using available results
4. Overall status reflects partial success

```elixir
# Example: Nabla fails, Prolog and Lean4 succeed
%{
  status: :completed,
  overall_confidence: 0.89,  # Recalculated without Nabla
  individual_results: %{
    prolog: %{status: :validated, confidence: 0.95},
    lean: %{status: :validated, confidence: 0.92},
    nabla: %{status: :error, error: :circuit_open}
  }
}
```

---

## Confidence Scoring

### What confidence scoring methods are available?

Five methods, each with different strengths:

1. **Bayesian** (`:bayesian`): Builds Bayesian networks, handles dependencies
2. **Frequentist** (`:frequentist`): Based on historical accuracy
3. **Fuzzy Logic** (`:fuzzy`): Uses fuzzy inference rules
4. **Dempster-Shafer** (`:dempster_shafer`): Combines belief functions
5. **Information-Theoretic** (`:information_theoretic`): Based on entropy

**Recommendation**: Use `:bayesian` for most cases (it's the default).

### How are confidence scores calculated?

Depends on the method. For Bayesian (most common):

```elixir
# 1. Build Bayesian network from findings
network = build_bayesian_network(findings)

# 2. Initialize prior beliefs
priors = initialize_priors(findings, prior_knowledge)

# 3. Calculate likelihood from evidence
likelihood = calculate_likelihood(findings, evidence_strength)

# 4. Compute posterior using Bayes' theorem
posterior = compute_posterior(network, priors, likelihood)

# 5. Extract confidence scores
confidence = extract_confidence(posterior)
```

### What's "meta-confidence"?

Meta-confidence is **confidence in the confidence score itself**. It measures how reliable the confidence assessment is.

High meta-confidence (>0.85) means:
- The confidence model is well-calibrated
- Evidence quality is high
- Low variance in posterior distribution

Low meta-confidence (<0.70) means:
- Model uncertainty
- Conflicting evidence
- High variance in estimates

### How do I interpret confidence scores?

General guidelines:

| Confidence | Interpretation | Action |
|------------|---------------|--------|
| 0.95+ | Very high confidence | Proceed with high assurance |
| 0.85-0.94 | High confidence | Proceed normally |
| 0.70-0.84 | Medium confidence | Proceed with caution |
| 0.50-0.69 | Low confidence | Investigate further |
| <0.50 | Very low confidence | Do not proceed |

**Important**: Always check meta-confidence and uncertainty alongside overall confidence.

---

## Uncertainty Quantification

### What are the four types of uncertainty?

1. **Aleatory**: Inherent randomness in the data (irreducible)
2. **Epistemic**: Lack of knowledge/evidence (reducible with more data)
3. **Model**: Uncertainty in the confidence models themselves
4. **Measurement**: Uncertainty in observations and measurements

### Why track uncertainty separately from confidence?

Confidence and uncertainty are related but distinct:
- **High confidence, low uncertainty**: Strong, reliable result
- **High confidence, high uncertainty**: May be overconfident - investigate
- **Low confidence, low uncertainty**: Genuinely low likelihood
- **Low confidence, high uncertainty**: Need more evidence

### How is total uncertainty calculated?

```elixir
# Root sum of squares (RSS) method
total_uncertainty = :math.sqrt(
  aleatory² + epistemic² + model² + measurement²
)

# Example:
# aleatory: 0.15
# epistemic: 0.23
# model: 0.08
# measurement: 0.12
# total: sqrt(0.15² + 0.23² + 0.08² + 0.12²) = 0.31
```

### What are confidence intervals?

Confidence intervals show the range where the true confidence likely falls:

```elixir
confidence_intervals: %{
  0.68 => [0.58, 0.89],  # 68% chance true confidence is in this range
  0.95 => [0.41, 0.96],  # 95% chance
  0.99 => [0.28, 0.99]   # 99% chance
}
```

Wider intervals indicate higher uncertainty.

---

## Bayesian Updates

### When should I use Bayesian updates?

Use Bayesian updates when:
- New evidence arrives after initial scoring
- Investigation is ongoing with incremental evidence
- You want to refine confidence without rescoring everything

### How do updates work?

```elixir
# Prior belief
P(H) = 0.7  # Initial confidence

# New evidence arrives
P(E|H) = 0.95  # Likelihood of evidence given hypothesis

# Bayesian update
P(H|E) = P(E|H) * P(H) / P(E)
       = 0.95 * 0.7 / 0.5  # Assuming P(E) = 0.5
       = 0.83  # Updated confidence
```

With weighting factors:
```elixir
# evidence_weight: How much to trust new evidence (0.0-1.0)
# temporal_factor: Decay factor for old evidence (0.0-1.0)

updated = (prior + evidence * weight * temporal) / (1 + weight * temporal)
```

### Can I chain multiple updates?

Yes! Each update becomes the prior for the next:

```elixir
initial = 0.6
|> update_with_email_verification()  # => 0.72
|> update_with_document_check()      # => 0.85
|> update_with_biometric_match()     # => 0.94
```

---

## L1-L12 Consciousness System

### What are the 12 epistemic layers?

```
L1:  PERCEPTION      - Raw data intake
L2:  CONTEXT         - Situational awareness
L3:  INTENCE         - Goal formation
L4:  MEMORY          - Pattern storage
L5:  CAUSALITY       - Cause-effect
L6:  LOGIC           - Formal reasoning
L7:  DEDUCTION       - Conclusions
L8:  REFLECTION      - Self-awareness
L9:  METACOGNITION   - Meta-thinking
L10: COHERENCE       - System consistency
L11: SYNCHRONY       - Temporal coordination
L12: TRANSCENDENCE   - Emergent insights
```

### Which consciousness level should I use?

| Level | Use Case | Resources |
|-------|----------|-----------|
| **L6 (Standard)** | Routine validations | 512MB, 1K nodes |
| **L8 (Advanced)** | Complex investigations | 1GB, 2K nodes |
| **L10 (Expert)** | High-stakes decisions | 1GB, 5K nodes |
| **L12 (Singularity)** | Research, experimental | 2GB, 10K nodes |

**Recommendation**: Start with L6, upgrade to L8 for complex cases.

### What's the difference between levels?

Higher levels unlock advanced features:

```elixir
# L6 - Standard
[meta_epistemic_analysis: false]

# L8 - Advanced
[
  meta_epistemic_analysis: true,
  self_referential_confidence: true
]

# L12 - Singularity
[
  meta_epistemic_analysis: true,
  self_referential_confidence: true,
  infinite_regress_handling: true,
  trans_ontological_uncertainty: true,
  consciousness_aware_aggregation: true
]
```

### Do layers affect performance?

Yes:
- Higher layers use more memory and computation
- L12 can be 2-4x slower than L6
- L12 supports larger Bayesian networks (10K vs 1K nodes)

Use the appropriate level for your needs - don't default to L12.

---

## Meta-Epistemic Analysis

### What is meta-epistemic analysis?

Meta-epistemic analysis evaluates **confidence in the confidence scores**. It checks:
- **Calibration**: Do 80% confidence predictions come true 80% of the time?
- **Overconfidence**: Is the system too optimistic?
- **Underconfidence**: Is the system too pessimistic?
- **Reliability**: Overall prediction accuracy

### How often should I calibrate?

Calibration frequency depends on usage:
- **Weekly**: High-volume production systems
- **Bi-weekly**: Standard investigation systems
- **Monthly**: Low-volume or research systems

Minimum calibration data:
- 100 data points per calibration bin
- For 10 bins: 1,000 historical validations minimum

### What's a good calibration score?

| Score | Interpretation |
|-------|---------------|
| 0.95+ | Excellent calibration |
| 0.85-0.94 | Good calibration |
| 0.70-0.84 | Fair calibration - monitor |
| <0.70 | Poor calibration - recalibrate |

### What's the Brier score?

The Brier score measures prediction accuracy (lower is better):

```elixir
brier_score = mean((predicted - actual)²)

# 0.00 = perfect predictions
# 0.25 = random guessing
# 0.50 = worst possible
```

**Target**: <0.20 for good performance

---

## Performance & Scaling

### How fast is Nabla-Infinity?

Typical latencies:
- Tri-modal validation: 200-500ms
- Confidence scoring: 50-250ms
- Uncertainty quantification: 100-400ms
- Bayesian update: 25-100ms

Factors affecting speed:
- Number of findings
- Bayesian network size
- Monte Carlo samples (for uncertainty)
- Consciousness level

### Can I run multiple validations concurrently?

Yes! The orchestrator supports up to 100 concurrent sessions:

```elixir
# All run in parallel
tasks = Enum.map(1..50, fn i ->
  Task.async(fn ->
    Orchestrator.validate(build_request(i))
  end)
end)

results = Task.await_many(tasks)
```

### How much memory does it use?

Per NablaEngine instance:
- Base: 256MB
- L1-L6: 512MB
- L7-L8: 1GB
- L9-L10: 1GB (larger networks)
- L11-L12: 2GB

### Can I adjust timeouts?

Yes, in configuration:

```elixir
config :prismatic, Prismatic.Validation.Policy,
  timeout_overrides: %{
    prolog: 20_000,  # 20 seconds
    lean4: 25_000,   # 25 seconds
    nabla: 30_000    # 30 seconds
  }
```

---

## Error Handling

### What happens when validation fails?

Validation can fail for several reasons:

```elixir
# Timeout
{:ok, %{status: :timeout}}

# Validation failed
{:ok, %{status: :failed}}

# Individual validator error
{:ok, %{
  status: :completed,
  individual_results: %{
    nabla: %{status: :error, error: :circuit_open}
  }
}}
```

Handle with pattern matching:
```elixir
case Orchestrator.get_result(session_id) do
  {:ok, %{status: :completed, overall_confidence: conf}} ->
    handle_success(conf)
  
  {:ok, %{status: :failed}} ->
    handle_failure()
  
  {:ok, %{status: :timeout}} ->
    handle_timeout()
end
```

### What are circuit breakers?

Circuit breakers prevent cascading failures:

- **:closed** (healthy): Validator operates normally
- **:open** (failing): Validator is skipped automatically
- **:half_open** (recovering): Validator is being tested

Check circuit breaker status:
```elixir
{:ok, health} = Orchestrator.health()
IO.inspect(health.circuit_breakers)
# => %{prolog: :closed, lean: :closed, nabla: :open}
```

### How do I debug low confidence scores?

Check these factors:

```elixir
# 1. Source reliability
%{source_reliability: 0.9}  # Should be high (>0.7)

# 2. Evidence count
%{evidence: ["e1", "e2", "e3"]}  # More evidence = higher confidence

# 3. Prior beliefs
prior_knowledge: %{"finding_id" => 0.7}  # Avoid overly pessimistic priors

# 4. Temporal decay
temporal_decay: 1.0  # 1.0 = no decay, <1.0 = evidence loses value over time

# 5. Evidence strength
evidence_strength: 1.2  # >1.0 boosts evidence impact
```

---

## Configuration

### How do I adjust validator weights?

```elixir
# config/config.exs
config :prismatic, Prismatic.Validation.Policy,
  confidence_weights: %{
    prolog: 0.35,  # Adjust these
    lean4: 0.40,   # Must sum to 1.0
    nabla: 0.25
  }
```

### Can weights change at runtime?

Currently no - weights are set at compile time. For dynamic weighting, use confidence aggregation:

```elixir
# Manually aggregate with custom weights
sources = [
  %{source: "prolog", confidence: 0.85, weight: 0.5},  # Custom weight
  %{source: "lean4", confidence: 0.92, weight: 0.3},
  %{source: "nabla", confidence: 0.88, weight: 0.2}
]

{:ok, result} = NablaEngine.aggregate_confidence(engine, sources)
```

### How do I tune for my specific domain?

1. **Collect historical data** in your domain
2. **Run meta-analysis** to check calibration
3. **Adjust weights** based on validator performance
4. **Re-calibrate** and measure improvement

```elixir
# Example: OSINT domain shows Nabla performs best
# Increase Nabla weight
%{prolog: 0.25, lean4: 0.35, nabla: 0.40}
```

---

## Advanced Topics

### What's the difference between aleatory and epistemic uncertainty?

**Aleatory uncertainty** (inherent randomness):
- Cannot be reduced with more data
- Example: Coin flip has inherent 50% uncertainty
- Measured by variance in data

**Epistemic uncertainty** (lack of knowledge):
- Can be reduced with more evidence
- Example: Unknown person becomes known with ID verification
- Measured by evidence count and quality

### How does uncertainty propagation work?

Three methods:

1. **Monte Carlo** (`:monte_carlo`): Sample-based, accurate, slow
2. **Analytical** (`:analytical`): Formula-based, fast, approximation
3. **Hybrid** (`:hybrid`): Combines both approaches

```elixir
# Monte Carlo (recommended for complex cases)
propagation_method: :monte_carlo,
samples: 10_000

# Analytical (recommended for speed)
propagation_method: :analytical
```

### Can I create custom confidence models?

Currently, confidence models are built-in. For custom models:

1. Subclass `NablaEngine`
2. Override scoring methods
3. Register with orchestrator

This is advanced usage - contact the team for guidance.

### How does blackboard integration work?

NablaAgent automatically posts results to the blackboard:

```elixir
# Confidence scoring result posted as blackboard frame
frame = %{
  id: "nabla_confidence_#{task_id}",
  type: :confidence_scoring_result,
  level: :analysis,
  content: %{
    overall_confidence: 0.87,
    method: :bayesian,
    individual_scores: [...]
  }
}

Blackboard.post_frame(frame)
```

Other agents can subscribe to these frames.

---

## Troubleshooting

### Why am I getting timeouts?

Common causes:

1. **Large Bayesian networks**: Reduce `max_network_size`
2. **High Monte Carlo samples**: Reduce `samples` parameter
3. **Complex networks**: Use `:analytical` propagation instead of `:monte_carlo`
4. **Low timeout**: Increase timeout configuration

```elixir
# Quick fix: reduce computational complexity
{:ok, engine} = NablaEngine.start_link(
  max_network_size: 500,      # Down from 1000
  calibration_samples: 5_000  # Down from 10_000
)
```

### Why is my calibration score low?

Requirements for good calibration:
- **Sufficient data**: 100+ points per calibration bin (1000+ total for 10 bins)
- **Diverse data**: Cover full confidence range (0.0-1.0)
- **Ground truth**: Actual outcomes must be accurate

If calibration is poor:
```elixir
# 1. Collect more data
# 2. Use fewer bins if data is sparse
calibration_bins: 5  # Down from 10

# 3. Check for systematic bias
if analysis.overconfidence_bias > 0.1 do
  # Apply correction factor
  adjusted_confidence = raw_confidence * 0.9
end
```

### Circuit breaker is open - what now?

Circuit breakers open after repeated failures:

```elixir
# Check health
{:ok, health} = Orchestrator.health()

# If circuit is open
if health.circuit_breakers.nabla == :open do
  # Options:
  # 1. Wait for automatic reset (happens after cool-down period)
  # 2. Restart the orchestrator
  # 3. Use other validators only
  
  # Check what caused the failures
  IO.inspect(health.failure_counts.nabla)
end
```

---

## Best Practices

### What confidence threshold should I use?

Depends on risk tolerance:

```elixir
# Critical decisions (financial, legal, safety)
min_confidence: 0.95
min_meta_confidence: 0.90

# Important decisions (operational)
min_confidence: 0.85
min_meta_confidence: 0.80

# Routine decisions
min_confidence: 0.70
min_meta_confidence: 0.70

# Exploratory (research)
min_confidence: 0.50
min_meta_confidence: 0.60
```

### Should I always use tri-modal validation?

No. Choose based on needs:

**Use tri-modal when:**
- Decision is high-stakes
- Multiple validation perspectives valuable
- Redundancy is important

**Use single validator when:**
- Performance is critical
- Only one validation type is relevant
- Redundancy is unnecessary

### How often should I recalibrate?

Calibration schedule:

- **Production systems**: Weekly analysis, monthly recalibration
- **Standard systems**: Bi-weekly analysis, quarterly recalibration
- **Research systems**: Monthly analysis, as-needed recalibration

Monitor calibration drift:
```elixir
if calibration_score < (baseline - 0.05) do
  schedule_recalibration()
end
```

### How do I handle conflicting evidence?

Use conflict resolution strategies:

```elixir
# :ignore - Use all sources as-is
conflict_resolution: :ignore

# :downweight - Reduce weight of conflicting sources
conflict_resolution: :downweight  # Recommended

# :investigate - Flag for manual review
conflict_resolution: :investigate
```

---

## Integration

### Can I use Nabla with Phoenix LiveView?

Yes! Example LiveView integration:

```elixir
defmodule MyAppWeb.InvestigationLive do
  use MyAppWeb, :live_view
  
  alias Prismatic.Validation.Orchestrator
  
  def handle_event("validate", params, socket) do
    request = build_validation_request(params)
    
    {:ok, session_id} = Orchestrator.validate(request)
    {:ok, result} = Orchestrator.get_result(session_id)
    
    socket = 
      socket
      |> assign(:confidence, result.overall_confidence)
      |> assign(:validation_status, result.status)
    
    {:noreply, socket}
  end
end
```

### Can external systems use Nabla?

Yes, via MCP tools:

```javascript
// External JavaScript/Python/etc via MCP
const result = await mcp_client.call_tool("nabla.score_confidence", {
  findings: [...],
  method: "bayesian"
});
```

### How do I integrate with existing workflows?

Pattern:

```elixir
defmodule MyWorkflow do
  def process(data) do
    data
    |> extract_findings()
    |> validate_with_nabla()
    |> make_decision()
    |> execute_action()
  end
  
  defp validate_with_nabla(findings) do
    {:ok, engine} = NablaEngine.start_link()
    {:ok, result} = NablaEngine.score_confidence(engine, findings)
    {findings, result.overall_confidence}
  end
  
  defp make_decision({findings, confidence}) do
    if confidence > 0.85 do
      {:proceed, findings}
    else
      {:investigate_further, findings}
    end
  end
end
```

---

## Common Patterns

### Pattern: Validation with Fallback

```elixir
def validate_with_fallback(request) do
  case Orchestrator.validate(request) do
    {:ok, session_id} ->
      case Orchestrator.get_result(session_id) do
        {:ok, %{overall_confidence: conf}} when conf > 0.8 ->
          {:ok, :validated, conf}
        
        {:ok, %{overall_confidence: conf}} ->
          # Fallback to manual review
          {:manual_review, conf}
      end
    
    {:error, reason} ->
      # Fallback to simple validation
      simple_validate(request)
  end
end
```

### Pattern: Evidence Accumulation

```elixir
def accumulate_evidence(initial_findings, evidence_stream) do
  {:ok, engine} = NablaEngine.start_link()
  
  # Initial scoring
  {:ok, initial_result} = NablaEngine.score_confidence(engine, initial_findings)
  
  # Update as evidence arrives
  Enum.reduce(evidence_stream, initial_findings, fn new_evidence, current_findings ->
    {:ok, updated} = NablaEngine.bayesian_update(
      engine,
      current_findings,
      new_evidence,
      evidence_weight: calculate_evidence_weight(new_evidence)
    )
    
    updated.updated_findings
  end)
end

defp calculate_evidence_weight(evidence) do
  case evidence.source do
    "government_database" -> 0.95
    "social_media" -> 0.60
    "third_party_api" -> 0.75
    _ -> 0.70
  end
end
```

### Pattern: Threshold-Based Decision Tree

```elixir
def make_decision(confidence, meta_confidence, uncertainty) do
  cond do
    confidence > 0.95 and meta_confidence > 0.90 and uncertainty < 0.05 ->
      {:high_confidence, "Proceed immediately"}
    
    confidence > 0.85 and meta_confidence > 0.80 and uncertainty < 0.15 ->
      {:medium_high, "Proceed with standard monitoring"}
    
    confidence > 0.70 and meta_confidence > 0.70 and uncertainty < 0.30 ->
      {:medium, "Proceed with enhanced monitoring"}
    
    confidence > 0.50 ->
      {:low, "Manual review required"}
    
    true ->
      {:very_low, "Do not proceed"}
  end
end
```

---

## Tips & Tricks

### Tip 1: Use Prior Knowledge Effectively

```elixir
# Don't start from scratch - use domain knowledge
prior_knowledge: %{
  "person_alice" => 0.7,  # Known person: higher prior
  "person_unknown" => 0.3  # Unknown: lower prior
}
```

### Tip 2: Weight Evidence by Source

```elixir
# Calculate evidence strength based on source quality
evidence_strength = case source_type do
  "government_database" -> 1.5
  "verified_third_party" -> 1.2
  "social_media" -> 0.8
  "unverified" -> 0.5
end
```

### Tip 3: Monitor Meta-Confidence

```elixir
# Don't just check confidence - check meta-confidence too
if confidence > 0.8 and meta_confidence < 0.6 do
  Logger.warning("High confidence but low meta-confidence - investigate model reliability")
end
```

### Tip 4: Use Appropriate Propagation Methods

```elixir
# Fast cases: analytical propagation
propagation_method: :analytical  # ~50ms

# Accurate cases: Monte Carlo with adequate samples
propagation_method: :monte_carlo,
samples: 10_000  # ~200ms

# Complex cases: hybrid approach
propagation_method: :hybrid,
samples: 5_000  # ~100ms
```

### Tip 5: Batch Related Validations

```elixir
# Instead of validating one at a time:
# ❌ validate(finding1), validate(finding2), validate(finding3)

# Validate together:
# ✅ validate([finding1, finding2, finding3])

# NablaEngine can model dependencies between findings
{:ok, result} = NablaEngine.score_confidence(
  engine,
  [finding1, finding2, finding3],  # Analyzed together
  method: :bayesian  # Can detect dependencies
)
```

---

## Next Steps

- **[Main Architecture Documentation](../NABLA_INFINITY_ARCHITECTURE.md)** - Complete technical details
- **[Quickstart Guide](./QUICKSTART.md)** - Get started in 5 minutes
- **[FAQ](./FAQ.md)** - Common questions
- **[Theory Documentation](./theory/)** - Theoretical foundations

## Need Help?

- Check [Troubleshooting](../NABLA_INFINITY_ARCHITECTURE.md#troubleshooting) section
- Review [test examples](../../apps/prismatic/test/prismatic/agents/validation/nabla_agent_test.exs)
- Open an issue for bugs or feature requests

---

**Last Updated:** 2025-10-12  
**Maintained By:** Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
