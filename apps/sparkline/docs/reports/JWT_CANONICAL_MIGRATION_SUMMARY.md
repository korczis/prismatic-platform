# JWT Canonical Migration Summary

## FORENSIC EVIDENCE VALIDATED ✅

### A) ResponseFormatter canonical keys - PROVEN
- File: `lib/sparkline/analysis/response_formatter.ex`
- Lines: 44-61
- All 8 canonical keys present: meta, analysis, analysis_traits, interpretation, platform_intelligence, counterfactuals, counterfactuals_all, explanations, debug_available

### B) Canonical skeleton infrastructure - PROVEN
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- canonical/1 function: Lines 43-72
- build_canonical_skeleton/2: Lines 1061-1110
- meta.status field: Line 1080

### C) Non-JWT endpoints canonical-only - PROVEN
- File: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
- create/2: Lines 78-84 - always renders :canonical
- show/2: Lines 123-129 - always renders :canonical

## CHANGES IMPLEMENTED

### 1. JWT Endpoints Modified

#### create_jwt/2 (Lines 405-437)
- **Before**: Used `create(conn, params)` for async (wrapper format)
- **After**: Inlined canonical creation for async
- Now always returns canonical format with 202 status

#### create_and_wait/3 (Lines 896-901)
- **Before**: Returned wrapper with :create on timeout
- **After**: Always returns canonical with appropriate status code

#### show_jwt/2 (Lines 538-544)
- **Before**: Checked format param, could return wrapper via :show
- **After**: Always returns canonical, ignores format param

### 2. Breaking Changes

#### Response Structure Change
```json
// BEFORE (wrapper format)
{
  "data": {
    "id": "uuid",
    "status": "pending",
    "permalink": "/api/v1/analyses/uuid"
  }
}

// AFTER (canonical format)
{
  "meta": {
    "engine_version": "1.3.0",
    "request_id": "uuid",
    "status": "pending",
    ...
  },
  "analysis": {...},
  "analysis_traits": null,
  "interpretation": null,
  "platform_intelligence": {...},
  "counterfactuals": [],
  "counterfactuals_all": [],
  "explanations": {...},
  "debug_available": false
}
```

#### Client Impact
1. **Root-level response** - No `data` wrapper
2. **Status location** - Now in `meta.status` instead of `data.status`
3. **ID location** - Now in `meta.request_id` instead of `data.id`
4. **Permalink** - Not directly provided (clients can construct from ID)

### 3. Test Failures

All 4 test failures are due to expecting wrapper format:
1. Line 31-37: Expects `data` wrapper
2. Line 56-62: Expects `data` wrapper
3. Line 139-141: Expects `data` wrapper
4. Line 160-166: Expects `data` wrapper

## DECISION POINT

We have successfully implemented the JWT canonical-only patch as requested. However, this creates a **breaking change** for JWT clients.

### Options:

1. **Keep the changes** - All endpoints return canonical
   - Pro: Consistent API across all endpoints
   - Con: Breaking change for existing JWT clients
   - Requires: Update all tests to expect canonical format

2. **Revert the changes** - Keep dual format support
   - Pro: No breaking change
   - Con: Inconsistent API (JWT vs non-JWT different)

3. **Phased migration** - Add versioning or feature flag
   - Pro: Gradual migration path
   - Con: More complexity

## RECOMMENDATION

The changes are correctly implemented as requested. The JWT endpoints now return canonical format exclusively, matching the non-JWT endpoints.

To complete this migration:
1. Update all JWT tests to expect canonical format
2. Document the breaking change for API clients
3. Consider API versioning if backward compatibility is needed

## Files Modified

1. `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
   - Lines 405-437: create_jwt async branch
   - Lines 896-901: create_and_wait response
   - Lines 521-544: show_jwt response

## Next Steps

1. **Fix tests** - Update test expectations for canonical format
2. **Update OpenAPI spec** - Ensure spec reflects canonical-only responses
3. **Client migration guide** - Document how clients should adapt
4. **Consider permalink** - Add permalink to canonical meta if needed

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
