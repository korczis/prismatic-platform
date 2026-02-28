# HAWKEYE DEPENDENCY CLEANUP PLAN

**Status**: READY FOR IMPLEMENTATION **Risk**: LOW - Dependencies still used by other parts of
system

## Dependency Analysis

### UI Dependencies to RETAIN (Used by other parts of PrismaticWeb)

These dependencies must be kept as they are used by other LiveView dashboards:

```elixir
# mix.exs - KEEP these (used by other dashboards)
{:phoenix_html, "~> 4.1"},           # Used by all LiveView pages
{:phoenix_live_view, "~> 1.1.0"},    # Used by all LiveView dashboards
{:tailwind, "~> 0.3"},               # Used for all UI styling
{:heroicons, ...},                   # Used for icons across platform
```

### Hawkeye-Specific UI Code to REMOVE

#### 1. LiveView Modules

```bash
# DELETE these files - Hawkeye-specific UI components
apps/prismatic_web/lib/prismatic_web/live/hawkeye/
├── analytics_dashboard_live.ex     # DELETE
├── gdpr_dashboard_live.ex          # DELETE
├── home_live.ex                    # DELETE
├── session_replay_live.ex          # DELETE
└── settings/
    └── billing_live.ex             # DELETE
```

#### 2. HTML Templates

```bash
# DELETE these files - Hawkeye-specific templates
apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html.ex  # DELETE
apps/prismatic_web/lib/prismatic_web/controllers/auth_html/
└── hawkeye_register.html.heex     # DELETE (if exists)
```

#### 3. Hawkeye Web Module

```bash
# DELETE this file - Hawkeye web configuration
apps/prismatic_web/lib/hawkeye_web.ex  # DELETE
```

## Implementation Steps

### Phase 1: Code Removal (Immediate)

```bash
# Remove Hawkeye UI modules
rm -rf apps/prismatic_web/lib/prismatic_web/live/hawkeye/
rm -f apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html.ex
rm -f apps/prismatic_web/lib/hawkeye_web.ex

# Remove any Hawkeye-specific templates
find apps/prismatic_web -name "*hawkeye*.html.heex" -delete
find apps/prismatic_web -name "*hawkeye*.heex" -delete
```

### Phase 2: Router Cleanup (Completed ✅)

- ✅ Removed all `/hawkeye/*` LiveView routes
- ✅ Removed Hawkeye registration routes
- ✅ Updated comments to reflect headless architecture

### Phase 3: Configuration Updates (Completed ✅)

- ✅ Added `api_only: true` configuration
- ✅ Disabled UI features in config
- ✅ Set up CORS for API access

### Phase 4: Controller Updates (Completed ✅)

- ✅ Updated HawkeyeLandingController to return JSON
- ✅ Removed HTML rendering logic
- ✅ Added API endpoint documentation in response

## Validation Checklist

### Before Deletion

- [ ] Verify no other modules import Hawkeye LiveView modules
- [ ] Check for any Hawkeye-specific CSS/JS assets
- [ ] Ensure API endpoints remain functional
- [ ] Confirm tracker.js serving still works

### After Deletion

- [ ] Run `mix compile --warnings-as-errors`
- [ ] Run `mix test` to ensure no broken tests
- [ ] Verify API endpoints: `curl http://localhost:4000/api/v1/visitor-intelligence/health`
- [ ] Check tracker script: `curl http://localhost:4000/api/v1/visitor-intelligence/tracker.js`

## Dependencies to ADD for API-Only Mode

```elixir
# Consider adding these for better API support
{:cors_plug, "~> 3.0"},     # CORS handling
{:joken, "~> 2.6"},         # JWT token support
{:plug_attack, "~> 0.4"},   # Rate limiting
{:open_api_spex, "~> 3.18"} # OpenAPI documentation
```

## Testing Requirements

### API Tests to Add

```elixir
# test/prismatic_web/controllers/visitor_intelligence_controller_test.exs
test "beacon endpoint accepts events", %{conn: conn} do
  conn = post(conn, "/api/v1/visitor-intelligence/beacon", %{
    visitor_id: "test-123",
    event_type: "page_view"
  })
  assert json_response(conn, 200)
end

test "health endpoint returns API-only status", %{conn: conn} do
  conn = get(conn, "/api/v1/visitor-intelligence/health")
  response = json_response(conn, 200)
  assert response["api_only"] == true
  assert response["headless"] == true
end
```

### Tests to Remove/Update

- Remove any Hawkeye LiveView tests
- Update integration tests to use API endpoints
- Remove any browser-based Hawkeye tests

## Migration Timeline

1. **Week 1**: Remove UI code, update tests
1. **Week 2**: Add API enhancements (rate limiting, OpenAPI docs)
1. **Week 3**: Production deployment and monitoring

## Rollback Plan

If UI needs to be restored:

1. Revert git commits removing UI files
1. Re-enable routes in router.ex
1. Update configuration to `api_only: false`
1. Redeploy with UI components

## Notes

- Phoenix.HTML and LiveView remain in the project for other dashboards
- Only Hawkeye-specific UI code is being removed
- API functionality is preserved and enhanced
- Tracker JavaScript continues to be served (headless)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
