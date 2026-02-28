# Epistemic Safeguards Pattern Library
**Version**: 1.0.0
**Origin**: HAWKEYE MVP (2025-12-16)
**Status**: Production Ready

---

## Pattern 1: Opaque Type PII Protection

### Intent
Prevent accidental PII exposure through compile-time type safety and epistemic confidence thresholds.

### Problem
Traditional data structures allow direct field access, making PII leakage possible through:
- Logging sensitive data
- API responses exposing raw fields
- Developer mistakes in data handling
- Insufficient confidence in data accuracy

### Solution
```elixir
defmodule SafeCandidate do
  @opaque t :: %__MODULE__{
    id: String.t(),
    epistemic_confidence: float(),
    abstention: map() | nil,
    # Private PII fields - double underscore convention
    __raw_name: String.t() | nil,
    __raw_email: String.t() | nil,
    __raw_title: String.t() | nil
  }

  @pii_redaction_threshold 0.70

  def display_name(%__MODULE__{epistemic_confidence: conf, __raw_name: name})
    when conf >= @pii_redaction_threshold and not is_nil(name), do: name

  def display_name(_), do: "[REDACTED - Confidence < 70%]"

  def expose_pii(%__MODULE__{epistemic_confidence: conf} = safe)
    when conf >= @pii_redaction_threshold do
    {:ok, %{
      name: safe.__raw_name,
      email: safe.__raw_email,
      title: safe.__raw_title
    }}
  end

  def expose_pii(_), do: {:error, :redacted}
end
```

### Benefits
- **Compile-time safety**: Dialyzer prevents direct field access
- **Fail-closed**: Default to maximum protection
- **Epistemic awareness**: Confidence integrated into type
- **Controlled exposure**: Explicit API for PII access

### Known Uses
- `PrismaticVisitorIntelligence.SafeCandidate`
- Ready for: OSINT sources, compliance modules

---

## Pattern 2: Multi-Level Abstention States

### Intent
Handle uncertainty gracefully with granular fallback strategies based on epistemic confidence.

### Problem
Binary pass/fail decisions lose valuable partial information when confidence is moderate.

### Solution
```elixir
defmodule EpistemicGuard do
  def safe_role_inference(%{abstention: abstention} = inference) do
    case abstention.state do
      # Full confidence - proceed normally
      :proceed ->
        {:ok, inference}

      # Partial confidence - provide cluster-level data
      :role_cluster_only ->
        {:partial, %{
          role_cluster: abstention.role_cluster,
          confidence: inference.confidence_level,
          note: "Cluster-level inference only"
        }}

      # Low confidence - abstain with reason
      :insufficient_confidence ->
        {:abstained, %{
          reason: abstention.reason,
          confidence: inference.confidence_level
        }}

      # No data - hard abstention
      :no_data ->
        {:abstained, %{reason: "Insufficient data for inference"}}
    end
  end
end
```

### Benefits
- **Graceful degradation**: Multiple fallback levels
- **Information preservation**: Partial data better than none
- **Audit trail**: Reasons for abstention tracked
- **Decision transparency**: Clear confidence levels

### Known Uses
- `PrismaticVisitorIntelligence.Guards.EpistemicGuard`
- Ready for: ML models, enrichment pipelines, scoring engines

---

## Pattern 3: Broadway High-Throughput Pipeline

### Intent
Process high-volume events with backpressure, batching, and epistemic validation at scale.

### Problem
Real-time event processing needs to balance throughput with data quality validation.

### Solution
```elixir
defmodule EventPipeline do
  use Broadway

  def start_link(_opts) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {EventProducer, []},
        concurrency: 2,
        rate_limiting: [allowed_messages: 10_000, interval: 1_000]
      ],
      processors: [
        default: [
          concurrency: 10,
          min_demand: 50,
          max_demand: 100
        ]
      ],
      batchers: [
        enrichment: [concurrency: 4, batch_size: 50],
        storage: [concurrency: 2, batch_size: 100],
        analytics: [concurrency: 2, batch_size: 200]
      ]
    )
  end

  def handle_message(_, message, _context) do
    message
    |> validate_epistemic_requirements()
    |> apply_compliance_checks()
    |> route_to_batcher()
  end

  def handle_batch(:enrichment, messages, _batch_info, _context) do
    messages
    |> Enum.map(&enrich_with_epistemic_scoring/1)
    |> trigger_downstream_processing()
  end
end
```

### Benefits
- **Scalability**: 10K+ events/second
- **Backpressure**: Automatic flow control
- **Fault tolerance**: Supervisor tree integration
- **Observability**: Built-in telemetry

### Known Uses
- `PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline`
- Ready for: Streaming pipelines, event sourcing, analytics

---

## Pattern 4: Epistemic Confidence Scoring

### Intent
Quantify uncertainty in data and decisions with consistent confidence metrics.

### Problem
Different data sources have varying reliability levels that must be tracked and propagated.

### Solution
```elixir
defmodule EpistemicScoring do
  @base_confidence %{
    direct_observation: 0.95,
    verified_api: 0.85,
    heuristic_inference: 0.60,
    pattern_matching: 0.50,
    statistical_guess: 0.30
  }

  def calculate_confidence(data_points) do
    data_points
    |> Enum.map(&score_data_point/1)
    |> combine_confidence_scores()
    |> apply_decay_factor()
    |> clamp_to_range()
  end

  defp combine_confidence_scores(scores) do
    # Weighted average with penalty for disagreement
    avg = Enum.sum(scores) / length(scores)
    variance = calculate_variance(scores, avg)
    avg * (1 - variance * 0.5)  # Higher variance = lower confidence
  end
end
```

### Benefits
- **Transparency**: Clear confidence calculation
- **Composability**: Scores combine predictably
- **Decay awareness**: Time-based confidence reduction
- **Standardization**: Consistent 0.0-1.0 range

### Known Uses
- `PrismaticVisitorIntelligence.Scoring.CandidateScorer`
- Ready for: All data processing modules

---

## Implementation Guidelines

### 1. Adoption Checklist
- [ ] Identify PII/sensitive data fields
- [ ] Define confidence thresholds for domain
- [ ] Implement opaque types for sensitive structs
- [ ] Add epistemic guards at boundaries
- [ ] Create abstention state machines
- [ ] Add telemetry for confidence tracking

### 2. Testing Strategy
```elixir
defmodule EpistemicTest do
  use ExUnit.Case

  describe "epistemic safeguards" do
    test "enforces PII redaction below threshold" do
      low_conf = SafeData.new(data, 0.65)
      assert SafeData.display_name(low_conf) =~ "REDACTED"
    end

    test "handles abstention states correctly" do
      assert {:abstained, _} = Guard.safe_access(abstained_data)
      assert {:partial, _} = Guard.safe_access(partial_data)
      assert {:ok, _} = Guard.safe_access(confident_data)
    end
  end
end
```

### 3. Monitoring
- Track confidence distribution
- Alert on high abstention rates
- Monitor PII exposure attempts
- Measure epistemic decay over time

---

## Anti-Patterns to Avoid

### 1. Binary Confidence
❌ `if confidence > 0.5, do: :ok, else: :error`
✅ Use multi-level thresholds with gradual degradation

### 2. Confidence Without Context
❌ `confidence: 0.75`
✅ `confidence: {0.75, source: :api, age_minutes: 30}`

### 3. Silent Redaction
❌ Return empty string when redacted
✅ Return clear indicator: `"[REDACTED - Low Confidence]"`

### 4. Confidence Inflation
❌ Start with high confidence and never reduce
✅ Apply decay factors and variance penalties

---

## Migration Path

### Phase 1: Identify Sensitive Data
```bash
grep -r "email\|phone\|ssn\|name" lib/
```

### Phase 2: Wrap in Opaque Types
```elixir
# Before
defstruct [:email, :name, :phone]

# After
@opaque t :: %__MODULE__{
  __email: String.t(),
  __name: String.t(),
  __phone: String.t(),
  confidence: float()
}
```

### Phase 3: Add Display Functions
```elixir
def display_email(%__MODULE__{confidence: c, __email: e})
  when c >= 0.70, do: e
def display_email(_), do: "[PROTECTED]"
```

### Phase 4: Implement Guards
```elixir
plug EpistemicGuard, threshold: 0.70
```

---

## References

- [HAWKEYE MVP Documentation](../apps/prismatic_visitor_intelligence/README.md)
- [GDPR Article 25 - Data Protection by Design](https://gdpr-info.eu/art-25-gdpr/)
- [Epistemic Logic in Computer Science](https://plato.stanford.edu/entries/logic-epistemic/)
- [Broadway Documentation](https://hexdocs.pm/broadway)

---

*Pattern Library - Epistemic Safeguards*
*Origin: HAWKEYE MVP v1.0*
*Last Updated: 2025-12-16*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
