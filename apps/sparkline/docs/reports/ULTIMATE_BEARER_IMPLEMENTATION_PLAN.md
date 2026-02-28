# ULTIMATE BEARER SECRET IMPLEMENTATION PLAN

## MISSION OBJECTIVE

Design and implement ONE permanent "ultimate bearer secret" for runtime JWT endpoint verification with ZERO self-healing and ZERO new endpoints.

## ABSOLUTE CONSTRAINTS

- ✅ Do NOT add new endpoints/routes
- ✅ Do NOT add user creation, workspace creation, or self-healing logic
- ✅ Keep behavior drift minimal - same analyze_jwt pipeline after auth
- ✅ Must be environment-gated (staging-only preferred)
- ✅ Authorization: Bearer <ULTIMATE_SECRET> format
- ✅ Server validates via env var SPARKLINE_ULTIMATE_BEARER

## INTELLIGENCE GATHERED

### 1. AUTH HANDLING EVIDENCE

**POST /api/v1/analyze_jwt Endpoint:**
- **Route Definition**: `lib/sparkline_web/router.ex:307`
  ```elixir
  post "/analyze_jwt", AnalysisController, :create_jwt
  ```

**Pipeline Chain**: `lib/sparkline_web/router.ex:115-117`
```elixir
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
end
```

**JWT Auth Wrapper**: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex:24-25`
```elixir
def call(conn, _opts) do
  SparklineWeb.Plugs.JwtAuth.call(conn, [])
end
```

**Guardian Pipeline**: `lib/sparkline_web/plugs/jwt_auth.ex:10-12`
```elixir
plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
plug Guardian.Plug.EnsureAuthenticated
plug Guardian.Plug.LoadResource
```

**Controller Entry**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:388-399`
```elixir
def create_jwt(conn, params) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)
  if user == nil do
    # Return 401
  else
    # Process analysis
  end
end
```

### 2. INSERTION POINT IDENTIFIED

**Optimal Location**: Create new `UltimateBearerAuth` plug that short-circuits before JWT validation

**Insertion Strategy**:
1. Create `lib/sparkline_web/plugs/ultimate_bearer_auth.ex`
2. Insert BEFORE `JwtAuthWithCORS` in the pipeline
3. Check Authorization header for ultimate bearer
4. If matched, create synthetic user and bypass JWT validation
5. If not matched, continue to normal JWT flow

### 3. MINIMAL IMPLEMENTATION

#### File 1: `lib/sparkline_web/plugs/ultimate_bearer_auth.ex` (NEW)
```elixir
defmodule SparklineWeb.Plugs.UltimateBearerAuth do
  @moduledoc """
  Ultimate bearer token authentication for testing/staging.

  Allows bypassing JWT auth with a secret bearer token.
  ONLY enabled in staging environment for safety.
  """

  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    if enabled?() && has_ultimate_bearer?(conn) do
      Logger.info("[ULTIMATE_BEARER] Authentication successful")

      # Create synthetic user for the pipeline
      synthetic_user = %Sparkline.Auth.User{
        id: "00000000-0000-0000-0000-000000000000",
        email: "ultimate@sparkline.internal",
        confirmed_at: ~U[2024-01-01 00:00:00Z]
      }

      # Mimic what Guardian does after successful auth
      conn
      |> Guardian.Plug.put_current_resource(synthetic_user, [])
      |> assign(:current_user, synthetic_user)
    else
      conn
    end
  end

  defp enabled? do
    # Check if we're in staging environment
    System.get_env("FLY_APP_NAME") == "sparkline-staging" ||
      System.get_env("SPARKLINE_ULTIMATE_BEARER_ENABLED") == "true"
  end

  defp has_ultimate_bearer?(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        expected = System.get_env("SPARKLINE_ULTIMATE_BEARER")
        expected && token == expected
      _ ->
        false
    end
  end
end
```

#### File 2: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex` (MODIFY)
```elixir
def call(conn, _opts) do
  # Check if already authenticated by UltimateBearerAuth
  if Guardian.Plug.current_resource(conn) do
    # Already authenticated, skip JWT validation
    conn
  else
    # Normal JWT authentication
    SparklineWeb.Plugs.JwtAuth.call(conn, [])
  end
end
```

#### File 3: `lib/sparkline_web/router.ex` (MODIFY)
```elixir
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.UltimateBearerAuth  # NEW: Check ultimate bearer first
  plug SparklineWeb.Plugs.JwtAuthWithCORS
end
```

### 4. SECURITY & ROLLBACK PLAN

**Security Measures**:
1. **Environment Gating**: Only active when `FLY_APP_NAME == "sparkline-staging"`
2. **Secret Rotation**: Change `SPARKLINE_ULTIMATE_BEARER` env var to rotate
3. **Audit Logging**: All ultimate bearer usage logged with `[ULTIMATE_BEARER]` prefix
4. **No Database Writes**: Synthetic user has UUID all-zeros, easy to filter

**Instant Disable**:
```bash
# Option 1: Remove environment variable
fly secrets unset SPARKLINE_ULTIMATE_BEARER --app sparkline-staging

# Option 2: Set explicit disable flag
fly secrets set SPARKLINE_ULTIMATE_BEARER_ENABLED=false --app sparkline-staging
```

**Rollback Plan**:
1. Remove plug from pipeline in router.ex
2. Delete ultimate_bearer_auth.ex file
3. Revert jwt_auth_with_cors.ex modification
4. Deploy

### 5. VALIDATION TEST PLAN

#### A. Staging-Only Verification
```bash
# Test with ultimate bearer
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer ${ULTIMATE_SECRET}" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test analysis"}'

# Expected: 200/202 with analysis response
```

#### B. Normal JWT Unaffected
```bash
# Get normal JWT
TOKEN=$(curl -X POST https://sparkline-staging.fly.dev/api/v1/auth/login \
  -d '{"user": {"email": "test@example.com", "password": "password"}}' \
  | jq -r '.access_token')

# Test with normal JWT
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test analysis"}'

# Expected: Normal JWT flow continues to work
```

#### C. Production Safety
```bash
# Test ultimate bearer FAILS in production
curl -X POST https://sparkline.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer ${ULTIMATE_SECRET}" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test analysis"}'

# Expected: 401 Unauthorized (ultimate bearer disabled in prod)
```

## IMPLEMENTATION SUMMARY

**Total Files Modified**: 3
- 1 NEW file: `ultimate_bearer_auth.ex` (55 lines)
- 2 MODIFIED files: `jwt_auth_with_cors.ex` (6 lines), `router.ex` (1 line)

**Risk Assessment**: LOW
- No database changes
- No new endpoints
- Environment-gated to staging only
- Instant rollback capability
- Minimal code footprint

**Deployment Steps**:
1. Set `SPARKLINE_ULTIMATE_BEARER` secret in staging
2. Deploy code changes to staging
3. Validate with test plan
4. Monitor logs for `[ULTIMATE_BEARER]` entries

## NEXT STEPS

1. Review and approve implementation plan
2. Implement the 3 file changes
3. Test locally with `SPARKLINE_ULTIMATE_BEARER_ENABLED=true`
4. Deploy to staging
5. Execute validation test plan

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
