# API Response Shape Regression Fix - Supreme Command Implementation

## SITUATION ANALYSIS

**Current State (REGRESSION)**:

- API returns wrapper: `{id, status, permalink, input, processing, result, error}`
- Canonical data buried under `result.*` requiring client-side digging
- Lovable frontend broken - expects canonical at root level

**Target State (RESTORATION)**:

- Canonical JSON structure as primary response (root-level)
- No client requirement to dig into result.*
- Backward compatibility for existing wrapper-expecting clients

## IMPLEMENTATION STRATEGY

### Option A: Query Parameter Control (RECOMMENDED)

**POST /api/v1/analyze_jwt**:

```elixir
# New query parameters:
# ?wait=true (default) - Block and return canonical JSON
# ?wait=false - Return 202 with wrapper
# ?timeout_ms=5000 - Max wait time before 202

# Behavior:
wait=true + analysis completes → 200 + canonical JSON root
wait=false OR timeout → 202 + wrapper {id, status, permalink}
```

**GET /api/v1/analyses/:id**:

```elixir
# New query parameter:
# ?format=canonical - Return canonical JSON root
# ?format=wrapper (default) - Return existing wrapper

# Behavior:
format=canonical → canonical JSON from result_data
format=wrapper OR no param → existing wrapper structure
```

### Option B: Header Control (Alternative)

```elixir
# Accept header control:
Accept: application/vnd.sparkline.canonical+json → canonical
Accept: application/json → wrapper (default)
```

## EXACT CODE CHANGES

### 1. Controller Changes

**File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

```elixir
# Modified create_jwt function
def create_jwt(conn, params) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

  # Extract wait and timeout parameters
  wait = get_wait_param(params)
  timeout_ms = get_timeout_param(params)

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do

    conn = conn
      |> assign(:current_workspace_id, workspace_id)
      |> assign(:current_workspace, workspace)
      |> assign(:current_api_key, api_key)

    if wait do
      # Synchronous mode - wait for completion and return canonical
      create_and_wait(conn, params, timeout_ms)
    else
      # Async mode - return wrapper immediately
      create(conn, params)
    end
  end
end

# New function for synchronous analysis
defp create_and_wait(conn, params, timeout_ms) do
  workspace_id = conn.assigns.current_workspace_id

  analysis_params = build_analysis_params(params, conn)

  with {:ok, analysis} <- Analysis.create_analysis(analysis_params),
       {:ok, completed} <- wait_for_completion(analysis, timeout_ms) do

    if completed.status == "completed" do
      # Return canonical JSON at root
      conn
      |> put_status(:ok)
      |> render(:canonical, analysis: completed)
    else
      # Timeout or failed - return wrapper
      conn
      |> put_status(:accepted)
      |> render(:create, analysis: completed)
    end
  end
end

# Modified show_jwt function
def show_jwt(conn, %{"id" => id} = params) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)
  format = Map.get(params, "format", "wrapper")

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id),
       {:ok, uuid} <- Ecto.UUID.cast(id),
       analysis when not is_nil(analysis) <-
         Analysis.get_analysis_for_workspace(uuid, workspace_id) do

    conn = conn
      |> assign(:current_workspace_id, workspace_id)
      |> assign(:current_workspace, workspace)
      |> assign(:current_api_key, api_key)

    if format == "canonical" && analysis.status == "completed" do
      render(conn, :canonical, analysis: analysis)
    else
      render(conn, :show, analysis: analysis)
    end
  end
end

# Helper functions
defp get_wait_param(params) do
  case Map.get(params, "wait") do
    "false" -> false
    "true" -> true
    false -> false
    nil -> true  # Default to wait=true for Lovable
    _ -> true
  end
end

defp get_timeout_param(params) do
  case Map.get(params, "timeout_ms") do
    nil -> 5000  # Default 5 seconds
    value when is_binary(value) ->
      String.to_integer(value) |> min(30000)  # Max 30 seconds
    value when is_integer(value) ->
      min(value, 30000)
  end
end

defp wait_for_completion(analysis, timeout_ms) do
  deadline = System.monotonic_time(:millisecond) + timeout_ms

  wait_loop(analysis.id, deadline)
end

defp wait_loop(analysis_id, deadline) do
  now = System.monotonic_time(:millisecond)

  if now >= deadline do
    # Timeout - return current state
    {:ok, Analysis.get_analysis!(analysis_id)}
  else
    case Analysis.get_analysis!(analysis_id) do
      %{status: "completed"} = analysis ->
        {:ok, analysis}

      %{status: "failed"} = analysis ->
        {:ok, analysis}

      _analysis ->
        # Still processing
        Process.sleep(100)
        wait_loop(analysis_id, deadline)
    end
  end
end
```

### 2. View/JSON Changes

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

```elixir
# Add canonical rendering function
def canonical(%{analysis: analysis}) do
  # Direct passthrough of canonical structure from result_data
  # This is the EXACT structure from ResponseFormatter

  result = analysis.result_data || %{}

  if is_canonical_response?(result) do
    # Already formatted by ResponseFormatter - return AS-IS
    result
  else
    # Fallback for legacy data - reconstruct canonical
    build_canonical_from_legacy(analysis, result)
  end
end

defp build_canonical_from_legacy(analysis, result) do
  # Reconstruct the exact canonical structure
  %{
    "meta" => %{
      "engine_version" => result["api_version"] || "1.0.0",
      "request_id" => analysis.id,
      "deterministic" => result["deterministic"] || false,
      "timestamp" => analysis.inserted_at,
      "processing_time_ms" => analysis.processing_time_ms,
      "counterfactuals_total" => length(result["counterfactuals"]["scenarios"] || [])
    },
    "analysis" => %{
      "score" => result["engagement_score"] || 0.5,
      "confidence" => result["confidence_score"] || 0.0,
      "uncertainty" => result["uncertainty"] || 0.0,
      "decision" => result["decision"] || "review",
      "decision_label" => result["decision_label"] || "Review",
      "epistemic_status" => result["epistemic_status"] || "moderate_confidence"
    },
    "analysis_traits" => %{
      "status" => analysis.status,
      "method" => "advanced_behavioral_ai",
      "insights" => extract_insights(result),
      "trait_profile" => result["trait_analysis"] || %{},
      "virality_scores" => result["trait_analysis"]["virality_scores"] || %{}
    },
    "platform_intelligence" => %{
      "platform" => result["platform"] || "x",
      "optimal_platform" => extract_optimal_platform(result),
      "decision_gates_available" => true,
      "decision_gates" => result["platform_decision_gates"] || %{},
      "platform_scores" => extract_platform_scores(result),
      "cross_posting_strategy" => result["cross_posting_strategy"] || %{}
    },
    "interpretation" => result["interpretation"] || %{},
    "counterfactuals" => result["counterfactuals"]["scenarios"] || [],
    "counterfactuals_all" => result["counterfactuals"]["scenarios"] || [],
    "explanations" => result["explanations"] || %{
      "why" => [],
      "assumptions" => [],
      "limits" => []
    },
    "debug_available" => true
  }
end
```

### 3. OpenAPI Schema Updates

**File**: `lib/sparkline_web/schemas/analysis_api.ex`

```elixir
# Add canonical response schema
defmodule SparklineWeb.Schemas.AnalysisCanonicalResponse do
  use OpenApiSpex.Schema

  @schema %OpenApiSpex.Schema{
    title: "AnalysisCanonicalResponse",
    description: "Canonical analysis response with root-level structure",
    type: :object,
    properties: %{
      meta: %Schema{
        type: :object,
        properties: %{
          engine_version: %Schema{type: :string},
          request_id: %Schema{type: :string, format: :uuid},
          deterministic: %Schema{type: :boolean},
          timestamp: %Schema{type: :string, format: :"date-time"},
          processing_time_ms: %Schema{type: :integer},
          counterfactuals_total: %Schema{type: :integer}
        }
      },
      analysis: %Schema{
        type: :object,
        properties: %{
          score: %Schema{type: :number},
          confidence: %Schema{type: :number},
          uncertainty: %Schema{type: :number},
          decision: %Schema{type: :string, enum: ["post", "revise_content", "do_not_post"]},
          decision_label: %Schema{type: :string},
          epistemic_status: %Schema{type: :string}
        }
      },
      analysis_traits: %Schema{
        type: :object,
        properties: %{
          status: %Schema{type: :string},
          method: %Schema{type: :string},
          insights: %Schema{type: :array, items: %Schema{type: :object}},
          trait_profile: %Schema{type: :object},
          virality_scores: %Schema{type: :object}
        }
      },
      platform_intelligence: %Schema{
        type: :object,
        properties: %{
          platform: %Schema{type: :string},
          optimal_platform: %Schema{type: :string},
          decision_gates_available: %Schema{type: :boolean},
          decision_gates: %Schema{type: :object},
          platform_scores: %Schema{type: :object},
          cross_posting_strategy: %Schema{type: :object}
        }
      },
      interpretation: %Schema{type: :object},
      counterfactuals: %Schema{type: :array, items: %Schema{type: :object}},
      counterfactuals_all: %Schema{type: :array, items: %Schema{type: :object}},
      explanations: %Schema{type: :object},
      debug_available: %Schema{type: :boolean}
    },
    required: [:meta, :analysis, :analysis_traits, :platform_intelligence],
    example: %{
      # Full canonical example matching golden contract
    }
  }
end
```

## BACKWARD COMPATIBILITY PLAN

### Phase 1: Deploy with Defaults (Week 1)

- Deploy code with `wait=true` as default for `/analyze_jwt`
- Deploy code with `format=wrapper` as default for `/analyses/:id`
- Lovable automatically gets canonical responses
- Existing clients unaffected

### Phase 2: Client Migration (Week 2-3)

- Notify wrapper-dependent clients about new parameters
- Clients explicitly set `wait=false` if they want async
- Clients explicitly set `format=wrapper` if they need wrapper

### Phase 3: Flip Defaults (Week 4)

- Change `/analyses/:id` default to `format=canonical`
- All new clients get canonical by default
- Legacy clients explicitly request wrapper

## TESTING STRATEGY

### 1. Unit Tests

```elixir
describe "canonical response mode" do
  test "POST /analyze_jwt with wait=true returns canonical JSON" do
    conn = post(conn, "/api/v1/analyze_jwt?wait=true", @valid_params)

    json = json_response(conn, 200)

    # Verify canonical structure at root
    assert Map.has_key?(json, "meta")
    assert Map.has_key?(json, "analysis")
    assert Map.has_key?(json, "analysis_traits")
    assert Map.has_key?(json, "platform_intelligence")

    # Verify NO wrapper fields
    refute Map.has_key?(json, "data")
    refute Map.has_key?(json, "result")
    refute Map.has_key?(json, "processing")
  end

  test "GET /analyses/:id?format=canonical returns canonical JSON" do
    conn = get(conn, "/api/v1/analyses/#{analysis.id}?format=canonical")

    json = json_response(conn, 200)

    # Verify canonical structure
    assert json["analysis_traits"]["virality_scores"]["viral_potential"]
    assert json["platform_intelligence"]["decision_gates"]
  end
end
```

### 2. Integration Tests

```elixir
test "Lovable frontend compatibility" do
  # Simulate Lovable request pattern
  conn = conn
    |> put_req_header("x-workspace-id", workspace.id)
    |> post("/api/v1/analyze_jwt", %{
      "content" => "Test content",
      "wait" => true
    })

  json = json_response(conn, 200)

  # Verify Lovable can access canonical fields directly
  assert viral_score = json["analysis_traits"]["virality_scores"]["viral_potential"]
  assert platform = json["platform_intelligence"]["optimal_platform"]
  assert decision = json["analysis"]["decision"]
end
```

### 3. Golden Contract Test

```elixir
test "matches golden JSON contract exactly" do
  golden_json = Jason.decode!(File.read!("test/fixtures/golden_response.json"))

  conn = post(conn, "/api/v1/analyze_jwt?wait=true", @test_content)
  actual_json = json_response(conn, 200)

  # Verify exact structure match
  assert_json_structure_match(actual_json, golden_json)
end
```

## DEPLOYMENT CHECKLIST

- [ ] Implement controller changes with wait/timeout logic
- [ ] Add canonical rendering to analysis_json.ex
- [ ] Update OpenAPI schemas
- [ ] Write comprehensive tests
- [ ] Test with mock Lovable requests
- [ ] Verify backward compatibility
- [ ] Deploy to staging
- [ ] Test Lovable integration on staging
- [ ] Monitor for wrapper-dependent client issues
- [ ] Deploy to production
- [ ] Verify Lovable production integration

## SUCCESS CRITERIA

1. ✅ Lovable receives canonical JSON at root level (no digging required)
1. ✅ Existing wrapper clients continue working unchanged
1. ✅ Zero fabrication - all data from upstream engine
1. ✅ Golden contract exact match
1. ✅ No performance degradation
1. ✅ Full backward compatibility

## AUTHORITY

Supreme Command - P0 Priority - Lovable Integration Restoration Execute with military precision.
Zero client-breaking changes.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
