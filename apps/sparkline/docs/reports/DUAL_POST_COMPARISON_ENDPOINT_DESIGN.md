# Dual Post Comparison Endpoint - Design Specification

**Date**: 2026-01-23
**Status**: Design Phase
**Use Case**: A/B Testing for Social Media Posts
**Objective**: Create standalone JWT-authenticated endpoint for side-by-side post comparison

---

## Executive Summary

This document specifies the design for a new API endpoint (`/api/v1/analyze_jwt_dual`) that analyzes two social media posts simultaneously using the existing Sparkline analysis engine and returns detailed comparative metrics optimized for A/B testing workflows.

### Key Requirements

- ✅ **Standalone Endpoint**: New endpoint, not an extension of existing single-post endpoint
- ✅ **Same Analysis Engine**: Reuse existing analysis logic for consistency
- ✅ **Side-by-Side Comparison**: Compare metrics between two posts
- ✅ **Detailed Analysis**: Very detailed comparative metrics
- ✅ **Privacy Separation**: Public metrics for users, private metrics for internal logging
- ✅ **A/B Testing Optimized**: Winner determination, confidence scores, actionable recommendations

---

## 1. Architecture Design

### Option A: Sequential Analysis (Recommended for v1)

```
User Request (2 posts)
  → Analyze Post A (existing engine)
  → Analyze Post B (existing engine)
  → Compare Results
  → Return Comparison
```

**Advantages**:
- ✅ Zero duplication of analysis logic
- ✅ Consistent with single-post behavior
- ✅ Easy to maintain (changes to engine affect both)
- ✅ Clear error handling per post
- ✅ Simpler implementation for initial version

**Disadvantages**:
- ⚠️ 2× analysis latency (sequential execution)
- ⚠️ Not truly parallel

**Performance Target**: < 2s (P50 latency)

### Option B: Parallel Analysis (Future Optimization)

```
User Request (2 posts)
  ↓
  ├─→ Task.async: Analyze Post A
  └─→ Task.async: Analyze Post B
      ↓
  Task.await_many
      ↓
  Compare Results
      ↓
  Return Comparison
```

**Advantages**:
- ✅ ~50% faster than sequential (parallel execution)
- ✅ Better resource utilization
- ✅ Same engine reuse as Option A

**Disadvantages**:
- ⚠️ More complex error handling (task failures)
- ⚠️ Requires proper timeout management

**Performance Target**: < 1.5s (P50 latency)

**Migration Path**: Implement Option A first, measure performance, migrate to Option B if latency becomes an issue.

---

## 2. API Specification

### Endpoint

**Route**: `POST /api/v1/analyze_jwt_dual`

**Authentication**: JWT (Bearer token, same as `/api/v1/analyze_jwt`)

**Rate Limiting**: Same as single-post endpoint (100 requests/minute per user)

### Request Schema

```json
{
  "post_a": {
    "text": "First post to analyze",
    "context": "optional context for post A"
  },
  "post_b": {
    "text": "Second post to analyze",
    "context": "optional context for post B"
  },
  "options": {
    "include_recommendations": true,
    "confidence_threshold": 0.8,
    "metric_weights": {
      "viral_potential": 1.0,
      "engagement_score": 0.8,
      "clarity_score": 0.5
    }
  }
}
```

**Field Descriptions**:

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `post_a.text` | string | Yes | Text content of first post (max 5000 chars) |
| `post_a.context` | string | No | Additional context for analysis |
| `post_b.text` | string | Yes | Text content of second post (max 5000 chars) |
| `post_b.context` | string | No | Additional context for analysis |
| `options.include_recommendations` | boolean | No | Include actionable recommendations (default: true) |
| `options.confidence_threshold` | float | No | Minimum confidence for winner selection (default: 0.8) |
| `options.metric_weights` | object | No | Custom weights for metrics (default: equal weights) |

### Response Schema (200 OK)

```json
{
  "post_a": {
    "text": "First post to analyze",
    "analysis": {
      "viral_potential": 0.75,
      "engagement_score": 0.82,
      "clarity_score": 0.88,
      "emotional_tone": "positive",
      "key_topics": ["innovation", "technology"],
      "emoji_present": true,
      "hashtag_count": 2,
      "word_count": 12
    }
  },
  "post_b": {
    "text": "Second post to analyze",
    "analysis": {
      "viral_potential": 0.62,
      "engagement_score": 0.71,
      "clarity_score": 0.91,
      "emotional_tone": "neutral",
      "key_topics": ["technology", "product"],
      "emoji_present": false,
      "hashtag_count": 0,
      "word_count": 15
    }
  },
  "comparison": {
    "winner": "post_a",
    "confidence": 0.85,
    "metrics": {
      "viral_potential": {
        "post_a": 0.75,
        "post_b": 0.62,
        "difference": 0.13,
        "difference_percent": 21.0,
        "advantage": "post_a"
      },
      "engagement_score": {
        "post_a": 0.82,
        "post_b": 0.71,
        "difference": 0.11,
        "difference_percent": 15.5,
        "advantage": "post_a"
      },
      "clarity_score": {
        "post_a": 0.88,
        "post_b": 0.91,
        "difference": -0.03,
        "difference_percent": -3.3,
        "advantage": "post_b"
      }
    },
    "summary": {
      "total_comparisons": 15,
      "post_a_wins": 9,
      "post_b_wins": 4,
      "ties": 2,
      "overall_advantage": "post_a"
    },
    "recommendations": [
      "Post A has 21% higher viral potential",
      "Post A benefits from emoji usage and hashtag strategy",
      "Post B has slightly better clarity but lower engagement",
      "Consider using Post A for maximum reach and engagement"
    ]
  },
  "metadata": {
    "analyzed_at": "2026-01-23T10:30:00Z",
    "engine_version": "v1.0",
    "analysis_duration_ms": 1250,
    "credits_consumed": 2
  }
}
```

### Error Responses

| Status Code | Scenario | Response |
|-------------|----------|----------|
| `400 Bad Request` | Invalid input (missing posts, invalid format) | `{"error": "validation_failed", "details": [...]}` |
| `401 Unauthorized` | Invalid/missing JWT | `{"error": "unauthorized", "message": "Invalid or missing token"}` |
| `422 Unprocessable Entity` | Analysis failed for one or both posts | `{"error": "analysis_failed", "details": {...}}` |
| `429 Too Many Requests` | Rate limit exceeded | `{"error": "rate_limit_exceeded", "retry_after": 60}` |
| `500 Internal Server Error` | Unexpected failure | `{"error": "internal_error", "message": "..."}` |

---

## 3. Comparison Framework

### Metric Comparison Types

| Metric Type | Comparison Method | Example Output |
|-------------|-------------------|----------------|
| **Scalar Values** | Absolute difference + percentage | `viral_potential: 0.75 vs 0.62 (+0.13, +21%)` |
| **Boolean Flags** | Match/mismatch | `emoji_present: true vs false` |
| **Array/List** | Set operations | `hashtags: [A, B] vs [B, C] → common: [B]` |
| **Nested Objects** | Recursive comparison | Deep diff of engagement metrics |
| **Confidence Scores** | Statistical significance | Winner if difference > confidence threshold |

### Winner Determination Algorithm

```elixir
def determine_winner(comparison_metrics, confidence_threshold \\ 0.8) do
  # Count metric advantages
  wins = count_metric_advantages(comparison_metrics)

  # Calculate win rate
  total = wins.post_a + wins.post_b + wins.ties
  win_rate = wins.post_a / total

  # Calculate confidence
  confidence = calculate_confidence(comparison_metrics)

  # Determine winner
  cond do
    confidence < confidence_threshold ->
      "inconclusive"

    win_rate > 0.6 ->
      "post_a"

    win_rate < 0.4 ->
      "post_b"

    true ->
      "tie"
  end
end
```

### Confidence Calculation

Confidence is calculated based on:
1. **Consistency**: How many metrics agree on the winner
2. **Magnitude**: Size of differences between metrics
3. **Statistical Significance**: Whether differences are meaningful or noise

```elixir
def calculate_confidence(comparison_metrics) do
  consistencies =
    comparison_metrics
    |> Enum.map(fn {_metric, comparison} ->
      {comparison.advantage, comparison.difference_percent}
    end)

  # Majority advantage
  majority_advantage = most_common_advantage(consistencies)
  majority_count = count_matching(consistencies, majority_advantage)
  consistency_score = majority_count / length(consistencies)

  # Average magnitude of advantages
  magnitudes =
    consistencies
    |> Enum.filter(fn {adv, _} -> adv == majority_advantage end)
    |> Enum.map(fn {_, mag} -> mag end)

  magnitude_score = Enum.sum(magnitudes) / max(length(magnitudes), 1) / 100

  # Combined confidence
  (consistency_score * 0.7) + (magnitude_score * 0.3)
end
```

---

## 4. Public vs Private Metrics

### Public Metrics (Returned to User)

These metrics are included in the API response:

- ✅ Winner determination (`post_a`, `post_b`, `tie`, `inconclusive`)
- ✅ Confidence score
- ✅ Key metric comparisons (viral potential, engagement, clarity, etc.)
- ✅ Comparison summary (wins, ties, overall advantage)
- ✅ Actionable recommendations
- ✅ Metadata (timestamp, engine version, duration, credits)

### Private Metrics (Internal Only)

These metrics are logged but NOT returned to users:

- 🔒 Raw LLM outputs and prompts
- 🔒 Internal confidence calculations (intermediate steps)
- 🔒 Model-specific scores (temperature, top_p, etc.)
- 🔒 Processing timestamps and durations (granular)
- 🔒 Error recovery attempts and retry counts
- 🔒 Debug information (stack traces, context)
- 🔒 Request/response payloads to external services
- 🔒 Cache hit/miss statistics

### Implementation Pattern

```elixir
defmodule Sparkline.Analysis.DualAnalyzer do
  require Logger

  def analyze_and_compare(post_a, post_b, user_id, opts) do
    # Analyze both posts
    analysis_a = analyze_post(post_a, user_id, opts)
    analysis_b = analyze_post(post_b, user_id, opts)

    # Generate full comparison (public + private)
    full_comparison = compare_analyses(analysis_a, analysis_b, opts)

    # Separate public and private metrics
    public_comparison = filter_public_metrics(full_comparison)
    private_comparison = filter_private_metrics(full_comparison)

    # Log private metrics (NOT returned to user)
    Logger.info("Dual analysis completed",
      user_id: user_id,
      private_metrics: private_comparison,
      analysis_duration_ms: full_comparison.metadata.duration_ms
    )

    # Return only public comparison
    %{
      post_a: %{text: post_a.text, analysis: analysis_a},
      post_b: %{text: post_b.text, analysis: analysis_b},
      comparison: public_comparison,
      metadata: build_metadata(full_comparison)
    }
  end

  defp filter_public_metrics(full_comparison) do
    %{
      winner: full_comparison.winner,
      confidence: full_comparison.confidence,
      metrics: full_comparison.metrics,
      summary: full_comparison.summary,
      recommendations: full_comparison.recommendations
    }
  end

  defp filter_private_metrics(full_comparison) do
    %{
      raw_llm_outputs: full_comparison.raw_llm_outputs,
      confidence_breakdown: full_comparison.confidence_breakdown,
      model_params: full_comparison.model_params,
      processing_times: full_comparison.processing_times,
      error_recovery: full_comparison.error_recovery,
      debug_info: full_comparison.debug_info
    }
  end
end
```

---

## 5. Implementation Phases

### Phase 1: Core Comparison Engine (Week 1)

**Goal**: Build comparison logic and winner determination

**Deliverables**:
- ✅ Sequential dual analysis
- ✅ Metric comparison logic
- ✅ Winner determination algorithm
- ✅ Confidence calculation
- ✅ Unit tests for comparison engine

**Files Created**:
```
lib/sparkline/analysis/
├── dual_analyzer.ex           # Main orchestration
├── comparison_engine.ex       # Metric comparison logic
├── winner_selector.ex         # Winner determination
└── comparison_formatter.ex    # Response formatting
```

**Tests**:
```
test/sparkline/analysis/
├── dual_analyzer_test.exs
├── comparison_engine_test.exs
└── winner_selector_test.exs
```

### Phase 2: API Integration (Week 1-2)

**Goal**: Expose endpoint with JWT authentication

**Deliverables**:
- ✅ New endpoint with JWT auth
- ✅ OpenAPI schema definitions
- ✅ Request validation
- ✅ Error handling
- ✅ Integration tests

**Files Created**:
```
lib/sparkline_web/
├── controllers/api/v1/
│   └── analysis_dual_controller.ex
└── schemas/analysis_jwt_dual/
    ├── request.ex
    └── response.ex
```

**Router Changes**:
```elixir
# lib/sparkline_web/router.ex
scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
  pipe_through [:api, :api_spec, :api_security, :jwt_auth]

  # Existing single-post endpoint
  post "/analyze_jwt", AnalysisController, :create_jwt

  # NEW: Dual post comparison endpoint
  post "/analyze_jwt_dual", AnalysisDualController, :create_dual
end
```

**Tests**:
```
test/sparkline_web/controllers/api/v1/
└── analysis_dual_controller_test.exs
```

### Phase 3: Public/Private Separation (Week 2)

**Goal**: Ensure no private metrics leak to public response

**Deliverables**:
- ✅ Metric classification (public vs private)
- ✅ Filtered response generation
- ✅ Private metric logging
- ✅ Contract tests (ensure no leakage)

**Files Created**:
```
lib/sparkline/analysis/
├── comparison_filter.ex       # Public/private metric filtering
└── comparison_logger.ex       # Private metric logging
```

**Tests**:
```
test/sparkline/analysis/
├── comparison_filter_test.exs
└── comparison_no_leakage_contract_test.exs
```

### Phase 4: A/B Testing Enhancements (Week 3)

**Goal**: Add statistical significance and actionable recommendations

**Deliverables**:
- ✅ Statistical significance testing
- ✅ Confidence-based winner selection
- ✅ Actionable recommendations generator
- ✅ Weighted metric comparison
- ✅ A/B testing documentation

**Files Created**:
```
lib/sparkline/analysis/
├── statistical_significance.ex  # Confidence calculations
└── recommendation_engine.ex     # Actionable insights
```

**Tests**:
```
test/sparkline/analysis/
├── statistical_significance_test.exs
└── recommendation_engine_test.exs
```

### Phase 5: Performance Optimization (Week 3-4)

**Goal**: Optimize latency and throughput

**Deliverables**:
- ✅ Migrate to parallel analysis (Option B)
- ✅ Add caching for repeated comparisons
- ✅ Performance benchmarks
- ✅ Load testing

**Files Modified**:
```
lib/sparkline/analysis/
└── dual_analyzer.ex  # Add parallel execution
```

**Benchmarks**:
```
benchmarks/
└── dual_analysis_benchmark.exs
```

---

## 6. Technical Considerations

### 6.1 Error Handling Strategy

| Scenario | Behavior | HTTP Status | Response |
|----------|----------|-------------|----------|
| **Post A fails, Post B succeeds** | Return partial results | 422 | Include error for Post A, full analysis for Post B |
| **Post B fails, Post A succeeds** | Return partial results | 422 | Include full analysis for Post A, error for Post B |
| **Both posts fail** | Return error details | 422 | Error details for both posts |
| **Comparison logic fails** | Return raw analyses | 200 | Both analyses, no comparison section |
| **Timeout** | Return timeout error | 500 | Partial results if available |
| **Invalid JWT** | Return auth error | 401 | Standard JWT error message |
| **Insufficient credits** | Return quota error | 402 | Payment required message |

### 6.2 Performance Targets

| Metric | v1 Target (Sequential) | v2 Target (Parallel) | Rationale |
|--------|------------------------|----------------------|-----------|
| **P50 Latency** | < 2s | < 1.5s | Sequential: ~1s each, Parallel: 50% faster |
| **P95 Latency** | < 4s | < 3s | Allow for retries and LLM variance |
| **P99 Latency** | < 6s | < 4.5s | Extreme cases |
| **Throughput** | 100 req/min | 150 req/min | Same rate limit as single-post initially |
| **Success Rate** | > 99% | > 99.5% | High reliability requirement |

### 6.3 Credit Consumption

**Option A: Double Credits (Recommended)**
- Analyze 2 posts → consume 2 credits
- Simple, fair, predictable
- Easy to understand for users
- Consistent with single-post pricing

**Option B: 1.5× Credits**
- Analyze 2 posts → consume 1.5 credits (rounded up to 2)
- Incentivize A/B testing with discounted rate
- More complex billing logic
- Requires explanation to users

**Decision**: Use **Option A (Double Credits)** for v1 simplicity.

**Implementation**:
```elixir
def calculate_credits_consumed(post_a_analysis, post_b_analysis) do
  credits_a = post_a_analysis.credits_consumed || 1
  credits_b = post_b_analysis.credits_consumed || 1
  credits_a + credits_b
end
```

### 6.4 Caching Strategy

**Cache Individual Analyses (Not Comparisons)**

Rationale: If the same post appears in multiple comparisons, reuse its analysis.

```elixir
defmodule Sparkline.Analysis.DualAnalyzer do
  @cache_ttl :timer.hours(1)

  def analyze_with_cache(post_text, user_id, opts) do
    cache_key = generate_cache_key(post_text, user_id, opts)

    case Cachex.get(:analysis_cache, cache_key) do
      {:ok, nil} ->
        # Cache miss - analyze and cache
        result = analyze_post(post_text, user_id, opts)
        Cachex.put(:analysis_cache, cache_key, result, ttl: @cache_ttl)
        result

      {:ok, cached_result} ->
        # Cache hit - reuse
        Logger.debug("Cache hit for analysis", cache_key: cache_key)
        cached_result
    end
  end

  defp generate_cache_key(post_text, user_id, opts) do
    # Include options in cache key to avoid stale results
    hash_input = "#{post_text}:#{user_id}:#{inspect(opts)}"
    :crypto.hash(:sha256, hash_input) |> Base.encode16()
  end
end
```

**Cache Invalidation**:
- TTL: 1 hour (analyses shouldn't change frequently)
- Manual invalidation if engine version changes
- User-specific cache keys (privacy)

### 6.5 Rate Limiting

**Strategy**: Same as single-post endpoint

| Scope | Limit | Window |
|-------|-------|--------|
| **Per User** | 100 requests | 1 minute |
| **Per Workspace** | 1000 requests | 1 minute |
| **Global** | 10,000 requests | 1 minute |

**Implementation**: Reuse existing rate limiting plugs.

---

## 7. A/B Testing Integration Patterns

### Pattern 1: Simple Winner Selection

```elixir
def simple_winner(comparison_metrics) do
  wins = count_metric_advantages(comparison_metrics)

  cond do
    wins.post_a > wins.post_b -> "post_a"
    wins.post_b > wins.post_a -> "post_b"
    true -> "tie"
  end
end
```

### Pattern 2: Weighted Winner Selection

```elixir
@metric_weights %{
  viral_potential: 1.0,      # Primary metric (100% weight)
  engagement_score: 0.8,     # Secondary metric (80% weight)
  clarity_score: 0.5,        # Tertiary metric (50% weight)
  emotional_tone: 0.3        # Low-priority metric (30% weight)
}

def weighted_winner(comparison_metrics, custom_weights \\ @metric_weights) do
  score_a = Enum.reduce(custom_weights, 0, fn {metric, weight}, acc ->
    advantage = comparison_metrics[metric][:advantage]
    if advantage == "post_a", do: acc + weight, else: acc
  end)

  score_b = Enum.reduce(custom_weights, 0, fn {metric, weight}, acc ->
    advantage = comparison_metrics[metric][:advantage]
    if advantage == "post_b", do: acc + weight, else: acc
  end)

  cond do
    score_a > score_b -> "post_a"
    score_b > score_a -> "post_b"
    true -> "tie"
  end
end
```

### Pattern 3: Confidence-Based Winner Selection

```elixir
def confidence_based_winner(comparison_metrics, threshold \\ 0.8) do
  confidence = calculate_confidence(comparison_metrics)
  simple_winner = simple_winner(comparison_metrics)

  if confidence >= threshold do
    simple_winner
  else
    "inconclusive"
  end
end
```

### Pattern 4: Recommendation Generation

```elixir
def generate_recommendations(comparison, winner) do
  recommendations = []

  # Viral potential recommendation
  vp = comparison.metrics.viral_potential
  if vp.difference_percent > 10 do
    recommendations = [
      "#{winner} has #{Float.round(vp.difference_percent, 1)}% higher viral potential"
      | recommendations
    ]
  end

  # Engagement recommendation
  eng = comparison.metrics.engagement_score
  if eng.difference > 0.15 do
    recommendations = [
      "#{winner} shows significantly stronger engagement signals (#{Float.round(eng.difference * 100, 1)}% higher)"
      | recommendations
    ]
  end

  # Clarity vs engagement tradeoff
  if comparison.metrics.clarity_score.advantage != winner do
    loser = if winner == "post_a", do: "post_b", else: "post_a"
    recommendations = [
      "#{loser} has better clarity, but #{winner} has stronger overall engagement"
      | recommendations
    ]
  end

  # Emoji/hashtag strategy
  if comparison.post_a.emoji_present and not comparison.post_b.emoji_present and winner == "post_a" do
    recommendations = [
      "Emoji usage in #{winner} likely contributes to higher engagement"
      | recommendations
    ]
  end

  # Final recommendation
  recommendations = [
    "Consider using #{winner} for maximum reach and engagement"
    | recommendations
  ]

  recommendations
end
```

---

## 8. Example Scenarios

### Scenario 1: Clear Winner (High Confidence)

**Request**:
```json
{
  "post_a": {
    "text": "🚀 Excited to announce our new AI-powered tool! #innovation #AI #tech"
  },
  "post_b": {
    "text": "We have launched a new tool."
  }
}
```

**Response**:
```json
{
  "comparison": {
    "winner": "post_a",
    "confidence": 0.95,
    "summary": {
      "post_a_wins": 12,
      "post_b_wins": 1,
      "ties": 2,
      "overall_advantage": "post_a"
    },
    "recommendations": [
      "Post A has 68% higher viral potential",
      "Post A benefits from emoji usage and hashtag strategy",
      "Post A shows significantly stronger engagement signals",
      "Consider using Post A for maximum reach and engagement"
    ]
  }
}
```

### Scenario 2: Close Competition (Medium Confidence)

**Request**:
```json
{
  "post_a": {
    "text": "Discover the future of productivity with our new platform"
  },
  "post_b": {
    "text": "Transform your workflow with our innovative platform"
  }
}
```

**Response**:
```json
{
  "comparison": {
    "winner": "post_b",
    "confidence": 0.65,
    "summary": {
      "post_a_wins": 6,
      "post_b_wins": 7,
      "ties": 2,
      "overall_advantage": "post_b"
    },
    "recommendations": [
      "Post B has 8% higher viral potential",
      "Both posts have strong clarity scores",
      "Post B's action-oriented language ('Transform') performs slightly better",
      "Consider A/B testing both variants to validate results"
    ]
  }
}
```

### Scenario 3: Inconclusive (Low Confidence)

**Request**:
```json
{
  "post_a": {
    "text": "Check out our new website"
  },
  "post_b": {
    "text": "Visit our updated website"
  }
}
```

**Response**:
```json
{
  "comparison": {
    "winner": "inconclusive",
    "confidence": 0.52,
    "summary": {
      "post_a_wins": 7,
      "post_b_wins": 6,
      "ties": 2,
      "overall_advantage": "inconclusive"
    },
    "recommendations": [
      "Posts are too similar for confident winner selection",
      "Both posts have similar engagement potential",
      "Consider adding more distinctive elements (emojis, hashtags, CTAs)",
      "Test both variants with real audience data"
    ]
  }
}
```

---

## 9. Testing Strategy

### Unit Tests

**Coverage**: 100% for core comparison logic

```elixir
# test/sparkline/analysis/comparison_engine_test.exs
defmodule Sparkline.Analysis.ComparisonEngineTest do
  use ExUnit.Case, async: true

  describe "compare_scalar_metrics/2" do
    test "returns correct difference and percentage" do
      result = ComparisonEngine.compare_scalar_metrics(0.75, 0.62)

      assert result.difference == 0.13
      assert result.difference_percent == 21.0
      assert result.advantage == "post_a"
    end
  end

  describe "determine_winner/2" do
    test "returns post_a when it has clear majority" do
      metrics = build_metrics_with_advantages(post_a: 10, post_b: 3, ties: 2)

      assert ComparisonEngine.determine_winner(metrics) == "post_a"
    end

    test "returns inconclusive when confidence is low" do
      metrics = build_metrics_with_advantages(post_a: 7, post_b: 6, ties: 2)

      assert ComparisonEngine.determine_winner(metrics, 0.8) == "inconclusive"
    end
  end
end
```

### Integration Tests

```elixir
# test/sparkline_web/controllers/api/v1/analysis_dual_controller_test.exs
defmodule SparklineWeb.Api.V1.AnalysisDualControllerTest do
  use SparklineWeb.ConnCase, async: true

  setup do
    user = insert(:user)
    token = generate_jwt_token(user)

    {:ok, user: user, token: token}
  end

  describe "POST /api/v1/analyze_jwt_dual" do
    test "returns comparison with winner", %{conn: conn, token: token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/analyze_jwt_dual", %{
          post_a: %{text: "Exciting news! 🚀 #innovation"},
          post_b: %{text: "We have an update."}
        })

      assert %{
        "comparison" => %{
          "winner" => winner,
          "confidence" => confidence,
          "recommendations" => recommendations
        }
      } = json_response(conn, 200)

      assert winner in ["post_a", "post_b", "tie", "inconclusive"]
      assert is_float(confidence)
      assert is_list(recommendations)
    end

    test "returns 401 without valid JWT", %{conn: conn} do
      conn = post(conn, "/api/v1/analyze_jwt_dual", %{
        post_a: %{text: "Test"},
        post_b: %{text: "Test"}
      })

      assert json_response(conn, 401)
    end
  end
end
```

### Contract Tests (Privacy)

```elixir
# test/sparkline/analysis/comparison_no_leakage_contract_test.exs
defmodule Sparkline.Analysis.ComparisonNoLeakageContractTest do
  use ExUnit.Case, async: true

  @private_keys [
    :raw_llm_outputs,
    :confidence_breakdown,
    :model_params,
    :processing_times,
    :error_recovery,
    :debug_info
  ]

  test "public response does not contain private keys" do
    response = DualAnalyzer.analyze_and_compare(
      %{text: "Post A"},
      %{text: "Post B"},
      user_id: "test_user"
    )

    # Check all levels of response
    all_keys = extract_all_keys(response)

    for private_key <- @private_keys do
      refute private_key in all_keys,
        "Private key #{inspect(private_key)} leaked to public response"
    end
  end

  defp extract_all_keys(map) when is_map(map) do
    Enum.flat_map(map, fn {key, value} ->
      [key | extract_all_keys(value)]
    end)
  end
  defp extract_all_keys(_), do: []
end
```

### Performance Tests

```elixir
# benchmarks/dual_analysis_benchmark.exs
Benchee.run(%{
  "sequential dual analysis" => fn ->
    DualAnalyzer.analyze_and_compare_sequential(
      %{text: "Post A with some content"},
      %{text: "Post B with other content"},
      user_id: "benchmark_user"
    )
  end,
  "parallel dual analysis" => fn ->
    DualAnalyzer.analyze_and_compare_parallel(
      %{text: "Post A with some content"},
      %{text: "Post B with other content"},
      user_id: "benchmark_user"
    )
  end
}, time: 10, memory_time: 2)
```

---

## 10. OpenAPI Schema

```yaml
/api/v1/analyze_jwt_dual:
  post:
    summary: Analyze and compare two posts
    description: |
      Analyzes two social media posts simultaneously and returns detailed
      comparative metrics optimized for A/B testing. Requires JWT authentication.
    tags:
      - Analysis
    security:
      - bearerAuth: []
    requestBody:
      required: true
      content:
        application/json:
          schema:
            type: object
            required:
              - post_a
              - post_b
            properties:
              post_a:
                type: object
                required:
                  - text
                properties:
                  text:
                    type: string
                    maxLength: 5000
                    description: Text content of first post
                  context:
                    type: string
                    maxLength: 1000
                    description: Optional context for analysis
              post_b:
                type: object
                required:
                  - text
                properties:
                  text:
                    type: string
                    maxLength: 5000
                    description: Text content of second post
                  context:
                    type: string
                    maxLength: 1000
                    description: Optional context for analysis
              options:
                type: object
                properties:
                  include_recommendations:
                    type: boolean
                    default: true
                    description: Include actionable recommendations
                  confidence_threshold:
                    type: number
                    format: float
                    minimum: 0.5
                    maximum: 1.0
                    default: 0.8
                    description: Minimum confidence for winner selection
    responses:
      '200':
        description: Successful comparison
        content:
          application/json:
            schema:
              type: object
              properties:
                post_a:
                  $ref: '#/components/schemas/PostAnalysis'
                post_b:
                  $ref: '#/components/schemas/PostAnalysis'
                comparison:
                  $ref: '#/components/schemas/Comparison'
                metadata:
                  $ref: '#/components/schemas/AnalysisMetadata'
      '400':
        description: Invalid request
      '401':
        description: Unauthorized
      '422':
        description: Analysis failed
      '429':
        description: Rate limit exceeded
```

---

## 11. Documentation and Examples

### User Documentation

**Location**: `docs/api/analyze_jwt_dual.md`

**Contents**:
- Endpoint overview
- Use case scenarios (A/B testing, content optimization)
- Request/response examples
- Error handling guide
- Best practices
- FAQ

### Code Examples

**cURL**:
```bash
curl -X POST https://sparkline.fly.dev/api/v1/analyze_jwt_dual \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "post_a": {
      "text": "🚀 Exciting news! Check out our new AI tool #innovation"
    },
    "post_b": {
      "text": "We have launched a new AI tool"
    },
    "options": {
      "include_recommendations": true
    }
  }'
```

**JavaScript/TypeScript**:
```typescript
const response = await fetch('https://sparkline.fly.dev/api/v1/analyze_jwt_dual', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    post_a: {
      text: "🚀 Exciting news! Check out our new AI tool #innovation"
    },
    post_b: {
      text: "We have launched a new AI tool"
    },
    options: {
      include_recommendations: true
    }
  })
});

const result = await response.json();
console.log('Winner:', result.comparison.winner);
console.log('Confidence:', result.comparison.confidence);
console.log('Recommendations:', result.comparison.recommendations);
```

**Python**:
```python
import requests

response = requests.post(
    'https://sparkline.fly.dev/api/v1/analyze_jwt_dual',
    headers={
        'Authorization': f'Bearer {jwt_token}',
        'Content-Type': 'application/json'
    },
    json={
        'post_a': {
            'text': '🚀 Exciting news! Check out our new AI tool #innovation'
        },
        'post_b': {
            'text': 'We have launched a new AI tool'
        },
        'options': {
            'include_recommendations': True
        }
    }
)

result = response.json()
print(f"Winner: {result['comparison']['winner']}")
print(f"Confidence: {result['comparison']['confidence']}")
print(f"Recommendations: {result['comparison']['recommendations']}")
```

---

## 12. Migration and Rollout Plan

### Phase 1: Development (Week 1-2)
- ✅ Implement core comparison engine
- ✅ Add API endpoint
- ✅ Write unit and integration tests
- ✅ Internal testing and validation

### Phase 2: Staging Deployment (Week 2)
- ✅ Deploy to staging environment
- ✅ Conduct load testing
- ✅ Verify all error scenarios
- ✅ Document any issues

### Phase 3: Beta Release (Week 3)
- ✅ Release to limited beta users
- ✅ Collect feedback
- ✅ Monitor performance metrics
- ✅ Iterate based on feedback

### Phase 4: General Availability (Week 4)
- ✅ Production deployment
- ✅ Update documentation
- ✅ Announce feature to all users
- ✅ Monitor adoption and usage

### Phase 5: Optimization (Week 5+)
- ✅ Migrate to parallel analysis
- ✅ Implement caching optimizations
- ✅ Add advanced features based on usage patterns

---

## 13. Monitoring and Observability

### Key Metrics to Track

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| **P50 Latency** | < 2s | > 3s |
| **P95 Latency** | < 4s | > 6s |
| **Success Rate** | > 99% | < 95% |
| **Error Rate** | < 1% | > 5% |
| **Cache Hit Rate** | > 30% | < 10% |
| **Credits Consumed** | 2 per request | N/A |

### Telemetry Events

```elixir
# Emit telemetry for dual analysis
:telemetry.execute(
  [:sparkline, :analysis, :dual, :complete],
  %{
    duration_ms: duration,
    winner: comparison.winner,
    confidence: comparison.confidence,
    credits_consumed: 2
  },
  %{
    user_id: user_id,
    post_a_length: String.length(post_a.text),
    post_b_length: String.length(post_b.text)
  }
)
```

### Logging

```elixir
Logger.info("Dual analysis completed",
  user_id: user_id,
  winner: comparison.winner,
  confidence: comparison.confidence,
  duration_ms: duration,
  post_a_wins: comparison.summary.post_a_wins,
  post_b_wins: comparison.summary.post_b_wins
)
```

---

## 14. Security Considerations

### Authentication
- ✅ JWT authentication (same as single-post endpoint)
- ✅ Token validation on every request
- ✅ Rate limiting per user

### Input Validation
- ✅ Max post length: 5000 characters
- ✅ Max context length: 1000 characters
- ✅ Sanitize inputs to prevent injection attacks
- ✅ Validate JSON schema

### Privacy
- ✅ No private metrics in public response
- ✅ Log private metrics only (not returned)
- ✅ User-specific cache keys
- ✅ No cross-user data leakage

### Rate Limiting
- ✅ 100 requests/minute per user
- ✅ 1000 requests/minute per workspace
- ✅ Global limit: 10,000 requests/minute

---

## 15. Future Enhancements

### v2 Features (Post-Launch)
- ✅ **Parallel Analysis** - Reduce latency by 50%
- ✅ **Bulk Comparison** - Compare 3+ posts simultaneously
- ✅ **Historical Tracking** - Save comparison history for users
- ✅ **Custom Metrics** - Allow users to define custom comparison metrics
- ✅ **Visual Diff** - Highlight specific text differences between posts
- ✅ **A/B Test Campaigns** - Integrate with campaign management

### v3 Features (Future)
- ✅ **ML-Based Predictions** - Predict actual performance based on historical data
- ✅ **Real-Time Streaming** - Stream comparison results as they're computed
- ✅ **Multi-Language Support** - Compare posts in different languages
- ✅ **Image Analysis** - Compare posts with images attached

---

## 16. Success Criteria

### Technical Success
- ✅ Endpoint returns valid comparison within 2s (P50)
- ✅ No private metrics leak to public response
- ✅ 100% test coverage for comparison logic
- ✅ OpenAPI schema complete and validated
- ✅ Zero security vulnerabilities

### Business Success
- ✅ 100+ active users within first month
- ✅ 1000+ comparisons performed within first month
- ✅ < 5% error rate
- ✅ Positive user feedback (> 4/5 rating)

### User Experience Success
- ✅ Clear winner determination (confidence > 0.8 in 70% of cases)
- ✅ Actionable recommendations provided
- ✅ Easy to integrate (< 10 minutes)
- ✅ Documentation complete and clear

---

## 17. Questions and Decisions

### Resolved Decisions

| Question | Decision | Rationale |
|----------|----------|-----------|
| Sequential vs Parallel? | Sequential for v1 | Simpler implementation, migrate to parallel later |
| Credit consumption? | Double credits (2×) | Simple, fair, predictable |
| Winner selection? | Simple majority + confidence | Easy to understand, extensible |
| Public vs private metrics? | Strict separation | Privacy and security |
| Caching strategy? | Cache individual analyses | Reuse if same post appears multiple times |

### Open Questions

| Question | Status | Owner |
|----------|--------|-------|
| Custom metric weights in UI? | To be discussed | Product Team |
| Historical comparison tracking? | Planned for v2 | Engineering |
| Integration with campaign management? | Future consideration | Product Team |

---

## 18. References

### Related Endpoints
- `POST /api/v1/analyze_jwt` - Single post analysis
- `GET /api/v1/analyses/:id` - Retrieve analysis by ID

### Related Documentation
- `docs/api/analyze_jwt.md` - Single post analysis docs
- `docs/architecture/analysis_engine.md` - Analysis engine architecture
- `docs/guides/a_b_testing.md` - A/B testing best practices

### Code References
- `lib/sparkline/analysis/analyzer.ex` - Single post analysis logic
- `lib/sparkline/analysis/response_formatter.ex` - Response formatting
- `lib/sparkline_web/controllers/api/v1/analysis_controller.ex` - Single post controller

---

**Document Status**: ✅ Complete
**Next Action**: Begin Phase 1 implementation (Core Comparison Engine)
**Estimated Completion**: 4 weeks from start
**Owner**: Engineering Team
**Last Updated**: 2026-01-23

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
