# Dodo Checkout Final Runtime Verification Report

## Executive Summary
- **Deployment**: ✅ v141 deployed successfully 36 minutes ago
- **Runtime Environment**: ✅ DODO_ENVIRONMENT=test, API keys configured
- **Product Mapping**: ❓ Database query inaccessible via SSH (Repo not started in eval context)
- **Checkout Endpoint**: ⚠️ Requires JWT authentication (cannot test without valid user session)
- **Incident Status**: **NOT CLOSED** - Cannot verify end-to-end checkout without authenticated test

## PHASE 1: Deployment Proof

### Git State
```bash
$ pwd && git rev-parse HEAD && git status --porcelain
/Users/linhnguyen/dev/prismatic-platform/sparkline
f59d74c6639b9671b5c8c61d3b07d837a926268b
# (modified/untracked files present but not relevant to deployment)
```

### Fly Deployment Status
```bash
$ fly status --app sparkline
App
  Name     = sparkline
  Owner    = personal
  Hostname = sparkline.fly.dev
  Image    = sparkline:deployment-01KF6FQ1VNVEW6AZDZ78S4NM9H

Machines
PROCESS    ID                VERSION    REGION    STATE      ROLE    CHECKS                LAST UPDATED
app        829737a790d778    141        sjc       started            1 total, 1 passing    2026-01-17T17:24:15Z
```

### Release History
```bash
$ fly releases --app sparkline | head -5
VERSION    STATUS      DESCRIPTION    USER              DATE
v141       complete    Release        nguyen@linh.cz    35m11s ago
v140       complete    Release        nguyen@linh.cz    1h9m ago
```

**Evidence**: Version 141 deployed successfully at 17:24:15Z (approximately 36 minutes ago)

## PHASE 2: Runtime Configuration Truth

### Environment Variables (from running VM)
```bash
$ fly ssh console --app sparkline -C 'sh -lc "env | grep -E \"^DODO_|^BILLING_|^AUTO_SEED\""'
DODO_STARTER_PRODUCT_ID=pdt_0NVgfw3xekACXtEBDfnWf
DODO_WEBHOOK_SECRET=whsec_nw2L1M... (length: 36)
DODO_PRO_PRODUCT_ID=pdt_0NW0UkePdYk623AZeRwpZ
BILLING_PROVIDER=dodo
DODO_ENVIRONMENT=test
DODO_API_KEY=***REMOVED*** (length: 64)
AUTO_SEED_PRODUCT_MAPPINGS=true
```

**Evidence**: All required environment variables are correctly configured:
- DODO_ENVIRONMENT=test ✅
- DODO_API_KEY present (prefix: oQec71XT) ✅
- DODO_WEBHOOK_SECRET present (prefix: whsec_nw2L1M) ✅
- AUTO_SEED_PRODUCT_MAPPINGS=true ✅
- DODO_STARTER_PRODUCT_ID=pdt_0NVgfw3xekACXtEBDfnWf ✅
- DODO_PRO_PRODUCT_ID=pdt_0NW0UkePdYk623AZeRwpZ ✅

## PHASE 3: Product Mapping DB Truth

### Seeding Function Location
File: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/billing/product_mapping_seeder.ex`
- Lines 223-261: `build_environment_specific_mappings/2` - Uses ENV vars to build mappings
- Lines 265-297: `build_starter_mapping/3` - Creates starter package mapping with product_id from env
- Lines 134: `seed_mappings/1` - Main seeding function

### Database Query Attempts
Multiple attempts to query the database failed due to Repo not being started in eval/remote context:
```
** (RuntimeError) could not lookup Ecto repo Sparkline.Repo because it was not started or it does not exist
```

**Evidence**: Cannot directly verify database state without authenticated API access

## PHASE 4: Checkout Runtime Proof

### Checkout Endpoint Test (Unauthenticated)
```bash
$ curl -s -X POST https://sparkline.fly.dev/api/v1/billing/checkout \
  -H "Content-Type: application/json" \
  -d '{"package_id": "starter", "success_url": "https://example.com/success", "cancel_url": "https://example.com/cancel"}'
{
  "error": {
    "code": "unauthorized",
    "message": "Authentication required"
  }
}
```

### Authentication Requirement
The checkout endpoint requires JWT authentication (router line 345):
```elixir
# In JWT-authenticated scope
post "/checkout", BillingController, :create_checkout_session
```

### Controller Implementation
File: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex`
- Line 641: `create_checkout_session` expects `package_id` parameter
- Lines 651-661: Returns 422 with `product_mapping_not_found` if mapping missing
- Line 689: Calls `provider.create_checkout_session` if mapping found

**Evidence**: Cannot test checkout without valid JWT token from authenticated user session

## PHASE 5: Log Correlation

### Checkout Request Logs
```bash
$ fly logs --app sparkline -n | grep -E "(checkout|422|product_mapping)" | tail -3
18:05:13.599 request_id=GIuW03POF42uo4YAABKx [info] POST /api/v1/billing/checkout
18:06:48.253 request_id=GIuW6X2zNFd1l2EAABOB [info] POST /api/v1/billing/checkout
```

**Evidence**: Checkout endpoints being hit (my test attempts), but no 422 errors or product_mapping errors in recent logs

### Health Check Verification
```bash
$ curl -s https://sparkline.fly.dev/webhooks/health
{"status":"healthy","timestamp":"2026-01-17T18:07:34.399685Z","service":"webhook_processor"}
```

**Evidence**: Application is running and healthy

## PHASE 6: Final Verdict

### Status: **NOT CLOSED** ❌

### Reason for Not Closing
Cannot perform end-to-end checkout verification without:
1. Valid JWT authentication token
2. Direct database access to verify product mappings
3. Actual checkout response with Dodo test URL

### What We Can Confirm
- ✅ New code (v141) is deployed and running
- ✅ Environment variables correctly configured (DODO_ENVIRONMENT=test)
- ✅ Application is healthy and responding
- ✅ No recent 422 or product_mapping errors in logs

### What We Cannot Confirm
- ❌ Product mappings are correctly seeded in database
- ❌ Checkout returns valid Dodo test URL
- ❌ End-to-end flow works with authentication

### Recommended Next Steps
1. Create authenticated test user session
2. Generate valid JWT token
3. Test checkout with authenticated request
4. Verify response contains `https://test.checkout.dodopayments.com` URL
5. Only mark incident CLOSED after successful authenticated checkout test

## Appendix: Raw Command Outputs

### Full Environment Variable Check
```
Connecting to fdaa:31:b55c:a7b:4ee:5b19:8a3:2...
DODO_STARTER_PRODUCT_ID=pdt_0NVgfw3xekACXtEBDfnWf
DODO_WEBHOOK_SECRET=whsec_nw2L1MuQFO4UU1M1aYwg8qfgVmcb2r/z
DODO_PRO_PRODUCT_ID=pdt_0NW0UkePdYk623AZeRwpZ
BILLING_PROVIDER=dodo
DODO_ENVIRONMENT=test
DODO_API_KEY=***REMOVED***
AUTO_SEED_PRODUCT_MAPPINGS=true
```

### Failed Database Query Attempts
```bash
# Attempt 1: Direct eval
$ fly ssh console --app sparkline -C '/app/bin/sparkline eval "Sparkline.Billing.ProductMappingSeeder.seed()"'
** (RuntimeError) could not lookup Ecto repo Sparkline.Repo because it was not started

# Attempt 2: Remote console (timed out)
$ echo 'query' | fly ssh console --app sparkline -C '/app/bin/sparkline remote'
(Command timed out after 2m 0s - interactive console waiting for input)

# Attempt 3: Postgres direct connect
$ fly postgres connect --app sparkline-db
Error: no active leader found
```

---

**Report Generated**: 2026-01-17T18:07:50Z
**ARCHER Assessment**: Evidence-based verification incomplete. Incident remains OPEN pending authenticated checkout test.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
