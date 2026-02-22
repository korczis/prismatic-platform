# Sparkline Backend Testing Guide (DEV ONLY)

## Quick Start - Backend Testing Without Auth

This guide shows how to test the Sparkline backend API without needing API keys or authentication setup.

### ⚠️ SECURITY WARNING
**THIS IS FOR DEVELOPMENT ONLY!** The auth bypass is:
- ✅ **ENABLED** only when `SPARKLINE_DEV_BYPASS_AUTH=true` in dev environment
- ❌ **DISABLED** in test environment (hardcoded)
- ❌ **DISABLED** in production environment (hardcoded)

## Option 1: Using the Test Script (Easiest)

```bash
# 1. Start the server with bypass enabled
./test_backend.sh

# 2. In another terminal, run test API calls
./test_api_calls.sh
```

## Option 2: Manual Testing

### Start the Server with Bypass

```bash
# Set environment variable and start server
SPARKLINE_DEV_BYPASS_AUTH=true PORT=4000 mix phx.server
```

### Test with Curl

```bash
# Create an analysis (no auth required!)
curl -X POST http://localhost:4000/api/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is a test post about AI and machine learning in 2024",
    "mode": "pro",
    "platform": "twitter"
  }'

# Get analysis by ID
curl http://localhost:4000/api/v1/analyses/{ANALYSIS_ID}

# List analyses
curl http://localhost:4000/api/v1/analyses?page=1&per_page=10

# Get statistics
curl http://localhost:4000/api/v1/analyses/stats
```

## How It Works

When `SPARKLINE_DEV_BYPASS_AUTH=true` is set in dev environment:

1. **ApiAuth plug** automatically assigns a dev workspace ID without checking API keys
2. **QuotaEnforcer plug** skips quota checks
3. All API endpoints work without authentication
4. Response includes `x-dev-bypass: true` header for visibility

## Implementation Details

### Files Modified
- `/config/dev.exs` - Added dev_api_bypass config
- `/config/test.exs` - Explicitly disabled bypass
- `/config/prod.exs` - Explicitly disabled bypass
- `/lib/sparkline_web/plugs/api_auth.ex` - Added bypass logic
- `/lib/sparkline_web/plugs/quota_enforcer.ex` - Skip quota in bypass mode

### Test Coverage
- `/test/sparkline_web/plugs/api_auth_bypass_test.exs` - Ensures bypass is disabled in test

### Dev Workspace ID Used
- Workspace ID: `dev-workspace-0000-0000-000000000000`
- API Key ID: `00000000-0000-0000-0000-000000000000`

## Testing Checklist

- [ ] Server starts with `SPARKLINE_DEV_BYPASS_AUTH=true`
- [ ] POST `/api/v1/analyze` works without auth headers
- [ ] Response includes `x-dev-bypass: true` header
- [ ] GET `/api/v1/analyses/{id}` retrieves created analysis
- [ ] GET `/api/v1/analyses` lists analyses
- [ ] GET `/api/v1/analyses/stats` shows statistics

## Troubleshooting

1. **Still getting 401 Unauthorized?**
   - Make sure you're using `mix phx.server` not `iex -S mix phx.server`
   - Verify `SPARKLINE_DEV_BYPASS_AUTH=true` is set
   - Check you're in dev environment (`MIX_ENV=dev`)

2. **Port already in use?**
   - Kill existing process: `lsof -i :4000 | grep LISTEN | awk '{print $2}' | xargs kill -9`
   - Or use different port: `PORT=4001 SPARKLINE_DEV_BYPASS_AUTH=true mix phx.server`

3. **Compilation errors?**
   - Run `mix deps.get`
   - Run `mix compile`

## Next Steps

Once backend testing is complete, you can:
1. Create proper workspaces and API keys in the database
2. Test with real authentication
3. Implement frontend integration
4. Deploy to staging environment

## Security Notes

The bypass mechanism:
- Only reads `SPARKLINE_DEV_BYPASS_AUTH` environment variable in dev config
- Has hardcoded `false` values in test and prod configs
- Cannot be accidentally enabled in production even if env var is set
- Adds visible header to responses when active for transparency

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
