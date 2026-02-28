# LOVABLE → STAGING API INTEGRATION SPECIFICATION

**Generated**: 2026-01-19
**Endpoint**: POST /api/v1/analyze_jwt
**Staging URL**: https://api.viral.expert
**Status**: EVIDENCE-BASED AUDIT COMPLETE

---

## PHASE 1: ENDPOINT INVESTIGATION

### Exact Staging Configuration
- **Base URL**: `https://api.viral.expert`
- **Full Endpoint**: `https://api.viral.expert/api/v1/analyze_jwt`
- **HTTP Method**: POST
- **Content-Type**: `application/json`
- **API Version**: v1 (frozen contract as per router.ex line 278)

**Evidence**:
- `fly.staging.toml:39`: `PHX_HOST = 'api.viral.expert'`
- `lib/sparkline_web/router.ex:330`: Route definition for analyze_jwt
- `lib/sparkline_web/router.ex:318-332`: JWT auth pipeline configuration

---

## PHASE 2: AUTHENTICATION ANALYSIS

### JWT Authentication Requirements

**Authentication Header**: `Authorization: Bearer <JWT_TOKEN>`

**JWT Verification Code Location**:
```elixir
# lib/sparkline_web/plugs/jwt_auth.ex:5-13
use Guardian.Plug.Pipeline,
  otp_app: :sparkline,
  error_handler: SparklineWeb.AuthErrorHandler,
  module: Sparkline.Auth.Guardian

plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
plug Guardian.Plug.EnsureAuthenticated
plug Guardian.Plug.LoadResource
```

**Guardian Resource Resolution**:
```elixir
# lib/sparkline/auth/guardian.ex:25-31
def resource_from_claims(%{"sub" => id}) do
  case Auth.get_user(id) do
    nil -> {:error, :resource_not_found}
    user -> {:ok, user}
  end
end
```

### Workspace Header Requirements

**Header Name**: `X-Workspace-ID`
**Required**: NO (Optional - defaults to user's first workspace if omitted)
**Format**: UUID v4

**Evidence**:
```elixir
# lib/sparkline_web/controllers/api/v1/analysis_controller.ex:602-614
defp get_workspace_id_from_header(conn, user) do
  case get_req_header(conn, "x-workspace-id") do
    [workspace_id | _] when workspace_id != "" ->
      case Ecto.UUID.cast(workspace_id) do
        {:ok, uuid} -> {:ok, uuid}
        :error -> {:error, :bad_request, "Invalid workspace ID format"}
      end
    _ ->
      # No header provided - try to get user's default workspace
      get_default_workspace_id(user)
  end
end
```

### Required Headers Summary
1. `Authorization: Bearer <JWT_TOKEN>` (REQUIRED)
2. `Content-Type: application/json` (REQUIRED)
3. `X-Workspace-ID: <UUID>` (OPTIONAL - defaults to user's first workspace)

---

## PHASE 3: REQUEST SCHEMA AUDIT

### Text-Only Request Body

**OpenAPI Schema** (`lib/sparkline_web/schemas/analysis_api.ex:30-98`):
```elixir
defmodule AnalysisCreateRequest do
  OpenApiSpex.schema(%{
    title: "AnalysisCreateRequest",
    type: :object,
    required: [],  # No required fields
    properties: %{
      content: %Schema{
        type: :string,
        minLength: 1,
        maxLength: 10_000,
        example: "🚀 Just launched our new AI platform!"
      },
      platform: %Schema{
        type: :string,
        enum: ["x", "linkedin", "instagram", "tiktok", "facebook"],
        default: "x"
      },
      metadata: %Schema{type: :object},
      title: %Schema{type: :string, maxLength: 200},
      external_id: %Schema{type: :string, maxLength: 100}
    }
  })
end
```

### Combined Text+Image Request Body

**Additional Fields for Vision**:
```elixir
image_url: %Schema{
  type: :string,
  format: :uri,
  example: "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"
},
caption: %Schema{
  type: :string,
  maxLength: 1000,
  example: "Our team celebrating the launch!"
}
```

### Query Parameters (Synchronous Mode)

**Controller Implementation** (`analysis_controller.ex:889-909`):
```elixir
# Query Parameters:
# - wait: true (default) | false - Block for completion or return async
# - timeout_ms: milliseconds (default 5000, max 30000) - Max wait time

defp get_wait_param(params) do
  case Map.get(params, "wait") do
    "false" -> false
    nil -> true  # Default to wait=true for Lovable compatibility
    _ -> true
  end
end

defp get_timeout_param(params) do
  case Map.get(params, "timeout_ms") do
    nil -> 5000  # Default 5 seconds
    value when is_binary(value) ->
      String.to_integer(value) |> min(30000)  # Max 30 seconds
  end
end
```

### Validation Rules

**Input Type Detection** (`analysis_controller.ex:827-835`):
```elixir
defp get_input_type(params) do
  cond do
    params["image_url"] && params["content"] -> "combined"
    params["image_url"] -> "image"
    params["image"] -> "image"
    params["url"] -> "url"
    true -> "text"
  end
end
```

---

## PHASE 4: RESPONSE SCHEMA MAPPING

### Canonical Response Structure (200 OK - Completed)

**Real Response Structure** (from OpenAPI schema):
```json
{
  "id": "550e8400-e29b-41d4-a716-446655440000",
  "permalink": "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000",
  "status": "completed",
  "mode": "core",
  "platform": "x",
  "input": {
    "type": "text",
    "content": "Truncated content...",
    "character_count": 85,
    "word_count": 12
  },
  "result": {
    "summary": "High engagement potential detected",
    "confidence_score": 0.85,
    "viral_potential": 0.72,
    "platform_intelligence": {
      "platform": "x",
      "optimal_platform": "linkedin",
      "decision_gates_available": true,
      "platform_gates_mode": "decision_gates",
      "decision_gates": {
        "x": {
          "probability": 0.85,
          "score": 8.5,
          "gate_type": "engagement",
          "passed": true,
          "reasons": ["Strong hook", "Trending topic"]
        }
      }
    },
    "epistemic": {
      "confidence": 0.82,
      "uncertainty": 0.18,
      "signal_strength": "strong",
      "evidence_count": 12,
      "recommendation": "Post with confidence"
    }
  },
  "processing": {
    "processing_time_ms": 2341
  },
  "created_at": "2025-01-01T12:00:00Z",
  "updated_at": "2025-01-01T12:00:02Z"
}
```

### Accepted Response (202 - Processing)

```json
{
  "id": "550e8400-e29b-41d4-a716-446655440000",
  "permalink": "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000",
  "status": "pending",
  "input": {
    "type": "text",
    "content": "Truncated content...",
    "character_count": 85,
    "word_count": 12
  },
  "created_at": "2025-01-01T12:00:00Z"
}
```

### Key Response Fields

**Analysis Status Values**:
- `pending` - Initial state
- `processing` - Currently being analyzed
- `completed` - Analysis complete
- `failed` - Analysis failed
- `cancelled` - Analysis cancelled

**Extensions Fields** (when available):
- `extensions.decision_layer` - Platform-specific decision gates
- `extensions.vision_analysis` - Vision processing results (image inputs)
- `extensions.trait_analysis` - Psychological trait analysis

---

## PHASE 5: ERROR MODE DOCUMENTATION

### 401 Unauthorized Error

**Trigger**: Invalid/expired JWT or missing authentication
**Response**:
```json
{
  "error": {
    "code": "unauthorized",
    "message": "Authentication required"
  }
}
```

**Evidence**: `lib/sparkline_web/auth_error_handler.ex:25`

### 403 Forbidden Error

**Trigger**: User not member of specified workspace
**Response**:
```json
{
  "error": {
    "code": "forbidden",
    "message": "User is not a member of this workspace"
  }
}
```

**Evidence**: `analysis_controller.ex:633-636`

### 400 Bad Request Error

**Trigger**: Invalid workspace ID format
**Response**:
```json
{
  "error": {
    "code": "bad_request",
    "message": "Invalid workspace ID format"
  }
}
```

**Evidence**: `analysis_controller.ex:607`

### 422 Validation Error

**Note**: The current implementation doesn't explicitly return 422 for validation errors. Invalid input typically results in 400 or processing failures.

---

## PHASE 6: INTEGRATION SPECIFICATION

### Working cURL Commands

#### 1. Text-Only Analysis (Synchronous Mode)
```bash
# Get JWT token first
TOKEN_RESPONSE=$(curl -s https://api.viral.expert/api/v1/staging/mint_token)
JWT_TOKEN=$(echo $TOKEN_RESPONSE | jq -r '.jwt_token')
WORKSPACE_ID=$(echo $TOKEN_RESPONSE | jq -r '.user.workspace_id')

# Make analysis request (default wait=true, 5s timeout)
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -d '{
    "content": "🚀 Just launched our new AI platform! This changes everything for content creators.",
    "platform": "x",
    "metadata": {
      "campaign": "Q1-2025-Launch"
    }
  }'
```

#### 2. Combined Text+Image Analysis (Async Mode)
```bash
curl -X POST "https://api.viral.expert/api/v1/analyze_jwt?wait=false" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -d '{
    "content": "Check out our team celebration!",
    "image_url": "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
    "caption": "Product launch party",
    "platform": "instagram"
  }'
```

#### 3. Polling for Async Results
```bash
# Use the ID from the 202 response
ANALYSIS_ID="550e8400-e29b-41d4-a716-446655440000"

curl -X GET "https://api.viral.expert/api/v1/analyses/$ANALYSIS_ID" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "X-Workspace-ID: $WORKSPACE_ID"
```

#### 4. Authentication Error Example
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test"}'

# Returns 401:
# {"error": {"code": "unauthorized", "message": "Authentication required"}}
```

---

## PHASE 7: VERIFICATION PROTOCOL

### Frontend Integration Test Procedure

1. **JWT Token Acquisition**:
   - For staging testing: Call GET `/api/v1/staging/mint_token`
   - For production: Use standard login flow to get JWT

2. **Request Construction**:
   ```javascript
   const response = await fetch('https://api.viral.expert/api/v1/analyze_jwt', {
     method: 'POST',
     headers: {
       'Authorization': `Bearer ${jwtToken}`,
       'Content-Type': 'application/json',
       'X-Workspace-ID': workspaceId  // Optional
     },
     body: JSON.stringify({
       content: "Your content here",
       platform: "x"  // or linkedin, instagram, etc.
     })
   });
   ```

3. **Response Handling**:
   ```javascript
   if (response.status === 200) {
     // Synchronous - analysis complete
     const result = await response.json();
     // Process result.result.platform_intelligence
   } else if (response.status === 202) {
     // Async - poll for completion
     const initial = await response.json();
     // Poll GET /api/v1/analyses/{id} until status === "completed"
   }
   ```

### Browser Network Tab Verification

**Request Headers to Verify**:
- Authorization header present with "Bearer " prefix
- Content-Type is "application/json"
- X-Workspace-ID (if provided) is valid UUID

**Response Headers to Check**:
- Content-Type: application/json
- X-Request-ID for tracing (if issues occur)

### Response Validation Checklist

- [ ] Response has top-level `id` field (UUID format)
- [ ] Response has `status` field (pending/processing/completed/failed)
- [ ] Response has `permalink` field (API path)
- [ ] If completed, `result` object present
- [ ] If completed, `result.platform_intelligence` present
- [ ] If image provided, `result.vision_analysis` may be present
- [ ] Processing time tracked in `processing.processing_time_ms`

### Workspace Header Verification

1. **With X-Workspace-ID**: Specific workspace used
2. **Without X-Workspace-ID**: User's first/default workspace used
3. **Invalid workspace**: 403 Forbidden error
4. **Non-UUID format**: 400 Bad Request error

---

## CRITICAL NOTES FOR IMPLEMENTATION

1. **JWT Token Lifetime**: Staging test tokens expire after 1 hour (3600 seconds)

2. **Default Behavior**:
   - Without `wait` param: Defaults to `wait=true` (synchronous, up to 5s)
   - Without `X-Workspace-ID`: Uses user's first workspace

3. **Platform Canonicalization** (`analysis_controller.ex:863-880`):
   - "twitter" → "x"
   - "ig" → "instagram"
   - "fb" → "facebook"
   - "threads" → "facebook"

4. **Analysis Mode**: Always "core" for public API (line 819)

5. **Rate Limiting**: Configured but limits not specified in code

6. **CORS**: Handled by `JwtAuthWithCORS` plug, OPTIONS requests bypass auth

---

## STAGING ENVIRONMENT LIMITATIONS

**Important**: The staging mint_token endpoint creates temporary test users that don't persist in the database. This is why direct JWT authentication may fail with "Authentication required" - the Guardian resource_from_claims cannot find the user in the database.

**Workaround for Testing**: The staging environment has a test API key mode that bypasses JWT validation when `STAGING_TEST_AUTH=true` is set, but this is for the `/api/v1/analyze` endpoint, not the JWT-specific endpoint.

**Recommendation**: For Lovable integration testing, you'll need to either:
1. Create real test users via the `/api/v1/auth/register` endpoint first
2. Use existing production-like test accounts with valid JWTs
3. Request staging environment configuration changes to support synthetic JWT testing

---

**END OF SPECIFICATION**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
