# USER GUIDE: Testing Billing Authentication Fix

## QUICK START - Testing the Fix

### Step 1: Restart Phoenix Server
```bash
# Stop current server (Ctrl+C twice)
# Start server with latest changes
mix phx.server
```

### Step 2: Login to Get JWT Token

#### Using cURL:
```bash
curl -X POST http://localhost:4000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email": "your-email@example.com", "password": "your-password"}'
```

#### Using SwaggerUI:
1. Navigate to http://localhost:4000/api/swaggerui
2. Find POST /api/v1/auth/login
3. Click "Try it out"
4. Enter credentials:
   ```json
   {
     "email": "your-email@example.com",
     "password": "your-password"
   }
   ```
5. Click "Execute"
6. Copy the `access_token` from response

### Step 3: Test Billing Endpoint

#### Using cURL with JWT:
```bash
# Replace YOUR_TOKEN with the access_token from login
curl -X GET http://localhost:4000/api/v1/billing/subscription \
  -H "Authorization: Bearer YOUR_TOKEN"
```

#### Using SwaggerUI:
1. Click "Authorize" button (lock icon at top)
2. Enter: `Bearer YOUR_TOKEN` (replace YOUR_TOKEN with actual token)
3. Click "Authorize"
4. Find GET /api/v1/billing/subscription
5. Click "Try it out"
6. Click "Execute"

### Expected Result
✅ **Success Response (200 OK)**:
```json
{
  "subscription_id": "...",
  "plan": "free",
  "status": "active",
  "current_balance": 100,
  "created_at": "..."
}
```

OR

✅ **No Subscription (404)**:
```json
{
  "error": "No subscription found"
}
```

❌ **OLD ERROR (FIXED)**: FunctionClauseError with status 500

## ALTERNATIVE TESTING METHODS

### Method 1: Use API Key (Always Worked)
```bash
# API keys already include workspace context
curl -X GET http://localhost:4000/api/v1/billing/subscription \
  -H "Authorization: Bearer YOUR_API_KEY"
```

### Method 2: Development Console
1. Navigate to http://localhost:4000/dev/console
2. Login with your credentials
3. Test billing endpoints directly in the web interface

### Method 3: Direct Elixir Testing
```elixir
# In iex -S mix
alias Sparkline.Auth
alias Sparkline.Billing

# Get user
{:ok, user} = Auth.get_user_by_email("your-email@example.com")

# Get workspace (first one)
[{workspace, _role} | _] = Sparkline.Workspace.list_user_workspaces(user)

# Test billing function directly
{:ok, subscription} = Billing.get_or_create_subscription(workspace)
```

## TROUBLESHOOTING

### Issue: Still Getting FunctionClauseError
**Solution**: Ensure server was restarted after the fix:
```bash
# Force recompile
mix compile --force

# Restart server
mix phx.server
```

### Issue: "No workspace found" Error
**Solution**: User might not have a workspace. Create one:
```elixir
# In iex -S mix
alias Sparkline.{Auth, Workspace}

{:ok, user} = Auth.get_user_by_email("your-email@example.com")
{:ok, workspace} = Workspace.create_workspace(user, %{
  name: "My Workspace",
  subscription_plan: "free"
})
```

### Issue: Can't Find GET /api/v1/me in SwaggerUI
**Note**: This endpoint exists and works, but may not be visible in SwaggerUI due to OpenAPI spec generation. Use cURL:
```bash
curl -X GET http://localhost:4000/api/v1/me \
  -H "Authorization: Bearer YOUR_TOKEN"
```

## WHAT WAS FIXED

### The Problem
- JWT authentication loaded User object
- Billing controller expected Workspace object
- Result: `FunctionClauseError` when calling `get_or_create_subscription(nil)`

### The Solution
1. Created `LoadWorkspace` plug that:
   - Reads authenticated user from JWT
   - Loads user's first workspace
   - Sets workspace in conn.assigns

2. Updated router to use new pipeline:
   - `jwt_auth` → User endpoints (no workspace needed)
   - `jwt_auth_with_workspace` → Billing/Workspace endpoints

3. Added `get_user_workspace/2` function to verify user access

### Files Changed
- `/lib/sparkline_web/plugs/load_workspace.ex` (NEW)
- `/lib/sparkline_web/router.ex` (MODIFIED)
- `/lib/sparkline/workspace.ex` (MODIFIED)

## VERIFICATION CHECKLIST

- [ ] Phoenix server restarted
- [ ] Can login and get JWT token
- [ ] GET /api/v1/billing/subscription returns 200 or 404 (not 500)
- [ ] GET /api/v1/me still works
- [ ] Other billing endpoints work
- [ ] No regression in API key authentication

## SUPPORT

If you encounter any issues after the fix:
1. Check server logs for detailed error messages
2. Verify you have the latest code changes
3. Ensure database migrations are up to date: `mix ecto.migrate`
4. Try the alternative testing methods above

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
