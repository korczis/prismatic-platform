# AI DRIFT QEVE-LITE ENTERPRISE V2 – UNIFIED IMPLEMENTATION PLAN

**Document Version**: 1.2
**Date**: 2026-02-12
**Classification**: Technical Implementation Plan
**Target Release**: AI Drift Enterprise v2

---

## 1. Scope Definition

### 1.1 Exact Product Boundary

QEVE-Lite is a deterministic epistemic evaluation layer within AI Drift that computes quantified metrics on epistemic state windows. The system processes aggregated window data and outputs structured numeric assessments.

### 1.2 What QEVE-Lite Evaluates

- **Epistemic Consistency**: Measures coherence of confidence patterns within time windows
- **Rule Validation**: Executes configurable threshold checks against epistemic metrics
- **Uncertainty Amplification**: Calculates deterministic uncertainty scaling factors
- **Risk Classification**: Maps metrics to discrete risk categories

### 1.3 What QEVE-Lite Explicitly Does NOT Do

- **Model Intervention**: No automatic modification of AI model parameters or behavior
- **Decision Blocking**: No prevention or alteration of AI system outputs
- **Compliance Certification**: No guarantee of regulatory compliance
- **Predictive Analytics**: No forecasting of future epistemic states
- **Causal Analysis**: No determination of causation in epistemic changes
- **Statistical Inference**: No Monte Carlo sampling or probabilistic modeling

### 1.4 Responsibility Separation

**QEVE-Lite Responsibility**:
- Compute deterministic metrics from provided input data
- Execute rule-based validation against configurable thresholds
- Generate structured assessment outputs
- Maintain audit trail of evaluations

**External System Responsibility**:
- Interpretation of QEVE-Lite outputs
- Governance actions based on assessments
- Regulatory compliance implementation
- Business decision making from metrics

### 1.5 Deterministic Nature Declaration

All QEVE-Lite computations are deterministic functions. Given identical inputs and configuration, the system produces identical outputs. No randomness, machine learning inference, or non-deterministic processes are used in metric calculations.

**Deterministic Boundaries**:
- All metric calculations are pure functions with no side effects
- Time dependencies are explicitly injected as parameters
- No reliance on system time within pure computation paths
- Configuration state is snapshot at evaluation start
- No external I/O within metric calculation boundaries

---

## 2. Architectural Overview

### 2.1 Current AI Drift Processing Flow

```
Event Ingestion
       ↓
AppAiDrift.Epistemic.Engine.process_event/1
       ↓
compute_new_epistemic_state/7
       ↓
calculate_new_state/5 → [confidence, uncertainty, entropy, coherence]
       ↓
save_state/1 → epistemic_state (database)
       ↓
check_bifurcation/4
       ↓
update_persistence_windows/2
```

### 2.2 Exact Hook Location in Epistemic.Engine

**File**: `apps/app_ai_drift/lib/ai_drift/epistemic/engine.ex`
**Function**: `compute_new_epistemic_state/7`
**Line**: After `save_state(new_state)` success, before `check_bifurcation/4`

**Integration Point**:
```elixir
{:ok, saved_state} <- save_state(new_state),
:ok <- maybe_evaluate_qeve_lite(saved_state, event),  # NEW HOOK
:ok <- check_bifurcation(current_state, saved_state, bucket_start, bucket_size_sec),
```

### 2.3 Text-Based Call Graph

```
process_event/1
    └─> compute_new_epistemic_state/7
            └─> save_state/1
            └─> maybe_evaluate_qeve_lite/2  [NEW]
                    └─> feature_enabled?/2
                    └─> AppAiDrift.QeveLite.evaluate_async/3
                            └─> WindowAggregator.aggregate/2
                            └─> AppAiDrift.QeveLite.evaluate/2
                                    └─> EcsCalculator.calculate/2
                                    └─> TrinityLiteValidator.validate/2
                                    └─> UamCalculator.calculate/3
                                    └─> derive_epistemic_risk_index/3
                            └─> store_audit_record/2
            └─> check_bifurcation/4
```

### 2.4 Sync vs Async Decision

**Implementation**: Asynchronous evaluation

**Rationale**:
- Main epistemic processing remains unblocked
- QEVE-Lite results available for subsequent API calls
- Performance isolation prevents metric calculation from affecting core drift detection
- Async task failures do not compromise primary drift functionality

**Execution Model**:
```elixir
defp maybe_evaluate_qeve_lite(epistemic_state, event) do
  if feature_enabled?(:qeve_lite, event.tenant_id) do
    Task.Supervisor.start_child(
      AppAiDrift.TaskSupervisor,
      AppAiDrift.QeveLite,
      :evaluate_async,
      [epistemic_state, event, DateTime.utc_now()]
    )
  end
  :ok
end
```

### 2.5 Data Flow Diagram (Text-Based)

```
Epistemic State (Input) + Evaluation Timestamp
    ↓
WindowAggregator (reads persisted buckets)
    ↓
WindowMetrics Builder
    ↓
QEVE-Lite Evaluation Engine
    ├─> ECS Calculator → confidence_consistency_score
    ├─> TLV Validator → rule_validation_status
    ├─> UAM Calculator → uncertainty_amplification_value
    └─> Risk Indexer → epistemic_risk_category
    ↓
QeveLiteResult (Output)
    ↓
Audit Logger (Async)
    ↓
Storage (Database primary + ETS cache)
```

---

## 3. Window Aggregation Specification

### 3.1 Aggregation Source

**Primary Data Source**: Persisted epistemic state buckets in database

**Schema**:
```elixir
# Table: epistemic_states
# Indexes: (tenant_id, system_id, bucket_start), (tenant_id, inserted_at)
defmodule AppAiDrift.Core.EpistemicState do
  schema "epistemic_states" do
    field :tenant_id, :string
    field :system_id, :string
    field :bucket_start, :utc_datetime_usec
    field :bucket_size_sec, :integer, default: 300  # 5 minutes
    field :confidence, :float
    field :uncertainty, :float
    field :entropy, :float
    field :coherence, :float
    field :contradiction_ratio, :float
    field :event_count, :integer
    timestamps(type: :utc_datetime_usec)
  end
end
```

**Fallback Source**: None - evaluation skipped if data unavailable

### 3.2 Window Boundary Definition

**Time Window**: Configurable, default 5 minutes (300 seconds)

**Boundary Semantics**:
- **Start**: Inclusive (`>=`)
- **End**: Exclusive (`<`)
- **Alignment**: Unix epoch modulo window size

**Boundary Calculation**:
```elixir
defp calculate_window_boundaries(evaluation_time, window_size_sec) do
  epoch_seconds = DateTime.to_unix(evaluation_time)
  window_start_unix = div(epoch_seconds, window_size_sec) * window_size_sec
  window_end_unix = window_start_unix + window_size_sec

  window_start = DateTime.from_unix!(window_start_unix)
  window_end = DateTime.from_unix!(window_end_unix)

  {window_start, window_end}
end
```

**Example**:
```
evaluation_time = 2026-02-12T10:32:47Z
window_size = 300 seconds
window_start = 2026-02-12T10:30:00Z (inclusive)
window_end   = 2026-02-12T10:35:00Z (exclusive)
```

### 3.3 Aggregation Algorithm

**Step 1: Retrieve Bucket Data**
```elixir
defp fetch_buckets(tenant_id, system_id, window_start, window_end) do
  query = from(e in EpistemicState,
    where: e.tenant_id == ^tenant_id and
           e.system_id == ^system_id and
           e.bucket_start >= ^window_start and
           e.bucket_start < ^window_end,
    order_by: [asc: e.bucket_start]
  )
  Repo.all(query)
end
```

**Step 2: Compute Weighted Averages**
```elixir
defp aggregate_metrics(buckets) when is_list(buckets) and length(buckets) > 0 do
  total_events = Enum.sum(Enum.map(buckets, & &1.event_count))

  # Weighted by event count
  confidence_avg = weighted_average(buckets, :confidence, :event_count)
  uncertainty_avg = weighted_average(buckets, :uncertainty, :event_count)
  coherence_avg = weighted_average(buckets, :coherence, :event_count)

  # Trend analysis
  confidence_trend = Enum.map(buckets, & &1.confidence)
  coherence_values = Enum.map(buckets, & &1.coherence)

  # Temporal variance
  temporal_variance = calculate_temporal_variance(confidence_trend)

  %WindowMetrics{
    confidence_avg: confidence_avg,
    uncertainty_avg: uncertainty_avg,
    coherence_avg: coherence_avg,
    confidence_trend: confidence_trend,
    coherence_values: coherence_values,
    temporal_variance: temporal_variance,
    sample_count: total_events
  }
end

defp weighted_average(buckets, metric_key, weight_key) do
  total_weight = Enum.sum(Enum.map(buckets, &Map.get(&1, weight_key)))

  if total_weight > 0 do
    weighted_sum = Enum.reduce(buckets, 0.0, fn bucket, acc ->
      value = Map.get(bucket, metric_key)
      weight = Map.get(bucket, weight_key)
      acc + (value * weight)
    end)
    weighted_sum / total_weight
  else
    0.0
  end
end
```

**Step 3: Normalize to Target Range**
```elixir
defp normalize_metrics(%WindowMetrics{} = metrics) do
  %{metrics |
    confidence_avg: clamp(metrics.confidence_avg, 0.0, 1.0),
    uncertainty_avg: clamp(metrics.uncertainty_avg, 0.0, 1.0),
    coherence_avg: clamp(metrics.coherence_avg, 0.0, 1.0),
    temporal_variance: max(0.0, metrics.temporal_variance)
  }
end
```

### 3.4 Concurrency Guarantees

**Read Isolation**: `READ COMMITTED` transaction isolation level

**Write Strategy**: QEVE-Lite is read-only consumer, never writes to epistemic_states table

**Deterministic Fetch Strategy**:
```elixir
defp calculate_evaluation_window(current_time, window_size_sec) do
  {current_window_start, _} = calculate_window_boundaries(current_time, window_size_sec)

  # Evaluate previous window (N-1) to ensure all data is persisted
  previous_window_start = DateTime.add(current_window_start, -window_size_sec, :second)
  previous_window_end = current_window_start

  {previous_window_start, previous_window_end}
end
```

**No Retry Logic**: Single deterministic fetch only. If data unavailable, evaluation skipped.

**Timeout Protection**: Maximum 2 seconds for bucket retrieval

### 3.5 Late Event Handling

**Policy**: Late events (arriving after window closes) are not included

**Rationale**: Deterministic evaluation requires stable window boundaries

**Mitigation**: Evaluation occurs on window N-1 to allow event settlement time

**Implementation**: See `calculate_evaluation_window/2` above - always evaluates previous closed window

### 3.6 Empty Window Behavior

**Detection**:
```elixir
defp handle_empty_window([], tenant_id) do
  {:error, :empty_window, "No epistemic data in window for tenant #{tenant_id}"}
end
```

**Response**: Return error tuple, log warning, increment monitoring counter

**Monitoring**: Track empty window rate per tenant to detect data pipeline issues

### 3.7 Minimum Sample Threshold

**Default Threshold**: 5 events per window

**Validation**:
```elixir
defp validate_sample_count(%WindowMetrics{sample_count: count}, min_threshold) do
  if count >= min_threshold do
    :ok
  else
    {:error, :insufficient_samples, "Only #{count} events in window, minimum #{min_threshold} required"}
  end
end
```

**Configuration**: Per-tenant configurable via `min_sample_threshold` setting

### 3.8 Idempotency Guarantees

**Requirement**: Same evaluation time + same window boundaries = identical result

**Implementation**:
```elixir
# Evaluation cache with TTL
defp maybe_cached_evaluation(tenant_id, system_id, evaluation_time) do
  cache_key = {tenant_id, system_id, evaluation_time}

  case :ets.lookup(:qeve_lite_eval_cache, cache_key) do
    [{^cache_key, result, cached_at}] ->
      if DateTime.diff(DateTime.utc_now(), cached_at, :second) < 300 do
        {:ok, result}  # Return cached result
      else
        :cache_miss  # Expired, re-evaluate
      end

    [] ->
      :cache_miss
  end
end
```

**Cache Invalidation**: 5-minute TTL, cleared on configuration change

**Deterministic Guarantee**: Evaluation function is pure - same WindowMetrics input produces identical QeveLiteResult output

---

## 4. Module Structure

### 4.1 Namespace: `AppAiDrift.QeveLite`

### 4.2 Module Definitions

#### 4.2.1 `qeve_lite.ex` (Main Interface)

**Public API**:
```elixir
@spec evaluate(WindowMetrics.t(), DateTime.t()) :: {:ok, QeveLiteResult.t()} | {:error, term()}
@spec evaluate_async(EpistemicState.t(), Event.t(), DateTime.t()) :: :ok
@spec get_result(String.t(), String.t(), DateTime.t()) :: {:ok, QeveLiteResult.t()} | {:error, :not_found}
```

**Function Signatures**:
```elixir
def evaluate(%WindowMetrics{} = metrics, evaluation_time \\ DateTime.utc_now()) do
  with {:ok, ecs} <- EcsCalculator.calculate(metrics, evaluation_time),
       {:ok, tlv} <- TrinityLiteValidator.validate(metrics, evaluation_time),
       {:ok, uam} <- UamCalculator.calculate(metrics, ecs, evaluation_time),
       {:ok, eri} <- derive_epistemic_risk_index(ecs, tlv, uam) do
    result = %QeveLiteResult{
      epistemic_consistency_score: ecs,
      trinity_lite_status: tlv,
      uncertainty_amplification_metric: uam,
      epistemic_risk_index: eri,
      computed_at: evaluation_time,
      config_version: get_config_version(metrics.tenant_id)
    }
    {:ok, result}
  end
end

def evaluate_async(epistemic_state, event, evaluation_time) do
  {window_start, window_end} = calculate_evaluation_window(evaluation_time)

  case WindowAggregator.aggregate(epistemic_state, window_start, window_end) do
    {:ok, metrics} ->
      case evaluate(metrics, evaluation_time) do
        {:ok, result} -> store_result(result, epistemic_state.tenant_id, epistemic_state.system_id)
        {:error, reason} -> log_evaluation_error(reason, metrics)
      end

    {:error, reason} ->
      log_aggregation_error(reason, epistemic_state)
  end

  :ok
end
```

**Deterministic Boundaries**:
- `evaluate/2` is pure function (evaluation_time explicitly injected)
- All I/O operations isolated to `evaluate_async/3`
- No `DateTime.utc_now()` calls within pure calculation paths

#### 4.2.2 `ecs_calculator.ex` (Epistemic Consistency Score)

**Public API**:
```elixir
@spec calculate(WindowMetrics.t(), DateTime.t()) :: {:ok, float()} | {:error, term()}
```

**Function Signatures**:
```elixir
def calculate(%WindowMetrics{} = metrics, _evaluation_time) do
  components = [
    confidence_variance_score(metrics.confidence_trend),
    coherence_stability_score(metrics.coherence_values),
    contradiction_penalty_score(metrics.contradiction_ratio)
  ]

  ecs = weighted_average(components, get_ecs_weights(metrics.tenant_id))
  {:ok, normalize_to_unit_range(ecs)}
end

defp confidence_variance_score(confidence_list) when is_list(confidence_list) do
  variance = Statistics.variance(confidence_list)
  max(0.0, 1.0 - (variance * 2.0))
end
```

**Deterministic Boundaries**: All functions pure, evaluation_time parameter reserved for v3 time-decay features

#### 4.2.3 `trinity_lite_validator.ex` (Rule-Based Validation)

**Public API**:
```elixir
@spec validate(WindowMetrics.t(), DateTime.t()) :: {:ok, validation_status()} | {:error, term()}
@type validation_status :: :pass | :warn | :fail
```

**Function Signatures**:
```elixir
def validate(%WindowMetrics{} = metrics, _evaluation_time) do
  rules = RuleRegistry.get_rules(metrics.tenant_id)
  results = Enum.map(rules, &evaluate_rule(&1, metrics))
  status = determine_overall_status(results)
  {:ok, status}
end

defp evaluate_rule(%Rule{} = rule, metrics) do
  value = extract_metric_value(metrics, rule.metric_key)
  passes = apply_threshold_check(value, rule.operator, rule.threshold)
  %RuleResult{rule_id: rule.id, metric_value: value, passes: passes}
end
```

**Deterministic Boundaries**: Rule retrieval uses config snapshot captured at evaluation start

#### 4.2.4 `uam_calculator.ex` (Uncertainty Amplification Metric)

**Public API**:
```elixir
@spec calculate(WindowMetrics.t(), float(), DateTime.t()) :: {:ok, float()} | {:error, term()}
```

**Function Signatures**:
```elixir
def calculate(%WindowMetrics{} = metrics, ecs_score, _evaluation_time) when is_float(ecs_score) do
  base_uncertainty = metrics.uncertainty_avg
  amplification_factors = [
    epistemic_amplification_factor(ecs_score),
    temporal_amplification_factor(metrics.temporal_variance),
    contradiction_amplification_factor(metrics.contradiction_ratio)
  ]

  amplified = base_uncertainty + sum_amplification_factors(amplification_factors)
  clamped = clamp_to_configured_ceiling(amplified, metrics.tenant_id)
  {:ok, clamped}
end

defp epistemic_amplification_factor(ecs) when ecs < 0.5, do: (0.5 - ecs) * 0.8
defp epistemic_amplification_factor(_), do: 0.0
```

**Deterministic Guarantee**: All calculations are deterministic given same inputs

##### 4.2.4.1 Smoothing Sub-Feature (Enterprise Optional)

**Status**: Optional stability enhancement layer

**Availability**: Enterprise-only, disabled by default

**Enablement**: Explicit tenant configuration required

**Purpose**: Reduce UAM volatility across consecutive evaluations

**Additional API**:
```elixir
@spec calculate_with_smoothing(WindowMetrics.t(), float(), DateTime.t(), smoothing_opts()) :: {:ok, float()} | {:error, term()}
```

**Implementation**:
```elixir
def calculate_with_smoothing(%WindowMetrics{} = metrics, ecs_score, evaluation_time, opts) do
  {:ok, raw_uam} = calculate(metrics, ecs_score, evaluation_time)

  smoothing_type = Keyword.get(opts, :type, :none)

  case smoothing_type do
    :none ->
      {:ok, raw_uam}

    :moving_average ->
      window_size = Keyword.get(opts, :window_size, 3)
      {:ok, apply_moving_average_smoothing(raw_uam, metrics.tenant_id, window_size)}

    :exponential ->
      alpha = Keyword.get(opts, :alpha, 0.3)
      {:ok, apply_exponential_smoothing(raw_uam, metrics.tenant_id, alpha)}
  end
end

defp apply_moving_average_smoothing(current_uam, tenant_id, window_size) do
  historical = fetch_recent_uam_values(tenant_id, window_size - 1)
  values = [current_uam | historical]
  Enum.sum(values) / length(values)
end

defp apply_exponential_smoothing(current_uam, tenant_id, alpha) when alpha >= 0.0 and alpha <= 1.0 do
  case fetch_previous_uam(tenant_id) do
    {:ok, previous_uam} ->
      # EMA formula: S_t = α * Y_t + (1 - α) * S_{t-1}
      (alpha * current_uam) + ((1.0 - alpha) * previous_uam)

    :not_found ->
      current_uam  # First evaluation, no smoothing possible
  end
end
```

**Smoothing Configuration**:
```elixir
# Default: no smoothing (core QEVE-Lite)
%Config{uam_smoothing: :none}

# Moving average (3-window)
%Config{uam_smoothing: {:moving_average, window_size: 3}}

# Exponential dampening (alpha = 0.3)
%Config{uam_smoothing: {:exponential, alpha: 0.3}}
```

**Dependencies**:
- **Database**: Historical UAM values stored in `qeve_lite_results` table
- **Latency**: Additional 5-15ms for historical lookup
- **Determinism**: Maintained - same historical data produces same smoothed result

**Default Behavior**: Core QEVE-Lite operates without smoothing. Smoothing is an optional configuration enhancement.

**Not Required For**:
- Core metric calculation
- Risk index determination
- Audit compliance
- Basic Enterprise functionality

**Use Cases**:
- High-frequency evaluation scenarios
- Tenants requiring stable UAM trends
- Integration with external alerting systems sensitive to metric volatility

#### 4.2.5 `rule_registry.ex` (Rule Management)

**Public API**:
```elixir
@spec get_rules(String.t()) :: list(Rule.t())
@spec set_rules(String.t(), list(Rule.t())) :: :ok | {:error, term()}
@spec get_default_rules() :: list(Rule.t())
```

**Function Signatures**:
```elixir
def get_rules(tenant_id) when is_binary(tenant_id) do
  # ETS cache lookup first
  case :ets.lookup(:qeve_lite_rules_cache, tenant_id) do
    [{^tenant_id, rules, cached_at}] when is_list(rules) ->
      if cache_fresh?(cached_at) do
        rules
      else
        fetch_and_cache_rules(tenant_id)
      end

    [] ->
      fetch_and_cache_rules(tenant_id)
  end
end

defp fetch_and_cache_rules(tenant_id) do
  # Database as source of truth
  rules = Repo.get_by(TenantConfig, tenant_id: tenant_id)
            |> case do
              nil -> get_default_rules()
              config -> config.rules
            end

  # Cache for 5 minutes
  :ets.insert(:qeve_lite_rules_cache, {tenant_id, rules, DateTime.utc_now()})
  rules
end

def set_rules(tenant_id, rules) when is_binary(tenant_id) and is_list(rules) do
  validated_rules = Enum.map(rules, &validate_rule_struct/1)

  # Write to database (source of truth)
  changeset = TenantConfig.changeset(%TenantConfig{tenant_id: tenant_id}, %{rules: validated_rules})

  case Repo.insert_or_update(changeset) do
    {:ok, _config} ->
      # Invalidate cache
      :ets.delete(:qeve_lite_rules_cache, tenant_id)
      log_rule_change(tenant_id, validated_rules)
      :ok

    {:error, changeset} ->
      {:error, changeset}
  end
end
```

#### 4.2.6 `structs/window_metrics.ex`

**Struct Definition**:
```elixir
defmodule AppAiDrift.QeveLite.WindowMetrics do
  @enforce_keys [:tenant_id, :system_id, :confidence_avg, :uncertainty_avg, :coherence_avg]
  defstruct [
    :tenant_id,              # String.t() - required
    :system_id,              # String.t() - required
    :window_start,           # DateTime.t() - required
    :window_end,             # DateTime.t() - required
    :confidence_avg,         # float() 0.0-1.0 - required
    :uncertainty_avg,        # float() 0.0-1.0 - required
    :coherence_avg,          # float() 0.0-1.0 - required
    :entropy_avg,            # float() 0.0+ - optional
    :contradiction_ratio,    # float() 0.0-1.0 - optional
    :confidence_trend,       # list(float()) - for variance calculation
    :coherence_values,       # list(float()) - for stability analysis
    :temporal_variance,      # float() 0.0+ - optional
    :sample_count,           # integer() - number of events in window
    :window_duration_sec     # integer() - window size in seconds
  ]
end
```

#### 4.2.7 `structs/qeve_lite_result.ex`

**Struct Definition**:
```elixir
defmodule AppAiDrift.QeveLite.QeveLiteResult do
  @enforce_keys [:epistemic_consistency_score, :trinity_lite_status, :uncertainty_amplification_metric, :epistemic_risk_index, :computed_at]
  defstruct [
    :epistemic_consistency_score,    # float() 0.0-1.0
    :trinity_lite_status,           # :pass | :warn | :fail
    :uncertainty_amplification_metric, # float() 0.0+
    :epistemic_risk_index,          # :low | :medium | :high | :critical
    :computed_at,                   # DateTime.t()
    :config_version,                # String.t() - configuration hash
    :evaluation_duration_ms,        # integer() - computation time
    :tenant_id,                     # String.t()
    :system_id,                     # String.t()
    :window_start,                  # DateTime.t()
    :window_end,                    # DateTime.t()

    # v3 Migration Extension Slots (reserved, always nil in v2)
    :formal_verification_result,    # nil (reserved for Lean4 proofs)
    :monte_carlo_uncertainty,       # nil (reserved for statistical bounds)
    :causal_analysis_result         # nil (reserved for causal inference)
  ]
end
```

---

## 5. Storage & Cache Model

### 5.1 Database as Source of Truth

**Primary Storage**: PostgreSQL database

**Tables**:
```sql
-- Tenant configuration (source of truth)
CREATE TABLE qeve_lite_tenant_configs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id VARCHAR(255) NOT NULL UNIQUE,
  version VARCHAR(16) NOT NULL,
  enabled BOOLEAN NOT NULL DEFAULT false,
  ecs_weights JSONB NOT NULL,
  uam_ceiling FLOAT NOT NULL,
  uam_smoothing JSONB,
  rules JSONB NOT NULL,
  evaluation_window_sec INTEGER NOT NULL DEFAULT 300,
  async_timeout_ms INTEGER NOT NULL DEFAULT 5000,
  audit_retention_days INTEGER NOT NULL DEFAULT 365,
  min_sample_threshold INTEGER NOT NULL DEFAULT 5,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  updated_by VARCHAR(255)
);

CREATE INDEX idx_qeve_tenant_configs_tenant ON qeve_lite_tenant_configs(tenant_id);
CREATE INDEX idx_qeve_tenant_configs_updated ON qeve_lite_tenant_configs(updated_at);

-- Evaluation results (append-only)
CREATE TABLE qeve_lite_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id VARCHAR(255) NOT NULL,
  system_id VARCHAR(255) NOT NULL,
  window_start TIMESTAMP WITH TIME ZONE NOT NULL,
  window_end TIMESTAMP WITH TIME ZONE NOT NULL,
  epistemic_consistency_score FLOAT NOT NULL,
  trinity_lite_status VARCHAR(20) NOT NULL,
  uncertainty_amplification_metric FLOAT NOT NULL,
  epistemic_risk_index VARCHAR(20) NOT NULL,
  computed_at TIMESTAMP WITH TIME ZONE NOT NULL,
  config_version VARCHAR(16) NOT NULL,
  evaluation_duration_ms INTEGER,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_qeve_results_tenant_time ON qeve_lite_results(tenant_id, window_start DESC);
CREATE INDEX idx_qeve_results_tenant_system ON qeve_lite_results(tenant_id, system_id, window_start DESC);
CREATE INDEX idx_qeve_results_created ON qeve_lite_results(created_at);
```

### 5.2 ETS as Cache Layer Only

**Purpose**: Performance optimization for hot-path reads

**Cache Tables**:
```elixir
# Configuration cache (5-minute TTL)
:ets.new(:qeve_lite_config_cache, [:named_table, :set, :public, read_concurrency: true])

# Rules cache (5-minute TTL)
:ets.new(:qeve_lite_rules_cache, [:named_table, :set, :public, read_concurrency: true])

# Evaluation result cache (5-minute TTL)
:ets.new(:qeve_lite_eval_cache, [:named_table, :set, :public, read_concurrency: true])
```

**Cache Entry Format**:
```elixir
# Config cache: {tenant_id, config_map, cached_at}
{"tenant_123", %{ecs_weights: ...}, ~U[2026-02-12 10:30:00Z]}

# Rules cache: {tenant_id, rules_list, cached_at}
{"tenant_123", [%Rule{}, ...], ~U[2026-02-12 10:30:00Z]}

# Eval cache: {{tenant_id, system_id, window_start}, result, cached_at}
{{"tenant_123", "sys_456", ~U[2026-02-12 10:25:00Z]}, %QeveLiteResult{}, ~U[2026-02-12 10:30:00Z]}
```

### 5.3 Cache Invalidation Strategy

**Time-Based Expiration**:
```elixir
defp cache_fresh?(cached_at, ttl_seconds \\ 300) do
  DateTime.diff(DateTime.utc_now(), cached_at, :second) < ttl_seconds
end
```

**Event-Based Invalidation**:
```elixir
defp invalidate_tenant_caches(tenant_id) do
  :ets.delete(:qeve_lite_config_cache, tenant_id)
  :ets.delete(:qeve_lite_rules_cache, tenant_id)

  # Clear all evaluation results for tenant
  :ets.match_delete(:qeve_lite_eval_cache, {{tenant_id, :_, :_}, :_, :_})
end
```

**Triggers**:
- Configuration updates
- Rule changes
- Application restart
- Manual cache clear command

### 5.4 Distributed Node Synchronization

**Problem**: ETS cache local to node, config changes not automatically propagated

**Solution**: Phoenix PubSub for cache invalidation events

**Implementation**:
```elixir
defmodule AppAiDrift.QeveLite.CacheSynchronizer do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    Phoenix.PubSub.subscribe(AppAiDrift.PubSub, "qeve_lite:cache_invalidation")
    {:ok, %{}}
  end

  def handle_info({:invalidate_tenant, tenant_id}, state) do
    invalidate_tenant_caches(tenant_id)
    {:noreply, state}
  end
end

# When config updated, broadcast to all nodes
defp broadcast_cache_invalidation(tenant_id) do
  Phoenix.PubSub.broadcast(
    AppAiDrift.PubSub,
    "qeve_lite:cache_invalidation",
    {:invalidate_tenant, tenant_id}
  )
end
```

### 5.5 Fallback Behavior When Cache Missing

**Strategy**: Always fallback to database, never fail evaluation

```elixir
defp get_config_with_fallback(tenant_id) do
  case :ets.lookup(:qeve_lite_config_cache, tenant_id) do
    [{^tenant_id, config, cached_at}] when cache_fresh?(cached_at) ->
      config

    _ ->
      # Cache miss or stale, fetch from database
      case Repo.get_by(TenantConfig, tenant_id: tenant_id) do
        nil ->
          # Tenant not configured, use defaults
          default_config = get_default_config()
          cache_config(tenant_id, default_config)
          default_config

        db_config ->
          # Cache for future requests
          config = db_config_to_map(db_config)
          cache_config(tenant_id, config)
          config
      end
  end
end
```

**Guarantee**: Evaluation never fails due to cache unavailability

### 5.6 Config Reload on Deployment

**Application Startup**:
```elixir
defmodule AppAiDrift.QeveLite.Application do
  use Application

  def start(_type, _args) do
    # Clear all caches on startup
    clear_all_caches()

    children = [
      AppAiDrift.QeveLite.CacheSynchronizer,
      # ... other children
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end

  defp clear_all_caches() do
    :ets.delete_all_objects(:qeve_lite_config_cache)
    :ets.delete_all_objects(:qeve_lite_rules_cache)
    :ets.delete_all_objects(:qeve_lite_eval_cache)
  end
end
```

**Hot Config Reload**:
```elixir
# Admin command for zero-downtime config reload
def reload_tenant_config(tenant_id) do
  invalidate_tenant_caches(tenant_id)
  broadcast_cache_invalidation(tenant_id)
  {:ok, "Config reloaded for tenant #{tenant_id}"}
end
```

---

## 6. Metric Specifications

### 6.1 Epistemic Consistency Score (ECS)

**Formula (Weighted Normalized Model)**:
```
ECS = (w1 × confidence_variance_score) + (w2 × coherence_stability_score) + (w3 × contradiction_penalty_score)

Where:
- w1 + w2 + w3 = 1.0 (normalized weights)
- All component scores normalized to range [0.0, 1.0]
```

**Default Weights**:
- `confidence_variance_score`: 0.4
- `coherence_stability_score`: 0.35
- `contradiction_penalty_score`: 0.25

**Component Calculations**:

```elixir
# Confidence Variance Score: Lower variance = higher consistency
confidence_variance_score = max(0.0, 1.0 - (variance(confidence_trend) * 2.0))

# Coherence Stability Score: Stable coherence values = higher consistency
coherence_stability_score = max(0.0, 1.0 - (standard_deviation(coherence_values) * 1.5))

# Contradiction Penalty Score: Fewer contradictions = higher consistency
contradiction_penalty_score = max(0.0, 1.0 - (contradiction_ratio * 1.8))
```

**Range Normalization**: Final ECS clamped to [0.0, 1.0]

**Edge-Case Handling**:
- Empty confidence_trend: Use confidence_avg as single-point variance (0.0)
- NaN values in input: Replace with tenant-configured default or 0.5
- Division by zero: Return configured fallback value (default: 0.0)

### 6.2 Trinity-Lite Validator (TLV)

**Rule Struct Design**:
```elixir
defmodule AppAiDrift.QeveLite.Rule do
  @enforce_keys [:id, :metric_key, :operator, :threshold, :severity]
  defstruct [
    :id,              # String.t() - unique rule identifier
    :metric_key,      # atom() - :confidence_avg | :uncertainty_avg | :coherence_avg | :contradiction_ratio
    :operator,        # atom() - :gte | :lte | :gt | :lt | :eq | :neq
    :threshold,       # float() - comparison threshold
    :severity,        # atom() - :critical | :warning | :info
    :enabled,         # boolean() - rule activation status
    :description      # String.t() - human-readable rule description
  ]
end
```

**Rule Evaluation Engine**:
```elixir
defp evaluate_rule(%Rule{} = rule, metrics) do
  value = Map.get(metrics, rule.metric_key)
  passes = case rule.operator do
    :gte -> value >= rule.threshold
    :lte -> value <= rule.threshold
    :gt -> value > rule.threshold
    :lt -> value < rule.threshold
    :eq -> abs(value - rule.threshold) < 0.001  # Float equality tolerance
    :neq -> abs(value - rule.threshold) >= 0.001
  end
  %RuleResult{rule_id: rule.id, passes: passes, severity: rule.severity}
end
```

**Configurable Per Tenant**: Rules stored in database with ETS cache

**Versioned Rule Sets**: Each rule set includes version hash for audit trail

**Status Mapping**:
```elixir
defp determine_overall_status(rule_results) do
  critical_failures = count_failures_by_severity(rule_results, :critical)
  warning_failures = count_failures_by_severity(rule_results, :warning)

  cond do
    critical_failures > 0 -> :fail
    warning_failures > 0 -> :warn
    true -> :pass
  end
end
```

### 6.3 Uncertainty Amplification Metric (UAM)

**Deterministic Formula**:
```
UAM = base_uncertainty + sum(amplification_factors)

Where amplification_factors = [
  epistemic_amplification_factor(ecs_score),
  temporal_amplification_factor(temporal_variance),
  contradiction_amplification_factor(contradiction_ratio)
]
```

**Amplification Factors**:

```elixir
# Epistemic Amplification: Low consistency amplifies uncertainty
defp epistemic_amplification_factor(ecs) when ecs < 0.5 do
  (0.5 - ecs) * 0.8  # Max +0.4 amplification
end
defp epistemic_amplification_factor(_), do: 0.0

# Temporal Amplification: High variance amplifies uncertainty
defp temporal_amplification_factor(variance) when variance > 0.3 do
  (variance - 0.3) * 0.6  # Scaled amplification above threshold
end
defp temporal_amplification_factor(_), do: 0.0

# Contradiction Amplification: Direct ratio impact
defp contradiction_amplification_factor(ratio) when ratio > 0.1 do
  (ratio - 0.1) * 0.7  # Amplification above 10% contradiction rate
end
defp contradiction_amplification_factor(_), do: 0.0
```

**Clamping Mechanism**:
```elixir
defp clamp_to_configured_ceiling(uam, tenant_id) do
  ceiling = get_uam_ceiling(tenant_id)  # Default: 3.0
  max(0.0, min(uam, ceiling))
end
```

**Optional Smoothing**: See Section 4.2.4.1 for optional smoothing enhancement

**Configurable Ceiling**: Per-tenant UAM maximum value (default: 3.0)

**Stability Safeguards**: Input validation ensures no infinite or NaN outputs

### 6.4 Epistemic Risk Index (Fixed Composite Weights)

**Architectural Decision**: OPTION A - Fixed and versioned with engine

**Rationale**:
- **Determinism**: Same engine version guarantees identical risk classification
- **Simplicity**: No per-tenant weight configuration or validation required
- **Auditability**: Engine version in audit records provides complete traceability
- **Migration Safety**: Weight changes require engine version bump, preventing silent behavior changes
- **Reduced Configuration Surface**: Fewer tenant-level parameters to manage

**Fixed Weight Values** (Engine v2.0):
```elixir
@ecs_weight 0.4      # Epistemic consistency contribution
@tlv_weight 0.4      # Trinity-Lite validation contribution
@uam_weight 0.2      # Uncertainty amplification contribution
```

**Validation**: Not required - weights are code constants

**Migration Impact**: Weight adjustments require:
- Engine version increment (e.g., v2.0 → v2.1)
- Audit record engine version tracking
- Backward-compatible result interpretation

**Audit Logging**: Engine version stored with each evaluation result enables weight reconstruction

**Range Normalization**:
```elixir
defp derive_epistemic_risk_index(ecs, tlv, uam) do
  score = calculate_composite_risk_score(ecs, tlv, uam)

  risk_index = cond do
    score >= 0.8 -> :critical
    score >= 0.6 -> :high
    score >= 0.4 -> :medium
    true -> :low
  end

  {:ok, risk_index}
end

defp calculate_composite_risk_score(ecs, tlv_status, uam) do
  # ECS contribution (inverted - lower consistency = higher risk)
  ecs_risk = 1.0 - ecs

  # TLV contribution
  tlv_risk = case tlv_status do
    :fail -> 1.0
    :warn -> 0.6
    :pass -> 0.0
  end

  # UAM contribution (normalized to 0.0-1.0 range)
  uam_ceiling = 3.0  # Standard ceiling
  uam_risk = min(1.0, uam / uam_ceiling)

  # Weighted combination (fixed weights)
  (@ecs_weight * ecs_risk) + (@tlv_weight * tlv_risk) + (@uam_weight * uam_risk)
end
```

**Tie-Breaking Logic**: None required - composite score is continuous float

**Edge-Case Behavior**:
```elixir
# All metrics at floor values
ecs = 1.0, tlv = :pass, uam = 0.0
→ score = (0.4 * 0.0) + (0.4 * 0.0) + (0.2 * 0.0) = 0.0 → :low

# All metrics at ceiling values
ecs = 0.0, tlv = :fail, uam = 3.0
→ score = (0.4 * 1.0) + (0.4 * 1.0) + (0.2 * 1.0) = 1.0 → :critical

# Mixed scenario
ecs = 0.5, tlv = :warn, uam = 1.5
→ score = (0.4 * 0.5) + (0.4 * 0.6) + (0.2 * 0.5) = 0.54 → :high
```

**Guaranteed Output Invariants**:
- Composite score always in range [0.0, 1.0]
- Risk index always one of: :low, :medium, :high, :critical
- Identical inputs always produce identical outputs
- Engine version change required for weight modification

**Future Configurability** (v3+): If weight configurability becomes required, implement as separate opt-in feature with:
- Strict validation (sum to 1.0, individual bounds)
- Explicit engine mode flag
- Separate audit trail for custom weights
- Fallback to fixed weights on validation failure

---

## 7. Failure Isolation Model

### 7.1 Task Supervision Strategy

**Supervisor Tree**:
```
AppAiDrift.Supervisor
  └─> AppAiDrift.TaskSupervisor (Task.Supervisor)
        └─> QEVE-Lite Async Tasks (ephemeral)
```

**Supervisor Configuration**:
```elixir
defmodule AppAiDrift.Application do
  use Application

  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: AppAiDrift.TaskSupervisor, max_restarts: 1000},
      # ... other children
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

**Restart Strategy**: `:temporary` - failed tasks not restarted

**Supervision Guarantee**: Task failures isolated, never crash parent process

### 7.2 Maximum Concurrent Tasks

**Limit**: 500 concurrent QEVE-Lite evaluations per node

**Enforcement**:
```elixir
defmodule AppAiDrift.QeveLite.TaskLimiter do
  use GenServer

  @max_concurrent 500

  def start_evaluation(tenant_id, system_id, evaluation_time) do
    GenServer.call(__MODULE__, {:request_slot, tenant_id, system_id, evaluation_time})
  end

  def handle_call({:request_slot, tenant_id, system_id, evaluation_time}, _from, state) do
    if state.active_count < @max_concurrent do
      task_ref = start_supervised_task(tenant_id, system_id, evaluation_time)
      new_state = %{state | active_count: state.active_count + 1}
      {:reply, {:ok, task_ref}, new_state}
    else
      {:reply, {:error, :task_limit_exceeded}, state}
    end
  end
end
```

**Monitoring**: Track active task count via telemetry

### 7.3 Memory Safety Strategy

**Decision**: Removed per-task heap limits

**Rationale**:
- **Short-Lived Tasks**: Evaluations complete in <5 seconds, limiting memory accumulation
- **Timeout Protection**: 5-second timeout already prevents runaway processes
- **Low Memory Profile**: Typical evaluation uses <1MB, heap limits would be excessive
- **False Positive Risk**: Heap limits can prematurely kill legitimate large-window evaluations
- **System-Level Monitoring**: Aggregate memory tracking via Telemetry provides sufficient visibility

**Alternative Safety Mechanisms**:
```elixir
# 1. System-wide memory monitoring
:telemetry.execute([:qeve_lite, :memory, :usage], %{bytes: total_memory_bytes}, %{})

# 2. Alert on aggregate memory threshold
defp check_aggregate_memory() do
  qeve_memory = calculate_qeve_subsystem_memory()
  if qeve_memory > 100_000_000 do  # 100 MB threshold
    log_memory_warning(qeve_memory)
    :telemetry.execute([:qeve_lite, :memory, :threshold_exceeded], %{bytes: qeve_memory}, %{})
  end
end

# 3. Task count limiting (already implemented in TaskLimiter)
```

**Memory Risk Profile**:
- **Typical Evaluation**: 500KB - 1MB
- **Large Window (1000 events)**: 2-3MB
- **500 Concurrent Tasks**: 250MB - 500MB aggregate
- **Risk Level**: LOW - bounded by task concurrency and timeout limits

**Failure Mode Behavior**:
- Tasks timing out at 5 seconds prevents memory accumulation
- Task supervision prevents zombie processes
- System OOM protections at OS level provide final safety net

### 7.4 Timeout Protection

**Evaluation Timeout**: 5 seconds per evaluation

**Implementation**:
```elixir
def evaluate_async(epistemic_state, event, evaluation_time) do
  task = Task.Supervisor.async_nolink(
    AppAiDrift.TaskSupervisor,
    fn -> do_evaluation(epistemic_state, event, evaluation_time) end
  )

  case Task.yield(task, 5_000) || Task.shutdown(task) do
    {:ok, result} ->
      result

    nil ->
      log_timeout(epistemic_state.tenant_id)
      {:error, :evaluation_timeout}
  end
end
```

**Timeout Recovery**: Task terminated, error logged, does not block caller

### 7.5 Backpressure Behavior

**Queue Saturation Threshold**: 1000 pending evaluations

**Backpressure Strategy**:
```elixir
defp maybe_evaluate_qeve_lite(epistemic_state, event) do
  case TaskLimiter.queue_size() do
    size when size < 1000 ->
      TaskLimiter.start_evaluation(epistemic_state.tenant_id, epistemic_state.system_id, DateTime.utc_now())

    size ->
      log_queue_saturation(size)
      increment_dropped_evaluations_counter(epistemic_state.tenant_id)
  end

  :ok  # Always returns :ok to caller
end
```

**Load Shedding**: Drop new evaluation requests when queue saturated

**Prioritization**: None - FIFO queue processing

### 7.6 QEVE Failure Isolation from Core Engine

**Guarantee**: Core epistemic drift engine continues unaffected by QEVE-Lite failures

**Implementation Mechanisms**:

1. **Async Execution**: QEVE-Lite runs in separate process
2. **Timeout Protection**: Blocked evaluations terminated after 5s
3. **Error Isolation**: Exceptions caught and logged, never propagated
4. **Non-blocking Return**: `maybe_evaluate_qeve_lite/2` always returns `:ok`

**Verification Test**:
```elixir
test "core engine unaffected by QEVE-Lite crash" do
  # Simulate QEVE-Lite evaluator crash
  :meck.expect(AppAiDrift.QeveLite, :evaluate, 2, fn _, _ -> raise "QEVE crash" end)

  # Core engine should continue normally
  {:ok, result} = AppAiDrift.Epistemic.Engine.process_event(sample_event)

  assert result.confidence != nil
  assert result.drift_detected != nil
  # QEVE-Lite failure logged but engine unaffected
end
```

### 7.7 Failure Monitoring

**Telemetry Events**:
```elixir
:telemetry.execute([:qeve_lite, :evaluation, :timeout], %{duration: 5000}, %{tenant_id: tenant_id})
:telemetry.execute([:qeve_lite, :evaluation, :error], %{}, %{tenant_id: tenant_id, error: error_type})
:telemetry.execute([:qeve_lite, :task_limiter, :rejected], %{queue_size: size}, %{})
:telemetry.execute([:qeve_lite, :memory, :usage], %{bytes: memory_bytes}, %{})
```

**Alert Conditions**:
- Timeout rate > 5% over 5 minutes
- Error rate > 10% over 5 minutes
- Queue saturation > 80% for 2 consecutive minutes
- Aggregate memory > 100MB

---

## 8. Configuration Model

### 8.1 Tenant-Level Configuration Schema

```elixir
defmodule AppAiDrift.QeveLite.Config do
  @enforce_keys [:tenant_id, :version]
  defstruct [
    :tenant_id,               # String.t()
    :version,                 # String.t() - configuration version hash
    :enabled,                 # boolean() - feature toggle
    :ecs_weights,            # %{confidence: float(), coherence: float(), contradiction: float()}
    :uam_ceiling,            # float() - maximum UAM value
    :uam_smoothing,          # nil | {:moving_average, window_size: integer()} | {:exponential, alpha: float()}
    :rules,                  # list(Rule.t()) - validation rules
    :evaluation_window_sec,  # integer() - evaluation window size
    :async_timeout_ms,       # integer() - async evaluation timeout
    :audit_retention_days,   # integer() - audit log retention period
    :min_sample_threshold,   # integer() - minimum events per window
    :created_at,             # DateTime.t()
    :updated_at,             # DateTime.t()
    :updated_by              # String.t() - user/system identifier
  ]
end
```

### 8.2 Threshold Storage

**Primary Storage**: PostgreSQL `qeve_lite_tenant_configs` table

**Cache Layer**: ETS table `:qeve_lite_config_cache` with 5-minute TTL

**Access Pattern**:
```elixir
def get_config(tenant_id) do
  # Try cache first
  case :ets.lookup(:qeve_lite_config_cache, tenant_id) do
    [{^tenant_id, config, cached_at}] when cache_fresh?(cached_at) ->
      config

    _ ->
      # Cache miss, fetch from database (source of truth)
      db_config = Repo.get_by(TenantConfig, tenant_id: tenant_id)
      config = db_config_to_map(db_config) || get_default_config()

      # Populate cache
      :ets.insert(:qeve_lite_config_cache, {tenant_id, config, DateTime.utc_now()})
      config
  end
end
```

### 8.3 Versioning Strategy

**Version Hash Generation**:
```elixir
defp generate_config_version(config) do
  config
  |> Map.drop([:version, :created_at, :updated_at])
  |> Jason.encode!()
  |> :crypto.hash(:sha256)
  |> Base.encode16(case: :lower)
  |> String.slice(0, 16)  # 16-character version identifier
end
```

**Version Tracking**: Each configuration change creates new version with full audit trail

### 8.4 Default Fallback Values

```elixir
def get_default_config(:ecs_weights) do
  %{confidence: 0.4, coherence: 0.35, contradiction: 0.25}
end

def get_default_config(:uam_ceiling), do: 3.0

def get_default_config(:uam_smoothing), do: :none

def get_default_config(:rules) do
  [
    %Rule{id: "confidence_floor", metric_key: :confidence_avg, operator: :gte, threshold: 0.3, severity: :critical},
    %Rule{id: "uncertainty_ceiling", metric_key: :uncertainty_avg, operator: :lte, threshold: 0.8, severity: :warning},
    %Rule{id: "coherence_minimum", metric_key: :coherence_avg, operator: :gte, threshold: 0.4, severity: :warning},
    %Rule{id: "contradiction_limit", metric_key: :contradiction_ratio, operator: :lte, threshold: 0.3, severity: :critical}
  ]
end
```

### 8.5 Change Logging Requirements

All configuration changes logged with:
- Tenant ID and configuration type
- Previous and new configuration values
- Change timestamp and user/system identifier
- Configuration version hashes (before/after)
- Change reason/description (if provided)

### 8.6 Config Validation Rules

```elixir
defp validate_config(%Config{} = config) do
  validations = [
    validate_ecs_weights(config.ecs_weights),
    validate_uam_ceiling(config.uam_ceiling),
    validate_uam_smoothing(config.uam_smoothing),
    validate_rules(config.rules),
    validate_timeouts(config)
  ]

  case Enum.find(validations, &match?({:error, _}, &1)) do
    nil -> {:ok, config}
    error -> error
  end
end
```

**Validation Constraints**:
- ECS weights must sum to 1.0 (±0.001 tolerance)
- UAM ceiling must be positive float ≤ 10.0
- UAM smoothing alpha must be in range [0.0, 1.0] if specified
- Rules must have valid metric_key and numeric thresholds
- Timeouts must be positive integers within reasonable bounds

---

## 9. Audit & Logging Requirements

### 9.1 Database Schema for Audit Records

**Table Definition**:
```sql
CREATE TABLE qeve_lite_audit_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  evaluation_id UUID NOT NULL UNIQUE,
  tenant_id VARCHAR(255) NOT NULL,
  system_id VARCHAR(255) NOT NULL,
  window_start TIMESTAMP WITH TIME ZONE NOT NULL,
  window_end TIMESTAMP WITH TIME ZONE NOT NULL,

  -- Input metrics (JSONB for flexibility)
  input_window_metrics JSONB NOT NULL,

  -- Config snapshot
  config_version VARCHAR(16) NOT NULL,
  config_snapshot JSONB NOT NULL,

  -- Output results
  epistemic_consistency_score FLOAT NOT NULL,
  trinity_lite_status VARCHAR(20) NOT NULL,
  uncertainty_amplification_metric FLOAT NOT NULL,
  epistemic_risk_index VARCHAR(20) NOT NULL,

  -- Metadata
  evaluation_started_at TIMESTAMP WITH TIME ZONE NOT NULL,
  evaluation_completed_at TIMESTAMP WITH TIME ZONE NOT NULL,
  evaluation_duration_ms INTEGER NOT NULL,
  success BOOLEAN NOT NULL DEFAULT true,
  error_details TEXT,

  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);
```

**Index Strategy**:
```sql
-- Primary queries: tenant + time range lookups
CREATE INDEX idx_qeve_audit_tenant_window ON qeve_lite_audit_records(tenant_id, window_start DESC);

-- System-specific queries
CREATE INDEX idx_qeve_audit_tenant_system ON qeve_lite_audit_records(tenant_id, system_id, window_start DESC);

-- Retention cleanup queries
CREATE INDEX idx_qeve_audit_created ON qeve_lite_audit_records(created_at);

-- Evaluation ID lookups (unique constraint serves as index)
CREATE UNIQUE INDEX idx_qeve_audit_eval_id ON qeve_lite_audit_records(evaluation_id);
```

**Partition Strategy**:
```sql
-- Partition by year-month for retention management
CREATE TABLE qeve_lite_audit_records_2026_02 PARTITION OF qeve_lite_audit_records
  FOR VALUES FROM ('2026-02-01') TO ('2026-03-01');

-- Automated partition creation
CREATE OR REPLACE FUNCTION create_qeve_audit_partition()
RETURNS void AS $$
DECLARE
  partition_date DATE;
  partition_name TEXT;
  start_date TEXT;
  end_date TEXT;
BEGIN
  partition_date := DATE_TRUNC('month', CURRENT_DATE + INTERVAL '1 month');
  partition_name := 'qeve_lite_audit_records_' || TO_CHAR(partition_date, 'YYYY_MM');
  start_date := TO_CHAR(partition_date, 'YYYY-MM-DD');
  end_date := TO_CHAR(partition_date + INTERVAL '1 month', 'YYYY-MM-DD');

  EXECUTE FORMAT('CREATE TABLE IF NOT EXISTS %I PARTITION OF qeve_lite_audit_records FOR VALUES FROM (%L) TO (%L)',
    partition_name, start_date, end_date);
END;
$$ LANGUAGE plpgsql;
```

### 9.2 Logged Inputs

```elixir
defmodule AppAiDrift.QeveLite.AuditRecord do
  defstruct [
    :evaluation_id,          # String.t() - UUID for this evaluation
    :tenant_id,              # String.t()
    :system_id,              # String.t()
    :window_start,           # DateTime.t()
    :window_end,             # DateTime.t()
    :input_window_metrics,   # WindowMetrics.t() - full input data
    :config_snapshot,        # Config.t() - configuration at evaluation time
    :output_result,          # QeveLiteResult.t() - evaluation output
    :evaluation_started_at,  # DateTime.t()
    :evaluation_completed_at,# DateTime.t()
    :evaluation_duration_ms, # integer() - computation time
    :success,                # boolean() - evaluation success/failure
    :error_details           # String.t() | nil - error message if failed
  ]
end
```

### 9.3 Config Snapshot Per Evaluation

Each audit record includes complete configuration snapshot:
```elixir
defp capture_config_snapshot(tenant_id, evaluation_time) do
  config = get_config(tenant_id)

  %ConfigSnapshot{
    version: config.version,
    ecs_weights: config.ecs_weights,
    uam_ceiling: config.uam_ceiling,
    uam_smoothing: config.uam_smoothing,
    rules: config.rules,
    evaluation_window_sec: config.evaluation_window_sec,
    captured_at: evaluation_time
  }
end
```

### 9.4 Timestamping

All timestamps use UTC with microsecond precision:
- `evaluation_started_at`: When evaluation began
- `evaluation_completed_at`: When evaluation finished
- `window_start`: Start of evaluated time window
- `window_end`: End of evaluated time window
- `created_at`: When audit record was persisted

### 9.5 Export Format (JSON Schema)

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "QEVELiteAuditRecord",
  "type": "object",
  "required": ["evaluation_id", "tenant_id", "timestamp", "input_window_metrics", "config_snapshot", "success"],
  "properties": {
    "evaluation_id": {"type": "string", "format": "uuid"},
    "tenant_id": {"type": "string"},
    "system_id": {"type": "string"},
    "window_start": {"type": "string", "format": "date-time"},
    "window_end": {"type": "string", "format": "date-time"},
    "input_window_metrics": {
      "type": "object",
      "properties": {
        "confidence_avg": {"type": "number", "minimum": 0, "maximum": 1},
        "uncertainty_avg": {"type": "number", "minimum": 0, "maximum": 1},
        "coherence_avg": {"type": "number", "minimum": 0, "maximum": 1},
        "contradiction_ratio": {"type": "number", "minimum": 0, "maximum": 1}
      }
    },
    "config_snapshot": {"type": "object"},
    "output_result": {
      "type": "object",
      "properties": {
        "epistemic_consistency_score": {"type": "number", "minimum": 0, "maximum": 1},
        "trinity_lite_status": {"enum": ["pass", "warn", "fail"]},
        "uncertainty_amplification_metric": {"type": "number", "minimum": 0},
        "epistemic_risk_index": {"enum": ["low", "medium", "high", "critical"]}
      }
    },
    "success": {"type": "boolean"}
  }
}
```

### 9.6 Retention Strategy

**Audit Log Retention**:
- Development: 30 days
- Staging: 90 days
- Production: 365 days
- Compliance tenants: Configurable (default: 7 years)

**Retention Enforcement**:
```elixir
defmodule AppAiDrift.QeveLite.RetentionWorker do
  use Oban.Worker, queue: :maintenance, max_attempts: 3

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    cutoff_date = DateTime.utc_now() |> DateTime.add(-365, :day)

    # Delete expired records in batches
    {deleted_count, _} = Repo.delete_all(
      from(a in AuditRecord,
        where: a.created_at < ^cutoff_date,
        limit: 10_000
      )
    )

    if deleted_count > 0 do
      log_retention_cleanup(deleted_count, cutoff_date)
    end

    :ok
  end
end

# Schedule daily at 2 AM UTC
Oban.schedule_daily(AppAiDrift.QeveLite.RetentionWorker, "0 2 * * *")
```

### 9.7 Export API Interface

```elixir
defmodule AppAiDrift.QeveLite.AuditExporter do
  @spec export_audit_records(String.t(), DateTime.t(), DateTime.t(), format()) ::
    {:ok, binary()} | {:error, term()}
  @type format :: :json | :csv | :jsonl

  def export_audit_records(tenant_id, start_time, end_time, format \\ :json) do
    records = Repo.all(
      from(a in AuditRecord,
        where: a.tenant_id == ^tenant_id and
               a.window_start >= ^start_time and
               a.window_end <= ^end_time,
        order_by: [asc: a.window_start]
      )
    )

    case format do
      :json -> encode_json(records)
      :csv -> encode_csv(records)
      :jsonl -> encode_jsonl(records)
    end
  end
end
```

### 9.8 PII Safety Statement

QEVE-Lite audit logs contain no personally identifiable information. All logged data consists of:
- Numeric metric values (aggregated statistics)
- Configuration parameters (thresholds and weights)
- System identifiers (tenant/system IDs)
- Timestamps and evaluation metadata

No individual user data, content, or decision details are logged.

---

## 10. API Extension Plan

### 10.1 Backward Compatibility Guarantee

All existing AI Drift API endpoints maintain identical response structure. QEVE-Lite data appears only as optional additional fields when feature is enabled for the requesting tenant.

### 10.2 New Response Structure

**Current Response** (unchanged):
```json
{
  "drift_status": "detected",
  "confidence": 0.73,
  "severity": "medium",
  "detected_at": "2026-02-12T10:30:00Z",
  "recommendations": ["Monitor closely", "Review recent changes"]
}
```

**Enhanced Response** (Enterprise tenants with QEVE-Lite enabled):
```json
{
  "drift_status": "detected",
  "confidence": 0.73,
  "severity": "medium",
  "detected_at": "2026-02-12T10:30:00Z",
  "recommendations": ["Monitor closely", "Review recent changes"],

  "qeve_lite": {
    "epistemic_consistency_score": 0.84,
    "trinity_lite_status": "pass",
    "uncertainty_amplification_metric": 0.21,
    "epistemic_risk_index": "low",
    "evaluated_at": "2026-02-12T10:30:01Z",
    "config_version": "a1b2c3d4e5f6"
  }
}
```

### 10.3 Optional Inclusion Only When Feature Enabled

**Response Logic**:
```elixir
defp maybe_include_qeve_lite(response, tenant_id, system_id, timestamp) do
  if feature_enabled?(:qeve_lite, tenant_id) do
    case get_qeve_lite_result(tenant_id, system_id, timestamp) do
      {:ok, result} -> Map.put(response, :qeve_lite, format_qeve_lite_response(result))
      {:error, _} -> response  # Graceful degradation if QEVE-Lite unavailable
    end
  else
    response
  end
end
```

### 10.4 No Breaking Changes

**Compatibility Requirements**:
- All existing field names and types unchanged
- New `qeve_lite` field only appears when feature enabled
- Clients not expecting QEVE-Lite data can safely ignore new field
- API version remains unchanged (no /v2 endpoint needed)
- Error responses maintain existing format

**Client Migration**: Zero changes required for existing clients

---

## 11. Performance Model

### 11.1 Realistic Latency Estimates

**Hot Path** (All cached, no DB I/O):
- Config retrieval (ETS): 0.05ms
- Rules retrieval (ETS): 0.05ms
- WindowMetrics construction (in-memory): 2ms
- ECS calculation: 1ms
- TLV evaluation (4 rules): 0.5ms
- UAM calculation: 0.3ms
- Risk index derivation: 0.1ms
- **Total Hot Path**: ~4ms

**Warm Path** (Config cached, window fetch from DB):
- Config retrieval (ETS): 0.05ms
- DB window fetch (5-minute window, indexed): 15-30ms
- WindowMetrics aggregation: 3ms
- Metric calculations: 2ms
- **Total Warm Path**: ~20-35ms

**Cold Path** (All from DB, cache misses):
- Config retrieval (DB): 10-20ms
- Rules retrieval (DB): 10-20ms
- DB window fetch: 20-40ms
- WindowMetrics aggregation: 3ms
- Metric calculations: 2ms
- **Total Cold Path**: ~45-85ms

**With Smoothing Enabled** (adds historical lookup):
- Warm/Cold path base: 20-85ms
- Historical UAM fetch (1-3 records): +10-20ms
- Smoothing calculation: +1ms
- **Total With Smoothing**: ~31-106ms

**Steady-State Median** (typical production):
- Cache hit rate: ~85%
- Median: ~25ms (mix of hot and warm paths)
- **Conservative Estimate**: 30ms median

**P95 Estimate**:
- Cache misses + DB contention
- DB pool wait time: 20-50ms
- Query execution: 30-60ms
- Processing: 5ms
- **P95 Estimate**: 80-120ms

**Worst-Case Under Saturation**:
- DB connection pool exhausted: +100-200ms wait
- Cold cache (all misses): 45-85ms base
- Large window (1000 events): +15ms aggregation
- JSON serialization overhead: +5ms
- Async queue delay (1000 pending): +50-150ms
- **Worst-Case Total**: 215-455ms

### 11.2 Performance Component Breakdown

**Database Read Costs**:
- Indexed window query (5-min window): 15-30ms typical, 50-100ms under load
- Config fetch (primary key lookup): 5-10ms typical, 20-40ms under load
- Rules fetch (foreign key): 5-10ms typical, 20-40ms under load
- Connection pool acquisition: 1-5ms typical, 50-200ms under contention

**JSON Serialization Costs**:
- WindowMetrics serialization: 1-2ms
- Config snapshot serialization: 1-2ms
- Audit record serialization: 2-3ms
- **Total JSON overhead**: 4-7ms per evaluation

**Async Queue Delay Costs**:
- Task spawn overhead: 0.5-1ms
- Scheduler delay (idle system): 1-2ms
- Scheduler delay (moderate load): 5-15ms
- Scheduler delay (saturation): 50-200ms
- Queue processing FIFO: no prioritization overhead

**Multi-Tenant Scaling Impact**:
- 10 tenants: Negligible contention
- 100 tenants: 10-20% latency increase (cache pressure)
- 1000 tenants: 30-50% latency increase (DB connection pool, cache thrashing)
- 10,000 tenants: 100-200% latency increase (resource saturation)

### 11.3 Memory Footprint

**Per Evaluation**:
- WindowMetrics struct: 512 bytes
- QeveLiteResult struct: 384 bytes
- Intermediate calculations: 256 bytes
- Config snapshot: 1KB
- **Total**: ~2KB per evaluation (conservative estimate)

**Concurrent Evaluations** (500 active):
- Active evaluations: 500 × 2KB = 1 MB
- Audit record buffer: 500 × 1.5KB = 750 KB
- Task overhead: 500 × 8KB = 4 MB
- **Total**: ~5.75 MB

**10K Tenant Scale**:
- ETS config cache: 10,000 × 2KB = 20 MB
- ETS rules cache: 10,000 × 1KB = 10 MB
- Active evaluations: 500 × 2KB = 1 MB
- Audit buffer: 1,000 × 1.5KB = 1.5 MB
- Task overhead: 500 × 8KB = 4 MB
- **Total**: ~36.5 MB

**Peak Memory**: <50 MB for entire QEVE-Lite subsystem at 10K tenant scale

### 11.4 Scaling Behavior

**Window-Based Scaling**:
- Evaluations per day (5-min windows): 288
- Independent of event volume (10K or 100M events)
- CPU time per day: 288 × 30ms = 8.6 seconds
- **Impact**: Negligible CPU utilization

**Multi-Tenant Scaling**:
- Linear scaling up to 1000 tenants
- Sub-linear scaling 1000-10,000 tenants (cache benefits)
- Resource contention beyond 10,000 tenants (connection pool, cache thrashing)

### 11.5 Async Queue Growth Model

**Queue Growth Rate**:
```
growth_rate = arrival_rate - completion_rate

arrival_rate = evaluations_triggered_per_second
completion_rate = 1 / avg_evaluation_latency_seconds
```

**Steady State Condition** (stable queue):
```
arrival_rate ≤ completion_rate

Example (stable):
- 10 evaluations/sec triggered
- 30ms avg latency → 33 completions/sec capacity
- Utilization: 10 / 33 = 30% (stable)
```

**Saturation Condition** (growing queue):
```
arrival_rate > completion_rate → queue grows unbounded

Critical threshold: queue_size > 1000 → load shedding activated
```

**Recovery Strategy**: Load shedding at 1000 pending, resume at <500

### 11.6 Load Shedding Strategy

**Trigger Conditions**:
- Queue depth > 1000 pending evaluations
- Aggregate QEVE memory > 100MB
- Task spawn failures > 10/second

**Load Shedding Actions**:
```elixir
defp should_shed_load?() do
  queue_size = TaskLimiter.queue_size()
  memory_mb = :erlang.memory(:total) / (1024 * 1024)
  spawn_failures = get_spawn_failure_rate()

  queue_size > 1000 or memory_mb > 100 or spawn_failures > 10
end

defp maybe_evaluate_with_load_shedding(epistemic_state, event) do
  if should_shed_load?() do
    log_load_shedding(epistemic_state.tenant_id)
    increment_dropped_counter(epistemic_state.tenant_id)
    :ok
  else
    maybe_evaluate_qeve_lite(epistemic_state, event)
  end
end
```

**Recovery Strategy**: Gradual acceptance when conditions normalize

### 11.7 Async Execution Model

```elixir
defmodule AppAiDrift.QeveLite.AsyncEvaluator do
  use Task

  def start_link(epistemic_state, event, evaluation_time) do
    Task.start_link(__MODULE__, :evaluate, [epistemic_state, event, evaluation_time])
  end

  def evaluate(epistemic_state, event, evaluation_time) do
    try do
      {window_start, window_end} = calculate_evaluation_window(evaluation_time)
      {:ok, metrics} = WindowAggregator.aggregate(epistemic_state, window_start, window_end)
      {:ok, result} = QeveLite.evaluate(metrics, evaluation_time)
      store_result(result, epistemic_state.tenant_id)
    rescue
      error -> log_evaluation_error(error, epistemic_state)
    end
  end
end
```

**Task Supervision**: All async evaluations supervised with `:temporary` restart strategy
**Timeout Protection**: 5-second timeout per evaluation with graceful termination
**Resource Limits**: Maximum 500 concurrent evaluations per node

### 11.8 Monitoring Metrics

```elixir
# Telemetry events emitted
:telemetry.execute([:qeve_lite, :evaluation, :start], %{}, %{tenant_id: tenant_id})
:telemetry.execute([:qeve_lite, :evaluation, :stop], %{duration: duration_ms}, %{tenant_id: tenant_id, success: true})
:telemetry.execute([:qeve_lite, :evaluation, :error], %{}, %{tenant_id: tenant_id, error: error_type})
:telemetry.execute([:qeve_lite, :queue, :depth], %{size: queue_size}, %{})
:telemetry.execute([:qeve_lite, :memory, :usage], %{bytes: memory_bytes}, %{})
:telemetry.execute([:qeve_lite, :db, :query_time], %{duration: duration_ms}, %{query_type: :window_fetch})
```

**Key Metrics**:
- Evaluation duration (P50, P95, P99)
- Success rate per tenant
- Queue depth over time
- Memory usage trends
- DB query latencies
- Cache hit rates
- Load shedding events

---

## 12. Safety & Responsibility Boundaries

### 12.1 No Automatic Model Modification

QEVE-Lite performs no automatic modifications to:
- AI model parameters or weights
- Training data or datasets
- Model inference behavior
- Decision thresholds or criteria

All model changes must be explicitly initiated by external systems based on QEVE-Lite output analysis.

### 12.2 No Decision Blocking

QEVE-Lite does not:
- Prevent AI systems from producing outputs
- Modify or filter AI system responses
- Interrupt AI system processing
- Block user requests or model inference

AI system operation continues regardless of QEVE-Lite evaluation results.

### 12.3 Signal-Only Layer

QEVE-Lite functions exclusively as a monitoring and assessment layer:
- **Input**: Aggregated epistemic metrics from completed decisions
- **Processing**: Deterministic mathematical calculations
- **Output**: Structured assessment signals
- **Action**: None - output consumed by external governance systems

### 12.4 No Compliance Certification Behavior

QEVE-Lite explicitly does not:
- Guarantee regulatory compliance
- Provide legal certifications
- Make compliance determinations
- Generate compliance reports
- Ensure adherence to regulatory requirements

Compliance responsibilities remain with system operators and governance processes.

### 12.5 Clear Boundary Between Analytics and Governance

**QEVE-Lite Responsibility** (Analytics):
- Compute epistemic consistency metrics
- Evaluate rule-based thresholds
- Calculate uncertainty amplification
- Classify epistemic risk levels
- Maintain evaluation audit trail

**External System Responsibility** (Governance):
- Interpret QEVE-Lite assessment results
- Make governance decisions based on metrics
- Implement corrective actions
- Ensure regulatory compliance
- Manage business risk based on epistemic signals

**Boundary Enforcement**: No governance logic embedded in QEVE-Lite modules. All business rules and compliance logic implemented in separate governance systems.

---

## 13. Migration Path to Full QEVE (v3)

### 13.1 Stable Interface Guarantees

**Guaranteed Stable APIs** (never changing):
```elixir
# Main evaluation interface
AppAiDrift.QeveLite.evaluate(WindowMetrics.t(), DateTime.t()) :: {:ok, QeveLiteResult.t()} | {:error, term()}

# Result retrieval interface
AppAiDrift.QeveLite.get_result(String.t(), String.t(), DateTime.t()) :: {:ok, QeveLiteResult.t()} | {:error, :not_found}
```

**Guaranteed Stable Struct Fields**:
```elixir
%QeveLiteResult{
  # These fields never change in v3
  epistemic_consistency_score: float(),    # 0.0-1.0
  trinity_lite_status: atom(),            # :pass | :warn | :fail
  uncertainty_amplification_metric: float(), # 0.0+
  epistemic_risk_index: atom(),            # :low | :medium | :high | :critical
  computed_at: DateTime.t()
}
```

### 13.2 Extension Slots in QeveLiteResult

```elixir
%QeveLiteResult{
  # v2 fields (stable)
  epistemic_consistency_score: 0.84,
  trinity_lite_status: :pass,
  uncertainty_amplification_metric: 0.21,
  epistemic_risk_index: :low,
  computed_at: ~U[2026-02-12 10:30:01Z],

  # v3 extension slots (reserved, always nil in v2)
  formal_verification_result: nil,   # Future: Lean4 proof objects
  monte_carlo_uncertainty: nil,      # Future: %{mean: float(), ci_95: {float(), float()}}
  causal_analysis_result: nil,      # Future: causal inference results
  advanced_metrics: nil             # Future: additional metric extensions
}
```

### 13.3 Replacement Strategy for Trinity-Lite

**v2 Implementation**:
```elixir
def validate(window_metrics, evaluation_time) do
  # Simple rule-based validation
  rules = RuleRegistry.get_rules(window_metrics.tenant_id)
  results = Enum.map(rules, &evaluate_rule(&1, window_metrics))
  status = determine_overall_status(results)
  {:ok, status}
end
```

**v3 Migration Strategy**:
```elixir
def validate(window_metrics, evaluation_time) do
  case get_validation_mode(window_metrics.tenant_id) do
    :full_trinity ->
      AppAiDrift.Trinity.Full.validate(window_metrics, evaluation_time)  # Formal verification
    :lite ->
      validate_lite(window_metrics, evaluation_time)  # Current rule-based approach
  end
end
```

**Migration Benefits**:
- Gradual tenant migration from lite to full validation
- A/B testing of validation approaches
- Fallback to lite mode if full validation unavailable

### 13.4 Future Monte Carlo Integration Point

**v2 UAM Calculation**:
```elixir
def calculate(window_metrics, ecs_score, evaluation_time) do
  # Deterministic calculation
  base_uncertainty = window_metrics.uncertainty_avg
  amplified = base_uncertainty + sum_amplification_factors(...)
  {:ok, clamp_to_ceiling(amplified)}
end
```

**v3 Enhancement Strategy**:
```elixir
def calculate(window_metrics, ecs_score, evaluation_time) do
  case get_calculation_mode(window_metrics.tenant_id) do
    :monte_carlo ->
      # Statistical uncertainty sampling
      {:ok, uam_deterministic} = calculate_deterministic(window_metrics, ecs_score, evaluation_time)
      {:ok, uam_stochastic} = MonteCarlo.sample_uncertainty(window_metrics, 1000)
      {:ok, combine_uncertainty_estimates(uam_deterministic, uam_stochastic)}

    :deterministic ->
      calculate_deterministic(window_metrics, ecs_score, evaluation_time)  # Current approach
  end
end
```

### 13.5 Refactor-Safe Design Constraints

**DO in v2** (enables clean v3 migration):
```elixir
# ✅ Configuration-driven behavior
def validate(metrics, evaluation_time) do
  mode = get_validation_mode(metrics.tenant_id)  # Can become :full in v3
  validate_with_mode(metrics, mode, evaluation_time)
end

# ✅ Extensible struct design with reserved fields
%QeveLiteResult{
  # Current fields...
  formal_verification_result: nil  # Reserved for v3
}

# ✅ Modular calculator design
defmodule EcsCalculator do
  def calculate(metrics, evaluation_time, opts \\ []) do
    algorithm = Keyword.get(opts, :algorithm, :standard)  # Can add :ml_enhanced in v3
    calculate_with_algorithm(metrics, algorithm, evaluation_time)
  end
end
```

**AVOID in v2** (blocks clean v3 migration):
```elixir
# ❌ Hard-coded lite assumptions
def trinity_lite_only_function(), do: ...  # Name implies no v3 upgrade

# ❌ Exposed internal calculation details
def get_raw_amplification_factors(), do: ...  # Monte Carlo will change internals

# ❌ Non-extensible return types
def evaluate() :: :pass | :fail  # v3 needs richer status types

# ❌ Validation logic in calculators
def calculate_with_validation(metrics) do  # Couples calculation to validation
```

**Migration Timeline**:
- **v2.1** (6 months): Enhanced ECS with configurable algorithms
- **v2.5** (12 months): Hybrid Trinity (lite + selective full validation)
- **v3.0** (18 months): Full Monte Carlo + Lean4 integration
- **v3.1+** (24 months): Advanced causal analysis + ML-enhanced metrics

---

## 14. Implementation Phases

### 14.1 Phase 1 – Core Modules (3 weeks)

**Deliverables**:
- `ecs_calculator.ex` with weighted normalization model
- `trinity_lite_validator.ex` with rule-based engine
- `uam_calculator.ex` with deterministic amplification (smoothing optional)
- `rule_registry.ex` with database + ETS cache
- `WindowMetrics` and `QeveLiteResult` struct definitions
- `window_aggregator.ex` with deterministic aggregation algorithm

**Test Requirements**:
- Unit tests for each calculator with edge case coverage
- Property-based tests ensuring output bounds (ECS [0,1], UAM ≥ 0)
- Rule evaluation tests with all operator types
- Struct validation tests
- Aggregation algorithm tests with concurrency scenarios
- Determinism verification tests (same inputs = same outputs)

**Acceptance Criteria**:
- All calculators produce deterministic outputs for identical inputs
- ECS calculation handles empty/invalid input gracefully
- TLV supports configurable rules per tenant
- UAM respects configured ceiling values
- Rule registry correctly implements database-first with ETS cache
- Window aggregation handles empty windows correctly
- No retry loops with sleep - single deterministic fetch only

### 14.2 Phase 2 – Engine Integration (1 week)

**Deliverables**:
- Hook integration in `AppAiDrift.Epistemic.Engine.process_event/1`
- Async evaluation task system with supervision
- Feature flag implementation with Enterprise plan checking
- WindowMetrics construction from epistemic state
- Task limiter with backpressure and load shedding

**Test Requirements**:
- Integration tests with real epistemic state data
- Async evaluation timeout and failure handling tests
- Feature flag behavior verification
- Performance benchmarking with simulated load
- Load shedding activation tests
- Task limiter concurrency tests

**Acceptance Criteria**:
- QEVE-Lite evaluation runs asynchronously without blocking main flow
- Feature flag correctly controls evaluation for Enterprise tenants
- Failed evaluations do not impact core drift detection
- WindowMetrics accurately captures epistemic state data
- Task limiter prevents queue saturation
- Load shedding activates correctly under stress

### 14.3 Phase 3 – Config + Audit (1.5 weeks)

**Deliverables**:
- Tenant configuration management with versioning
- Database-first storage with ETS cache layer
- Comprehensive audit logging system with partitioned tables
- Configuration validation and default value handling
- Cache synchronization via PubSub
- Retention enforcement worker

**Test Requirements**:
- Configuration CRUD operation tests
- Audit record generation and storage tests
- Configuration version tracking verification
- PII safety validation (no personal data in logs)
- Cache invalidation propagation tests
- Partition creation and retention enforcement tests

**Acceptance Criteria**:
- Tenants can configure custom thresholds and weights
- All evaluations generate complete audit records
- Configuration changes are versioned with full history
- Audit logs export to JSON with defined schema
- Cache invalidation propagates across distributed nodes
- Retention cleanup runs automatically without data loss

### 14.4 Phase 4 – API + Testing (1 week)

**Deliverables**:
- API response extension with backward compatibility
- Performance optimization and memory management
- Comprehensive test suite with failure mode coverage
- Documentation and integration examples
- Realistic latency profiling

**Test Requirements**:
- API backward compatibility verification
- Load testing with 1000+ concurrent evaluations
- Latency profiling (hot/warm/cold paths)
- Memory usage profiling with 10K tenants
- Failure isolation verification tests

**Acceptance Criteria**:
- API responses maintain backward compatibility
- System handles 1000+ tenant evaluations without degradation
- P95 latency under 120ms in steady state
- Memory usage remains under 50MB at 10K tenant scale
- Core engine unaffected by QEVE-Lite failures

### 14.5 Phase 5 – Enterprise Rollout (0.5 weeks)

**Deliverables**:
- Production deployment configuration
- Enterprise tenant enablement process
- Monitoring dashboard and alerting
- Customer documentation and training materials

**Test Requirements**:
- Production smoke tests with real Enterprise tenants
- Monitoring system verification
- Performance baseline establishment
- Customer acceptance testing

**Acceptance Criteria**:
- QEVE-Lite successfully deployed to production
- Enterprise tenants can enable feature with self-service
- Monitoring captures all key performance metrics
- Customer documentation enables independent usage

---

## 15. Testing Strategy

### 15.1 Unit Tests Per Calculator

**EcsCalculator Tests**:
```elixir
defmodule AppAiDrift.QeveLite.EcsCalculatorTest do
  # Boundary value tests
  test "handles empty confidence trend gracefully" do
    metrics = %WindowMetrics{confidence_trend: [], ...}
    {:ok, ecs} = EcsCalculator.calculate(metrics, DateTime.utc_now())
    assert ecs >= 0.0 and ecs <= 1.0
  end

  # Edge case tests
  test "handles NaN values in input" do
    metrics = %WindowMetrics{confidence_avg: :nan, ...}
    {:ok, ecs} = EcsCalculator.calculate(metrics, DateTime.utc_now())
    assert is_float(ecs) and ecs >= 0.0
  end

  # Deterministic behavior tests
  test "produces identical outputs for identical inputs" do
    metrics = build_sample_metrics()
    eval_time = ~U[2026-02-12 10:30:00Z]
    {:ok, ecs1} = EcsCalculator.calculate(metrics, eval_time)
    {:ok, ecs2} = EcsCalculator.calculate(metrics, eval_time)
    assert ecs1 == ecs2
  end
end
```

**TrinityLiteValidator Tests**:
```elixir
defmodule AppAiDrift.QeveLite.TrinityLiteValidatorTest do
  # Rule evaluation tests
  test "evaluates all operator types correctly" do
    operators = [:gte, :lte, :gt, :lt, :eq, :neq]
    eval_time = DateTime.utc_now()
    Enum.each(operators, fn op ->
      rule = %Rule{metric_key: :confidence_avg, operator: op, threshold: 0.5}
      metrics = %WindowMetrics{confidence_avg: 0.7}
      result = evaluate_rule(rule, metrics)
      assert %RuleResult{} = result
    end)
  end

  # Status mapping tests
  test "maps rule failures to correct overall status" do
    assert determine_overall_status([critical_failure]) == :fail
    assert determine_overall_status([warning_failure]) == :warn
    assert determine_overall_status([all_passes]) == :pass
  end
end
```

**UAM Smoothing Tests**:
```elixir
defmodule AppAiDrift.QeveLite.UamCalculatorTest do
  test "core UAM calculation without smoothing" do
    metrics = build_sample_metrics()
    ecs = 0.75
    eval_time = ~U[2026-02-12 10:30:00Z]

    {:ok, uam} = UamCalculator.calculate(metrics, ecs, eval_time)

    assert is_float(uam)
    assert uam >= 0.0
  end

  @tag :enterprise_optional
  test "moving average smoothing is deterministic" do
    metrics = build_sample_metrics()
    ecs = 0.75
    eval_time = ~U[2026-02-12 10:30:00Z]
    opts = [type: :moving_average, window_size: 3]

    {:ok, uam1} = UamCalculator.calculate_with_smoothing(metrics, ecs, eval_time, opts)
    {:ok, uam2} = UamCalculator.calculate_with_smoothing(metrics, ecs, eval_time, opts)

    assert uam1 == uam2
  end

  @tag :enterprise_optional
  test "exponential smoothing produces stable results" do
    metrics = build_sample_metrics()
    ecs = 0.75
    eval_time = ~U[2026-02-12 10:30:00Z]
    opts = [type: :exponential, alpha: 0.3]

    {:ok, uam} = UamCalculator.calculate_with_smoothing(metrics, ecs, eval_time, opts)

    assert uam >= 0.0
    assert is_float(uam)
  end
end
```

### 15.2 Property-Based Tests for Metric Bounds

```elixir
defmodule AppAiDrift.QeveLite.PropertyTest do
  use ExUnitProperties

  # ECS bounds property
  property "ECS always returns value in [0.0, 1.0]" do
    check all confidence_avg <- float(min: 0.0, max: 1.0),
              uncertainty_avg <- float(min: 0.0, max: 1.0),
              coherence_avg <- float(min: 0.0, max: 1.0) do
      metrics = %WindowMetrics{
        confidence_avg: confidence_avg,
        uncertainty_avg: uncertainty_avg,
        coherence_avg: coherence_avg
      }
      eval_time = DateTime.utc_now()
      {:ok, ecs} = EcsCalculator.calculate(metrics, eval_time)
      assert ecs >= 0.0 and ecs <= 1.0
    end
  end

  # UAM bounds property
  property "UAM never returns negative values" do
    check all base_uncertainty <- float(min: 0.0, max: 1.0),
              ecs <- float(min: 0.0, max: 1.0) do
      metrics = build_metrics_with_uncertainty(base_uncertainty)
      eval_time = DateTime.utc_now()
      {:ok, uam} = UamCalculator.calculate(metrics, ecs, eval_time)
      assert uam >= 0.0
    end
  end
end
```

### 15.3 Threshold Boundary Tests

```elixir
defmodule AppAiDrift.QeveLite.ThresholdTest do
  # Test exactly at threshold values
  test "rule evaluation at exact threshold boundaries" do
    rule = %Rule{metric_key: :confidence_avg, operator: :gte, threshold: 0.5}
    eval_time = DateTime.utc_now()

    # Exactly at threshold
    metrics_at = %WindowMetrics{confidence_avg: 0.5}
    assert evaluate_rule(rule, metrics_at).passes == true

    # Just below threshold
    metrics_below = %WindowMetrics{confidence_avg: 0.4999}
    assert evaluate_rule(rule, metrics_below).passes == false

    # Just above threshold
    metrics_above = %WindowMetrics{confidence_avg: 0.5001}
    assert evaluate_rule(rule, metrics_above).passes == true
  end

  # Float precision boundary tests
  test "handles floating point precision at boundaries" do
    rule = %Rule{metric_key: :confidence_avg, operator: :eq, threshold: 0.1}
    # Test values that might have precision issues
    metrics = %WindowMetrics{confidence_avg: 0.1 + 0.0000001}
    result = evaluate_rule(rule, metrics)
    # Should use tolerance for float equality
    assert result.passes == true
  end
end
```

### 15.4 Config Override Tests

```elixir
defmodule AppAiDrift.QeveLite.ConfigTest do
  test "tenant config overrides default values" do
    tenant_id = "test_tenant"

    # Set custom ECS weights
    custom_weights = %{confidence: 0.5, coherence: 0.3, contradiction: 0.2}
    :ok = ConfigManager.set_ecs_weights(tenant_id, custom_weights)

    # Verify override is used
    weights = ConfigManager.get_ecs_weights(tenant_id)
    assert weights == custom_weights
    assert weights != ConfigManager.get_default_ecs_weights()
  end

  test "config validation prevents invalid configurations" do
    tenant_id = "test_tenant"

    # Invalid weights (don't sum to 1.0)
    invalid_weights = %{confidence: 0.5, coherence: 0.3, contradiction: 0.3}
    {:error, reason} = ConfigManager.set_ecs_weights(tenant_id, invalid_weights)
    assert reason =~ "weights must sum to 1.0"
  end

  test "cache invalidation propagates across nodes" do
    tenant_id = "test_tenant"

    # Update config
    :ok = ConfigManager.set_config(tenant_id, %{uam_ceiling: 5.0})

    # Verify cache invalidated locally
    refute cached_config_exists?(tenant_id)

    # Verify PubSub broadcast sent
    assert_receive {:invalidate_tenant, ^tenant_id}, 1000
  end
end
```

### 15.5 Performance Benchmarks

```elixir
defmodule AppAiDrift.QeveLite.BenchmarkTest do
  use ExUnit.Case

  @tag :benchmark
  test "hot path evaluation performance" do
    # Pre-warm caches
    metrics = build_sample_metrics()
    warm_caches(metrics.tenant_id)

    eval_time = DateTime.utc_now()

    # Measure hot path
    {duration_us, {:ok, _result}} = :timer.tc(fn ->
      AppAiDrift.QeveLite.evaluate(metrics, eval_time)
    end)

    duration_ms = duration_us / 1000

    # Hot path target: <10ms
    assert duration_ms < 10.0, "Hot path took #{duration_ms}ms, expected < 10ms"
  end

  @tag :benchmark
  test "cold path evaluation with DB fetch" do
    clear_all_caches()
    metrics = build_sample_metrics()
    eval_time = DateTime.utc_now()

    # Measure cold path
    {duration_us, {:ok, _result}} = :timer.tc(fn ->
      AppAiDrift.QeveLite.evaluate(metrics, eval_time)
    end)

    duration_ms = duration_us / 1000

    # Cold path target: <100ms
    assert duration_ms < 100.0, "Cold path took #{duration_ms}ms, expected < 100ms"
  end

  @tag :benchmark
  test "concurrent evaluation benchmarks" do
    metrics_list = Enum.map(1..100, fn _ -> build_sample_metrics() end)
    eval_time = DateTime.utc_now()

    {duration_us, results} = :timer.tc(fn ->
      Task.async_stream(metrics_list, &AppAiDrift.QeveLite.evaluate(&1, eval_time))
      |> Enum.to_list()
    end)

    # All evaluations should succeed
    assert Enum.all?(results, &match?({:ok, {:ok, _}}, &1))

    duration_ms = duration_us / 1000
    assert duration_ms < 200.0, "100 concurrent evaluations took #{duration_ms}ms"
  end
end
```

### 15.6 Regression Test Requirements

**Mandatory Regression Tests**:
1. **Metric Stability**: Identical inputs always produce identical outputs
2. **API Compatibility**: Response format never changes for existing fields
3. **Configuration Compatibility**: Existing configurations remain valid
4. **Performance Regression**: Evaluation time never exceeds baseline + 20%
5. **Memory Regression**: Memory usage never exceeds baseline + 15%

**Regression Test Automation**:
```bash
# Run before every release
mix test --only regression
mix test --only benchmark
mix test --only compatibility
```

### 15.7 Failure Mode Tests

```elixir
defmodule AppAiDrift.QeveLite.FailureModeTest do
  test "handles evaluation timeout gracefully" do
    metrics = build_metrics_with_large_dataset()
    eval_time = DateTime.utc_now()

    {:error, :timeout} = AppAiDrift.QeveLite.evaluate_with_timeout(metrics, eval_time, 5000)
  end

  test "handles storage failures without affecting main flow" do
    :meck.expect(AuditLogger, :store, 2, {:error, :storage_unavailable})

    metrics = build_sample_metrics()
    eval_time = DateTime.utc_now()
    {:ok, _result} = AppAiDrift.QeveLite.evaluate(metrics, eval_time)

    assert_received {:log, :error, "Failed to store audit record"}
  end

  test "core engine unaffected by QEVE-Lite crash" do
    :meck.expect(AppAiDrift.QeveLite, :evaluate, 2, fn _, _ -> raise "QEVE crash" end)

    {:ok, result} = AppAiDrift.Epistemic.Engine.process_event(sample_event)

    assert result.confidence != nil
    assert result.drift_detected != nil
  end

  test "load shedding activates under queue saturation" do
    Enum.each(1..1100, fn _ ->
      TaskLimiter.start_evaluation("tenant", "system", DateTime.utc_now())
    end)

    :ok = maybe_evaluate_with_load_shedding(sample_state, sample_event)

    assert get_dropped_count() > 0
  end
end
```

---

## 16. Revision Log

### Version 1.2 (2026-02-12)

**Performance Model - Realistic Estimates**:
- Replaced optimistic sub-millisecond claims with conservative estimates
- Added hot/warm/cold path breakdown: 4ms / 20-35ms / 45-85ms
- Explicit steady-state median: 30ms (conservative)
- P95 estimate: 80-120ms
- Worst-case under saturation: 215-455ms
- Added detailed cost breakdown: DB reads (15-30ms), JSON serialization (4-7ms), async queue delays (1-200ms)
- Multi-tenant scaling impact documented (10-200% latency increase at scale)

**WindowAggregator Simplification**:
- Removed `Process.sleep(100)` retry loop (Section 3.4)
- Replaced with single deterministic fetch of closed window only
- Clarified late-event policy: evaluation on window N-1
- No blocking retry behavior
- Deterministic bucket selection only

**Composite Risk Weight Decision** (Section 6.4):
- **OPTION A CHOSEN**: Fixed and versioned with engine
- Rationale: Determinism, simplicity, auditability, reduced configuration surface
- Weights hardcoded: @ecs_weight=0.4, @tlv_weight=0.4, @uam_weight=0.2
- Engine version bump required for weight changes
- Audit records track engine version for weight reconstruction
- Future configurability deferred to v3+ as opt-in feature

**Memory Safety Strategy** (Section 7.3):
- **Removed per-task heap limits entirely**
- Rationale: Short-lived tasks (<5s), timeout protection sufficient, false positive risk
- Replaced with system-wide memory monitoring via Telemetry
- Aggregate memory threshold: 100MB alert
- Memory risk profile documented: 500KB-3MB per evaluation, 250-500MB for 500 concurrent
- Failure mode: Timeout prevents accumulation, OOM protection at OS level

**Smoothing as Optional Sub-Feature** (Section 4.2.4.1):
- New subsection: "Smoothing Sub-Feature (Enterprise Optional)"
- Explicitly marked as disabled by default
- Requires explicit tenant configuration
- Adds DB dependency and 5-15ms latency overhead
- Not required for core QEVE-Lite operation
- Clear separation: Core vs Optional Stability Enhancement Layer
- Test tags: @tag :enterprise_optional

### Version 1.1 (2026-02-12)

**Determinism Hardening**:
- Injected time dependency explicitly in `evaluate/2` signature
- Removed `DateTime.utc_now()` from pure computation paths
- All calculator functions now accept `evaluation_time` parameter
- Deterministic boundaries explicitly documented

**Window Aggregation Specification** (NEW SECTION 3):
- Complete aggregation algorithm with database queries
- Window boundary calculation with epoch alignment
- Concurrency guarantees and race condition handling
- Late event policy and empty window behavior
- Minimum sample threshold validation
- Idempotency guarantees with evaluation cache

**Storage & Cache Model Clarification** (Section 5):
- ETS explicitly defined as cache layer only
- Database defined as source of truth
- Cache invalidation via Phoenix PubSub for distributed nodes
- Fallback behavior when cache missing documented
- Config reload on deployment strategy added
- Database schema for tenant configs added

**UAM Stability Safeguards** (Section 6.3):
- Optional smoothing layer with moving average and exponential dampening
- Deterministic smoothing formulas provided
- Configuration options documented
- Default remains deterministic linear model

**Failure Isolation Model** (NEW SECTION 7):
- Task supervision strategy with supervisor tree
- Maximum concurrent tasks: 500 per node
- Timeout protection: 5 seconds per evaluation
- Backpressure behavior with load shedding at 1000 queue depth
- Explicit guarantee that core engine unaffected by QEVE failures

**Database Schema for Audit Records** (Section 9.1):
- Complete table definition with indexes
- Partition strategy by year-month for retention management
- Automated partition creation function
- Retention enforcement mechanism with Oban worker
- Export API interface added

**Deterministic Composite Risk Index** (Section 6.4):
- Explicit weight values documented
- Range normalization formulas provided
- Edge-case behavior examples
- Guaranteed output invariants listed

**Performance Model Refinement** (Section 11):
- Async queue growth model with mathematical formulas
- Load shedding strategy with trigger conditions
- Steady-state and saturation conditions defined

**Testing Enhancements** (Section 15):
- Worst-case latency benchmark tests
- Load shedding activation tests
- Cache invalidation propagation tests

### Version 1.0 (2026-02-12)

Initial unified implementation plan with 12 sections covering scope, architecture, modules, metrics, configuration, audit, API, performance, safety, migration, implementation, and testing.

---

**Implementation Plan Complete (v1.2)**

**Document Status**: Production-Hardened Engineering Specification
**Next Steps**: Technical review → Resource allocation → Phase 1 implementation
**Success Criteria**: All acceptance criteria met, realistic performance benchmarks achieved, failure isolation verified
**Risk Mitigation**: Comprehensive testing strategy with conservative estimates and production-realistic modeling

---

*Document Version: 1.2*
*Classification: Technical Implementation Plan*
*Distribution: Engineering, Product Management, Enterprise Customer Success*
