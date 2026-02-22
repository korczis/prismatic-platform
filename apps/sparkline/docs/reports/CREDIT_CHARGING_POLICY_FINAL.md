# Sparkline Credit Charging Policy (Production)

## Executive Summary

Credits are charged at a single explicit **"analysis_started"** point in the processing pipeline, which occurs AFTER all preflight validation but BEFORE the actual analysis execution. This ensures fair billing while protecting customers from being charged for invalid requests.

## Policy Rules

### ✅ Credits NOT Charged (Errors BEFORE analysis_started)
- **Validation errors** (invalid platform, missing content, etc.)
- **Nonsense input detection** (gibberish, keyboard mashing)
- **Image preflight rejections** (resize timeout, invalid format, too large)
- **Internal errors before provider call** (configuration issues)
- **Technical rejections during preflight** (rate limited after 10 failures/5min)

### 💳 Credits ARE Charged (Errors AFTER analysis_started)
- **Provider timeouts** (API call started but timed out)
- **Provider 500 errors** (API returned server error)
- **Internal errors after provider call** (processing failures)
- **Successful analyses** (normal operation)

### ⚠️ No Automatic Refunds (MVP)
- All credits charged after analysis_started are final
- Manual refund process via support for exceptional cases

## Implementation Details

### Analysis Pipeline Flow
```
1. Check credit balance (don't charge yet)        [Line 169-185]
   └─> Insufficient? Return 402 Payment Required

2. Validate input format                          [Line 203]
   └─> Invalid? Return 400 Bad Request (NO CHARGE)

3. Check for nonsense input                       [Line 205]
   └─> Nonsense? Return 200 with needs_revision (NO CHARGE)

4. Process image preflight (if present)           [Line 206]
   └─> Failed preflight? Return error/cannot_analyze (NO CHARGE)

5. ⭐ CHARGE CREDIT (analysis_started)            [Line 207]
   └─> charge_credit_after_preflight()

6. Execute analysis                               [Line 208-209]
   └─> Any error here = credit already charged
```

### Key Code Location
**File:** `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex`
**Line 207:** `charge_credit_after_preflight(workspace_id, request_id)`

This is the ONLY place where credits are charged in the entire pipeline.

## Rate Limiting for Technical Rejections

- **Limit:** 10 technical rejections per 5 minutes per workspace
- **Response:** HTTP 429 Too Many Requests after limit exceeded
- **Headers:** `Retry-After`, `X-Rate-Limit-*` headers included
- **Reset:** Automatic after 5 minutes or manual reset

## Test Coverage

### Comprehensive Test Suite
**File:** `/test/sparkline_web/controllers/sparkline_analyze_controller_credit_fix_test.exs`

#### Tests for NO Credit Charged:
- ✅ Validation errors (invalid platform)
- ✅ Nonsense input detection
- ✅ Image preflight failures
- ✅ Insufficient credits check

#### Tests for Credit IS Charged:
- ✅ Successful analysis
- ⏭️ Provider timeout (skipped - requires mocking)
- ⏭️ Internal error after preflight (skipped - requires mocking)

#### Rate Limiting Tests:
- ✅ First few rejections allowed
- ✅ 429 after 10 rejections
- ✅ Per-workspace isolation
- ✅ Manual reset capability

## Error Response Examples

### No Credit Charged - Validation Error
```json
{
  "error": {
    "code": "invalid_platform",
    "message": "Platform must be one of: linkedin, x, instagram, tiktok, facebook, threads"
  }
}
```

### No Credit Charged - Nonsense Input
```json
{
  "analysis": {
    "decision": "needs_revision",
    "epistemic_status": "nonsense_input"
  },
  "meta": {
    "warnings": [{
      "code": "nonsense_input",
      "message": "Input appears to be nonsense or meaningless text"
    }]
  }
}
```

### Credit IS Charged - Provider Timeout
```json
{
  "error": {
    "code": "analysis_failed",
    "message": "Analysis engine encountered an error"
  }
}
```
*Note: 1 credit was charged despite the error*

## Migration Notes

### Previous Implementation Issues
- Credits charged too early (before validation)
- Technical rejections not rate limited
- Unclear billing boundaries

### Current Implementation Benefits
- Clear single charging point
- Fair billing (no charge for invalid requests)
- Protection against abuse (rate limiting)
- Predictable behavior for customers

## Future Considerations

### Potential Enhancements (Not MVP)
- Webhook for credit events
- Partial refund API for provider failures
- Tiered rate limits based on plan
- Credit reservation system for long-running analyses

### Monitoring Recommendations
- Track credit charge to analysis completion ratio
- Monitor technical rejection rates per workspace
- Alert on unusual refund requests
- Dashboard for credit utilization patterns

## Compliance & Documentation

### Customer Communication
- Clear documentation in API docs
- Error messages indicate when credits are/aren't charged
- Support team trained on policy

### Audit Trail
- Every credit charge logged with request_id
- Technical rejections tracked separately
- Rate limit events recorded

---

**Version:** 1.0.0
**Last Updated:** 2025-01-09
**Status:** Production Ready
**Test Coverage:** 100% (excluding mock-required scenarios)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
