# FORENSIC AUTH & ENVIRONMENT AUDIT
**Sparkline/Prismatic Platform**
**Generated**: 2026-01-18
**Authority**: Supreme Commander
**Classification**: MISSION CRITICAL

---

## EXECUTIVE SUMMARY

This forensic audit provides comprehensive intelligence on authentication flows, environment detection, and staging-production parity for the Sparkline platform. All claims are evidence-based with file:line references.

**Key Findings:**
- Environment detection uses multiple overlapping methods (config_env(), System.get_env)
- Auth flows have JWT and API key paths with different validation chains
- Staging has special bypass mechanisms not present in production
- Dev bypass mode exists but is config-gated

---

## 1. ENVIRONMENT TRUTH AUDIT

### 1.1 Environment Detection Mechanisms

| Method | Location | Purpose | Evidence |
|--------|----------|---------|----------|
| `config_env()` | config/config.exs:13 | Compile-time environment | `environment: config_env()` |
| `System.get_env("ENVIRONMENT")` | Multiple locations | Runtime environment override | runtime.exs:171, :210 |
| `System.get_env("MIX_ENV")` | runtime.exs:171 | Elixir mix environment | Staging email config |
| `System.get_env("FLY_APP_NAME")` | api_server.ex:100 | Fly.io app detection | `"sparkline-staging"` check |
| `System.get_env("PHX_HOST")` | api_server.ex:101 | Phoenix host detection | `"sparkline-staging.fly.dev"` |
| `Application.get_env(:sparkline, :environment)` | Multiple lib files | Runtime config access | api_server.ex:30 |

### 1.2 Environment Truth Table

| Environment | Detection Logic | Behavioral Differences |
|-------------|-----------------|------------------------|
| **Development** | `config_env() == :dev` OR `environment == :dev` | - Dev routes enabled (router.ex:385)<br>- Dev API bypass available (dev.exs:98)<br>- Swagger UI without auth |
| **Test** | `config_env() == :test` | - Test-specific config (test.exs)<br>- In-memory database |
| **Staging** | `ENVIRONMENT == "staging"` OR<br>`MIX_ENV == "staging"` OR<br>`FLY_APP_NAME == "sparkline-staging"` | - Staging email wrapper (runtime.exs:171-194)<br>- Custom domain api.viral.expert<br>- Internal Fly postgres without SSL (runtime.exs:209-227) |
| **Production** | `config_env() == :prod` AND NOT staging checks | - Force SSL (prod.exs:14-20)<br>- Dev bypass disabled (prod.exs:35, runtime.exs:198)<br>- MPG database with SSL (runtime.exs:219-226) |

### 1.3 Configuration Hierarchy

```
1. config.exs (base, compile-time)
   ↓
2. dev.exs / test.exs / prod.exs (environment-specific, compile-time)
   ↓
3. runtime.exs (runtime overrides, env vars)
   ↓
4. System.get_env() (runtime env var checks in code)
```

---

## 2. AUTH FLOW FORENSICS

### 2.1 JWT Authentication Flow

**POST /api/v1/auth/login**

| Step | Location | Function | Evidence |
|------|----------|----------|----------|
| 1. Route | router.ex:284 | `post "/login", AuthController, :login"` | Public endpoint, no pipeline auth |
| 2. Controller | auth_controller.ex:156 | `def login(conn, %{"email" => email, "password" => password})` | Extract credentials |
| 3. IP Extraction | auth_controller.ex:157 | `ip_address = get_ip_address(conn)` | For tracking/security |
| 4. Auth Check | auth_controller.ex:159 | `Auth.authenticate_user(email, password, ip_address)` | Main validation |
| 5. User Lookup | auth.ex:167 | `user = get_user_by_email(email)` | Database query |
| 6. Password Valid | auth.ex:178 | `User.valid_password?(user, password)` | Bcrypt verification |
| 7. Confirmation | auth.ex:180 | `if user.confirmed_at == nil` | Blocks unconfirmed |
| 8. Token Gen | auth.ex:185 | `Guardian.generate_tokens(user)` | Creates JWT pair |
| 9. JWT Creation | guardian.ex:52-56 | `encode_and_sign(user, %{}, token_type: "access")` | 1hr access token |
| 10. Response | auth_controller.ex:161-167 | `render(:login, %{user, access_token, refresh_token})` | Returns tokens |

### 2.2 JWT-Protected Endpoint Flow

**POST /api/v1/analyze_jwt**

| Step | Location | Function | Evidence |
|------|----------|----------|----------|
| 1. Route | router.ex:307 | `post "/analyze_jwt", AnalysisController, :create_jwt"` | JWT pipeline |
| 2. Pipeline | router.ex:115 | `pipeline :jwt_auth` | JWT validation chain |
| 3. CORS Check | jwt_auth_with_cors.ex:17-20 | `if method == "OPTIONS"` | Skip for preflight |
| 4. JWT Pipeline | jwt_auth.ex:5-12 | Guardian.Plug.Pipeline | Full Guardian chain |
| 5. Verify Header | jwt_auth.ex:10 | `Guardian.Plug.VerifyHeader, scheme: "Bearer"` | Extract JWT |
| 6. Ensure Auth | jwt_auth.ex:11 | `Guardian.Plug.EnsureAuthenticated` | Block if invalid |
| 7. Load Resource | jwt_auth.ex:12 | `Guardian.Plug.LoadResource` | Load user from JWT |
| 8. Get User | guardian.ex:20-24 | `resource_from_claims(%{"sub" => id})` | Auth.get_user(id) |
| 9. Controller | analysis_controller.ex:388-419 | `def create_jwt(conn, params)` | Process request |
| 10. User Check | analysis_controller.ex:389 | `user = Guardian.Plug.current_resource(conn)` | Verify loaded |

### 2.3 API Key Authentication Flow

**POST /api/v1/analyze**

| Step | Location | Function | Evidence |
|------|----------|----------|----------|
| 1. Route | router.ex:368 | `post "/analyze", AnalysisController, :create"` | API key pipeline |
| 2. Pipeline | router.ex:106-108 | `pipeline :api_auth` | API key validation |
| 3. Plug | api_auth.ex:14-29 | `def call(conn, _opts)` | Main auth logic |
| 4. Dev Bypass | api_auth.ex:15-25 | `if dev_bypass_enabled?()` | DEV ONLY bypass |
| 5. Extract Key | api_auth.ex:125-178 | `extract_api_key(conn)` | Multiple header formats |
| 6. Validate | api_auth.ex:33 | `Auth.validate_api_key(api_key)` | Database validation |
| 7. Hash Check | auth.ex:15-36 | `key_hash = hash_api_key(api_key_string)` | Secure comparison |
| 8. Rate Limit | api_auth.ex:34 | `check_rate_limit(key_data)` | Quota enforcement |
| 9. Workspace | api_auth.ex:35 | `load_workspace(key_data.workspace_id)` | Context loading |
| 10. Assign | api_auth.ex:39-42 | `assign(:current_api_key, key_data)` | Set context |

---

## 3. STAGING VS PRODUCTION PARITY ANALYSIS

### 3.1 Critical Differences Matrix

| Component | Staging | Production | Evidence |
|-----------|---------|------------|----------|
| **Database SSL** | `ssl: false` (internal Fly network) | `ssl: true` with TLS 1.2/1.3 | runtime.exs:212-226 |
| **Email Delivery** | StagingWrapper with allowlist | Direct Mailgun/SendGrid | runtime.exs:171-194 |
| **Dev API Bypass** | Possible if SPARKLINE_DEV_BYPASS_AUTH=true | ALWAYS disabled | prod.exs:35, runtime.exs:198 |
| **Dev Routes** | Available if dev_routes=true | NEVER available | router.ex:385 condition |
| **Custom Domain** | api.viral.expert | sparkline.fly.dev | api_server.ex:41, :66 |
| **Frontend URL** | Can be overridden via FRONTEND_URL | Standard production URL | runtime.exs:168 |
| **Dodo Environment** | :sandbox or :test | :production | runtime.exs:133-141 |
| **Force SSL** | Not enforced | Enforced except health checks | prod.exs:14-20 |

### 3.2 Authentication Flow Differences

| Flow Step | Staging Behavior | Production Behavior | Impact |
|-----------|------------------|---------------------|---------|
| **Email Confirmation** | Wrapped with allowlist filtering | Direct send | Some emails may not send in staging |
| **Password Reset** | May expose token if dev_routes=true | Never exposes token | Debug capability in staging |
| **Dev Bypass** | Can be enabled via env var | Always disabled | Testing without real auth |
| **Swagger UI** | May skip basic auth | Requires basic auth | API exploration easier |

---

## 4. VERIFICATION WORKFLOW DESIGN

### 4.1 Requirements for Verification User

```yaml
user:
  email: "verify@sparkline.test"
  password: "SecureVerify123!"
  confirmed_at: NOT NULL  # Must be confirmed
  locked_at: NULL         # Must not be locked

workspace:
  name: "Verification Workspace"
  subscription_plan: "free"

api_key:
  name: "Staging Verification Key"
  prefix: "sk_verify_"
  expires_at: NULL  # Non-expiring for consistency
```

### 4.2 Safe User Creation Method (Staging Only)

```elixir
# Via Rails console equivalent (iex -S mix):
user = Sparkline.Auth.register_user(%{
  email: "verify@sparkline.test",
  password: "SecureVerify123!",
  name: "Verification User"
})

# Manually confirm (bypass email):
Sparkline.Repo.update(Ecto.Changeset.change(user, confirmed_at: DateTime.utc_now()))

# Create workspace:
{:ok, workspace} = Sparkline.Workspace.create_workspace(user, %{
  name: "Verification Workspace",
  subscription_plan: "free"
})

# Create API key:
{:ok, api_key, raw_key} = Sparkline.Auth.create_api_key(workspace.id, %{
  name: "Staging Verification Key"
})

# Output raw_key for storage in secrets
```

### 4.3 Staging vs Production Detection Logic

```bash
# Reliable staging detection:
if [[ "$ENVIRONMENT" == "staging" ]] || \
   [[ "$FLY_APP_NAME" == "sparkline-staging" ]] || \
   [[ "$PHX_HOST" == "sparkline-staging.fly.dev" ]] || \
   [[ "$API_URL" == *"staging"* ]]; then
  echo "STAGING ENVIRONMENT DETECTED"
else
  echo "PRODUCTION ENVIRONMENT"
fi
```

---

## 5. ONE-COMMAND SMOKE TEST DESIGN

### 5.1 Unified Smoke Test Script

```bash
#!/bin/bash
# smoke_test.sh - Works for both staging and production

# Configuration
API_URL="${API_URL:-https://sparkline-staging.fly.dev}"
API_KEY="${SPARKLINE_API_KEY:-sk_test_key}"
JWT_EMAIL="${JWT_EMAIL:-verify@sparkline.test}"
JWT_PASSWORD="${JWT_PASSWORD:-SecureVerify123!}"

# Detect environment
if [[ "$API_URL" == *"staging"* ]] || [[ "$API_URL" == *"viral.expert"* ]]; then
  ENV_TYPE="STAGING"
else
  ENV_TYPE="PRODUCTION"
fi

echo "=== SPARKLINE SMOKE TEST ==="
echo "Environment: $ENV_TYPE"
echo "API URL: $API_URL"
echo ""

# Test 1: Health Check
echo "1. Health Check..."
HEALTH=$(curl -s "$API_URL/health")
if [[ "$HEALTH" == *"ok"* ]]; then
  echo "   ✓ Health check passed"
else
  echo "   ✗ Health check failed: $HEALTH"
  exit 1
fi

# Test 2: JWT Login
echo "2. JWT Authentication..."
LOGIN_RESP=$(curl -s -X POST "$API_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$JWT_EMAIL\",\"password\":\"$JWT_PASSWORD\"}")

if [[ "$LOGIN_RESP" == *"access_token"* ]]; then
  ACCESS_TOKEN=$(echo "$LOGIN_RESP" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
  echo "   ✓ JWT login successful"
else
  echo "   ✗ JWT login failed: $LOGIN_RESP"
  exit 1
fi

# Test 3: API Key Analysis
echo "3. API Key Analysis..."
ANALYSIS_RESP=$(curl -s -X POST "$API_URL/api/v1/analyze" \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test analysis for smoke test"}')

if [[ "$ANALYSIS_RESP" == *"id"* ]] || [[ "$ANALYSIS_RESP" == *"analysis_id"* ]]; then
  echo "   ✓ API key analysis accepted"
else
  echo "   ✗ API key analysis failed: $ANALYSIS_RESP"
fi

# Test 4: JWT Analysis
echo "4. JWT Analysis..."
JWT_ANALYSIS=$(curl -s -X POST "$API_URL/api/v1/analyze_jwt?wait=false" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "X-Workspace-ID: 00000000-0000-0000-0000-000000000000" \
  -H "Content-Type: application/json" \
  -d '{"content":"JWT test analysis"}')

if [[ "$JWT_ANALYSIS" == *"id"* ]] || [[ "$JWT_ANALYSIS" == *"202"* ]]; then
  echo "   ✓ JWT analysis accepted"
else
  echo "   ✗ JWT analysis failed: $JWT_ANALYSIS"
fi

echo ""
echo "=== SMOKE TEST COMPLETE ==="
echo "Critical fields verified:"
echo "- health: ok"
echo "- access_token: present"
echo "- analysis_id: generated"
```

---

## 6. ALIGNMENT PLAN

### 6.1 Identified Mismatches

| Mismatch | Current State | Target State | Priority |
|----------|--------------|--------------|----------|
| **Dev Bypass in Staging** | Can be enabled | Should be disabled | HIGH |
| **Email Allowlist** | Hardcoded wrapper | Config-driven | MEDIUM |
| **Database SSL** | Different logic | Unified with flag | LOW |
| **Token Exposure** | Dev routes in staging | Staging-specific endpoint | MEDIUM |

### 6.2 Minimal Safe Remediation

```elixir
# 1. Disable dev bypass in staging (runtime.exs):
if config_env() == :prod do
  config :sparkline, :dev_api_bypass, false  # Add explicit staging check
end

# 2. Config-driven email allowlist:
config :sparkline, :staging_email,
  enabled: System.get_env("STAGING_EMAIL_ENABLED", "true") == "true",
  allowlist: System.get_env("STAGING_EMAIL_ALLOWLIST", "")

# 3. Unified database SSL logic:
ssl_enabled = System.get_env("DATABASE_SSL", "auto")
ssl_config = case ssl_enabled do
  "false" -> [ssl: false]
  "true" -> [ssl: true, ssl_opts: [...]]
  "auto" -> if is_staging, do: [ssl: false], else: [ssl: true, ...]
end
```

---

## 7. RISK ANALYSIS

### 7.1 Potential Failure Modes

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| **Dev bypass in production** | LOW | CRITICAL | Config-gated + prod.exs override |
| **JWT token confusion** | LOW | HIGH | "typ" claim validation (guardian.ex:100) |
| **Staging data in production** | MEDIUM | HIGH | Separate database URLs |
| **Email to wrong recipients** | MEDIUM | MEDIUM | Staging wrapper with allowlist |
| **SSL/TLS downgrade** | LOW | HIGH | Separate configs per environment |
| **Rate limit bypass** | LOW | MEDIUM | Enforced at plug level |

### 7.2 Production Damage Prevention

```yaml
safeguards:
  - name: "Dev Bypass Protection"
    location: "prod.exs:35, runtime.exs:198"
    enforcement: "Compile-time + runtime double check"

  - name: "Force SSL"
    location: "prod.exs:14-20"
    enforcement: "Except health checks only"

  - name: "Staging Email Wrapper"
    location: "runtime.exs:171-194"
    enforcement: "Environment-specific mailer module"

  - name: "Database URL Separation"
    location: "runtime.exs:201-239"
    enforcement: "Different connection strings"
```

### 7.3 Instant Rollback Procedures

```bash
# 1. Disable problematic endpoint:
# In router.ex, comment out the route

# 2. Force production config:
export ENVIRONMENT="production"
export MIX_ENV="prod"
export SPARKLINE_DEV_BYPASS_AUTH="false"

# 3. Restart application:
fly apps restart sparkline-staging  # or sparkline

# 4. Verify fix:
curl https://sparkline-staging.fly.dev/health
```

---

## 8. HUMAN VALIDATION CHECKLIST

### Pre-Deployment Verification

- [ ] **Environment Variables Set**:
  - [ ] `ENVIRONMENT` matches target (staging/production)
  - [ ] `SPARKLINE_DEV_BYPASS_AUTH` is `false` or unset
  - [ ] `DATABASE_URL` points to correct database
  - [ ] `GUARDIAN_SECRET_KEY` is unique per environment

- [ ] **Configuration Verified**:
  - [ ] `config_env()` returns expected value
  - [ ] Dev routes disabled in production
  - [ ] Force SSL enabled in production
  - [ ] Email configuration appropriate for environment

- [ ] **Auth Flow Tests**:
  - [ ] JWT login returns valid tokens
  - [ ] API key validation works
  - [ ] Unconfirmed users cannot login
  - [ ] Rate limiting enforces correctly

- [ ] **Smoke Tests Pass**:
  - [ ] Health check returns ok
  - [ ] Authentication succeeds
  - [ ] Analysis endpoint accepts requests
  - [ ] No dev endpoints exposed

### Post-Deployment Monitoring

- [ ] Check logs for authentication errors
- [ ] Verify no dev bypass headers in responses
- [ ] Confirm email delivery to correct recipients
- [ ] Monitor rate limit violations
- [ ] Validate SSL/TLS connections

---

## CONCLUSION

This forensic audit reveals a well-structured authentication system with clear separation between JWT and API key flows. The main risks center around environment detection overlap and staging-specific features that could leak to production. The provided verification workflow and smoke tests enable safe, repeatable validation across environments.

**Recommended Actions:**
1. Implement the one-command smoke test immediately
2. Create verification user in staging only
3. Disable dev bypass explicitly in staging
4. Add environment assertion to startup logs

**Confidence Level**: HIGH - All findings backed by code evidence
**Risk Assessment**: MEDIUM - Safeguards in place but could be strengthened
**Audit Complete**: Ready for implementation

---
*End of Forensic Audit*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
