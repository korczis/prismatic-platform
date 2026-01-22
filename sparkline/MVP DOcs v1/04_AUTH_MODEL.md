# Sparkline Authentication Model

## Overview

Sparkline uses a dual authentication system with JWT tokens for user authentication and API keys for service authentication. Both systems are workspace-aware for multi-tenancy isolation.

## JWT Authentication

### Token Generation

**Location**: `lib/sparkline/auth/token_manager.ex`

JWT tokens are signed using HS256 algorithm with a secret key from environment configuration.

```elixir
# Token structure
%{
  "sub" => user_id,
  "email" => user.email,
  "workspace_id" => workspace_id,
  "iat" => issued_at,
  "exp" => expires_at,
  "type" => "access" | "refresh"
}
```

### Token Lifecycle

1. **Access Token**: 24 hours validity
2. **Refresh Token**: 30 days validity
3. **Rotation**: New refresh token issued on each refresh

### JWT Authentication Pipeline

**Location**: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex`

```elixir
# Router configuration (lines 127-135 in router.ex)
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
end

pipeline :jwt_auth_with_workspace do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
  plug SparklineWeb.Plugs.LoadWorkspaceWithCORS
end
```

### CORS Handling

The JWT auth plug automatically handles CORS preflight requests:

```elixir
# Lines 17-21 in jwt_auth_with_cors.ex
def call(%Plug.Conn{method: "OPTIONS"} = conn, _opts) do
  # Skip authentication for OPTIONS preflight requests
  conn
end
```

## API Key Authentication

### Key Format

**Location**: `lib/sparkline_web/plugs/api_auth.ex`

API keys follow the format: `sk_{environment}_{random_string}`

Examples:
- Production: `***REMOVED***`
- Test: `sk_test_xyz789ghi012...`

### Key Extraction

Multiple header formats supported (lines 126-177 in api_auth.ex):

```elixir
# Authorization header with Bearer
["Bearer " <> token] when String.starts_with?(token, "sk_") ->
  {:ok, token}

# Authorization header with ApiKey
["ApiKey " <> api_key] ->
  {:ok, String.trim(api_key)}

# X-API-Key header
get_req_header(conn, "x-api-key")

# Query parameter (less secure, discouraged)
conn.params["api_key"]
```

### Development Bypass

**Location**: Lines 15-29 in api_auth.ex

In development only with `SPARKLINE_DEV_BYPASS_AUTH=true`:

```elixir
# Automatic mock API key assignment
conn
|> assign(:current_api_key, %{
  id: "00000000-0000-0000-0000-000000000000",
  workspace_id: "00000000-0000-0000-0000-000000000000",
  name: "Development Bypass Key",
  permissions: ["*"]
})
|> put_resp_header("x-dev-bypass", "true")
```

## Workspace Isolation

### Workspace Loading

**Location**: `lib/sparkline_web/plugs/load_workspace_with_cors.ex`

Every authenticated request loads the associated workspace:

```elixir
# Lines 196-201 in api_auth.ex
defp load_workspace(workspace_id) do
  case Sparkline.Repo.get(Sparkline.Workspace.Workspace, workspace_id) do
    nil -> {:error, :workspace_not_found}
    workspace -> {:ok, workspace}
  end
end
```

### Workspace Context

Workspace is added to connection assigns:
- `conn.assigns.current_workspace_id` - Workspace UUID
- `conn.assigns.current_workspace` - Full workspace struct

### Data Isolation

All queries are scoped to workspace:

```elixir
# Example from analysis controller
def index(conn, _params) do
  workspace_id = conn.assigns.current_workspace_id

  analyses = Analysis
    |> where(workspace_id: ^workspace_id)
    |> Repo.all()

  json(conn, analyses)
end
```

## Rate Limiting

**Location**: `lib/sparkline_web/plugs/rate_limiter_plug.ex`

### Per Authentication Type

```elixir
# API Key rate limiting (lines 181-188 in api_auth.ex)
defp check_rate_limit(key_data) do
  case Auth.check_rate_limit(key_data.id) do
    :ok -> :ok
    {:ok, :allowed} -> :ok
    {:error, :rate_limited, retry_after} ->
      {:error, :rate_limit_exceeded}
  end
end
```

### Limits

- **API Keys**: 1000 requests/hour per key
- **JWT Users**: 100 requests/minute per user
- **Unauthenticated**: 20 requests/minute per IP

## Error Handling

### Authentication Errors

**Location**: Lines 44-122 in api_auth.ex

```json
// Missing API key (lines 47-54)
{
  "error": {
    "code": "missing_api_key",
    "message": "Missing API key. Include 'Authorization: Bearer sk_YOUR_KEY' or 'Authorization: ApiKey sk_YOUR_KEY' or 'X-API-Key: sk_YOUR_KEY' header"
  }
}

// Invalid API key (lines 57-65)
{
  "error": {
    "code": "invalid_api_key",
    "message": "Invalid API key"
  }
}

// Expired API key (lines 68-76)
{
  "error": {
    "code": "expired_api_key",
    "message": "API key has expired"
  }
}

// Revoked API key (lines 78-87)
{
  "error": {
    "code": "revoked_api_key",
    "message": "API key has been revoked"
  }
}

// Rate limit exceeded (lines 89-99)
{
  "error": {
    "code": "rate_limit_exceeded",
    "message": "Rate limit exceeded. Please try again later"
  }
}
```

### JWT Errors

```json
// Expired token
{
  "error": {
    "code": "token_expired",
    "message": "Access token has expired. Please refresh your token."
  }
}

// Invalid signature
{
  "error": {
    "code": "invalid_token",
    "message": "Invalid token signature"
  }
}

// Missing token
{
  "error": {
    "code": "unauthorized",
    "message": "Authentication required"
  }
}
```

## Session Management

### Browser Sessions

**Location**: Lines 92-110 in router.ex

```elixir
# Session-based authentication for web interface
defp fetch_current_user(conn, _opts) do
  if user_token = get_session(conn, :user_token) do
    user = Sparkline.Auth.get_user_by_session_token(user_token)
    assign(conn, :current_user, user)
  else
    assign(conn, :current_user, nil)
  end
end

defp ensure_authenticated(conn, _opts) do
  if conn.assigns[:current_user] do
    conn
  else
    conn
    |> put_flash(:error, "You must be logged in to access this page")
    |> redirect(to: "/auth/log-in")
    |> halt()
  end
end
```

## API Key Management

### Key Generation

**Location**: `lib/sparkline_web/controllers/api/v1/sparkline_api_key_controller.ex`

```elixir
# POST /api/v1/sparkline_api_key
# Simplified provisioning for Lovable integration
def provision(conn, params) do
  workspace_id = conn.assigns.current_workspace_id

  {:ok, api_key} = Auth.create_api_key(%{
    workspace_id: workspace_id,
    name: params["name"],
    permissions: params["permissions"] || ["analyze"]
  })

  json(conn, %{
    api_key: api_key.key,
    name: api_key.name,
    created_at: api_key.inserted_at
  })
end
```

### Key Permissions

Available permissions:
- `analyze` - Perform vision analysis
- `read` - Read analysis history
- `write` - Create/update analyses
- `delete` - Delete analyses
- `billing` - Access billing information
- `admin` - Full workspace administration

## Staging Test Authentication

**Location**: `lib/sparkline_web/plugs/staging_test_auth.ex`
**Route**: Line 118 in router.ex

In staging environment, special test authentication is available:

```elixir
# Check for test auth first before normal auth
plug SparklineWeb.Plugs.StagingTestAuth
plug SparklineWeb.Plugs.ApiAuth
```

### Test Token Generation

**Location**: `lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex`

```bash
# Generate test JWT token
curl https://api-staging.sparkline.com/api/v1/staging/mint_token?user_id=test_user
```

## Security Best Practices

### Token Storage

1. **Never store tokens in localStorage** - Use httpOnly cookies or secure memory
2. **Use secure flag** in production for cookies
3. **Implement token rotation** for refresh tokens
4. **Clear tokens on logout** from all storage locations

### API Key Security

1. **Never expose keys in client-side code**
2. **Rotate keys regularly** - Implement key rotation policy
3. **Use environment-specific keys** - Different keys for dev/staging/prod
4. **Implement key scoping** - Minimal necessary permissions
5. **Log key usage** - Track all API key activities

### Workspace Security

1. **Always verify workspace ownership** before operations
2. **Implement row-level security** in database
3. **Audit workspace access** - Log all cross-workspace attempts
4. **Use UUIDs** for workspace IDs to prevent enumeration

## Audit Logging

**Location**: `lib/sparkline_web/plugs/audit_logger.ex`

All authentication events are logged:

```elixir
# Line 37 in api_auth.ex
Task.start(fn -> Auth.log_api_usage(key_data, conn) end)
```

Logged events:
- Login attempts (success/failure)
- Token generation
- Token refresh
- API key usage
- Rate limit violations
- Permission denials

## Token Validation Flow

```
1. Extract token from request headers
2. Verify token signature (HS256)
3. Check token expiration
4. Validate token claims (sub, workspace_id)
5. Load user/workspace from database
6. Check user/workspace status (active/suspended)
7. Apply rate limiting
8. Proceed with request
```

## Migration from API Key to JWT

For clients migrating from API key to JWT auth:

1. **Register user account** via `/api/v1/auth/register`
2. **Login to get JWT** via `/api/v1/auth/login`
3. **Use JWT in Authorization header** instead of API key
4. **Refresh token before expiry** via `/api/v1/auth/refresh`
5. **Handle 401 errors** by refreshing or re-authenticating

## Environment Configuration

Required environment variables:

```bash
# JWT Configuration
JWT_SECRET_KEY=***REMOVED***-min-32-chars
JWT_ACCESS_TOKEN_TTL=86400  # 24 hours in seconds
JWT_REFRESH_TOKEN_TTL=2592000  # 30 days in seconds

# Development bypass (dev only)
SPARKLINE_DEV_BYPASS_AUTH=false

# Rate limiting
RATE_LIMIT_API_KEY_HOURLY=1000
RATE_LIMIT_JWT_PER_MINUTE=100
RATE_LIMIT_ANONYMOUS_PER_MINUTE=20

# CORS origins (comma-separated)
CORS_ALLOWED_ORIGINS=https://app.sparkline.com,https://app-staging.sparkline.com
```