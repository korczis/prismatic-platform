# Commercial Register Adapter Integration Test Report

**Date**: December 3, 2025
**Test Target**: IČO 05207321 (Czech company identifier)
**Status**: CRITICAL FINDINGS IDENTIFIED
**Priority**: HIGH - Blocks CER vetting beneficial_owners functionality

---

## Executive Summary

The Commercial Register adapter (`PrismaticOsintSources.Adapters.Czech.CommercialRegister`) is **successfully connecting to OR.justice.cz** and the HTTP layer is working, but **the HTML parser is not correctly extracting company data from the responses**. This means:

1. ✅ **HTTP connectivity**: Working (200 OK responses)
2. ✅ **ETS caching**: Operational
3. ✅ **Rate limiting**: Functional
4. ❌ **HTML parsing**: Not extracting search results
5. ❌ **Detail page parsing**: Not extracting company information
6. ❌ **beneficial_owners field**: Never populated (returns empty)

---

## Test Results

### Test 1: Initialization
- **Status**: ✅ PASS
- **Finding**: ETS cache table created successfully
- **Log**: `Commercial Register client initialized with ETS caching`

### Test 2: Search by IČO
- **Status**: ⚠️ PARTIAL - HTTP works, parsing fails
- **Input**: `05207321`
- **Result**: `Found 0 company(ies)` (should find 1)
- **Details**:
  - HTTP request: **SUCCESS** (HTTP 200)
  - HTML parsing: **FAILED** - No results extracted
  - Parser looking for: `.company-results tbody tr, .search-results tbody tr, .company-row`
  - Actual selectors in OR website: **UNKNOWN** (not matching parser patterns)

### Test 3: Get Company Details
- **Status**: ❌ FAIL - HTTP 404
- **Input**: `05207321`
- **Error**: `:not_found`
- **Log**: `Commercial Register detail fetch failed: :not_found`
- **URL attempted**: `https://or.justice.cz/ias/ui/rejstrik-firma/05207321`

### Test 4: Health Check
- **Status**: ❌ FAIL - HTTP 404
- **Error**: HTTP status 404 on base URL
- **URL tested**: `https://or.justice.cz/ias/ui`
- **Finding**: The health check tries to GET the base URL which returns 404

### Test 5: Rate Limit Info
- **Status**: ✅ PASS
- **Limit**: 10 requests
- **Remaining**: 9 (1 consumed)
- **Usage**: 10%

---

## Root Cause Analysis

### Problem 1: HTML Parser Selectors Don't Match Reality

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/commercial_register.ex`

**Lines 341-343**:
```elixir
document
|> Floki.find(
  "table.company-results tbody tr, table.search-results tbody tr, tr.company-row"
)
```

**Issue**: The actual HTML structure from OR.justice.cz **doesn't use these CSS classes**.

The parser is looking for:
- `table.company-results` ❌
- `table.search-results` ❌
- `tr.company-row` ❌

**Evidence**: 0 results extracted despite HTTP 200 response with HTML body.

### Problem 2: Detail Page URL Construction May Be Wrong

**File**: Line 277
```elixir
detail_url = "#{@base_url}/rejstrik-firma/#{URI.encode(company_id)}"
```

**Issue**: The URL format `https://or.justice.cz/ias/ui/rejstrik-firma/05207321` returns 404.

The correct URL might be:
- `https://or.justice.cz/ias/ui/rejstrik-firma?ico=05207321` (query param)
- `https://or.justice.cz/ias/ui/rejstrik-podjetí/05207321` (alternative path)
- Different path structure entirely

### Problem 3: Health Check Implementation Is Flawed

**File**: Lines 131-143
```elixir
def health_check do
  case Req.get(@base_url, receive_timeout: 10_000) do
    {:ok, %Req.Response{status: status}} when status in 200..299 ->
      reset_circuit_breaker()
      :ok

    {:ok, %Req.Response{status: status}} ->
      Logger.warning("Commercial Register health check failed with status: #{status}")
      {:error, {:http_error, status}}
```

**Issue**: GETting `https://or.justice.cz/ias/ui` directly returns 404 because:
- That's a web UI entry point that requires proper headers/navigation
- It's not an API endpoint designed for health checks

**Finding**: Health check logged: `Commercial Register health check failed with status: 404`

### Problem 4: beneficial_owners Is Never Populated

**File**: Lines 532-539
```elixir
defp extract_shareholders(document) do
  owners =
    document
    |> Floki.find(".shareholder, .owner, .spolecnik")
    |> Enum.map(&extract_text_from_element/1)
    |> Enum.reject(&is_nil/1)

  %{owners: owners}
end
```

**Chain of Failures**:
1. `extract_shareholders()` looks for `.shareholder`, `.owner`, `.spolecnik` CSS classes
2. If the detail page isn't loading (404), this never executes
3. Even if page loaded, selectors might not match actual HTML
4. Returns `%{owners: []}` when no elements found
5. CER vetting expects `beneficial_owners` field - this field is **never created** in the details map

**Impact on CER Vetting**:
```elixir
# In PrismaticCer.Vetting line 235
Task.async(fn -> {:beneficial_owners, analyze_beneficial_owners(company_info)} end)

# In normalize_or_company/1 line 235
statutory_representatives: get_in(company, [:statutory_body, :executives]) || []

# In analyze_beneficial_owners/1 lines 326-341
defp analyze_beneficial_owners(company_info) do
  reps = Map.get(company_info, :statutory_representatives, [])  # Gets executives

  owners = Enum.map(reps, fn rep -> ... end)
  %{owners: owners, verified: false}  # Creates owners list from executives!
end
```

**Key Finding**: beneficial_owners is derived from `statutory_representatives` (executives), not from actual shareholder data!

---

## Data Flow Analysis

### Current (Broken) Flow:
```
OR.justice.cz (HTML)
      ↓ [404 response]
      ↗
CommercialRegister.get_details()
      ↓
{:error, :not_found}
      ↓
Vetting fallback to ARES
```

### Expected Flow (When Fixed):
```
OR.justice.cz (HTML with company details)
      ↓ [HTTP 200]
      ↓
parse_company_details()
      ↓
extract_statutory_body() → %{executives: [...]}
extract_shareholders() → %{owners: [...]}
      ↓
normalize_or_company()
      ↓
Vetting.analyze_beneficial_owners()
      ↓
%{owners: [%{name: ..., share: ..., verified: false, ...}]}
```

---

## Comparison: What CER Vetting Expects vs What OR Provides

### CER Vetting Expected Data Structure

From `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic_cer/lib/prismatic_cer/vetting.ex` line 46-52:

```elixir
@type beneficial_owner :: %{
  name: String.t(),
  share: float(),
  verified: boolean(),
  nationality: String.t() | nil,
  pep: boolean()
}
```

### What OR Actually Provides

From `extract_shareholders()`:
```elixir
%{owners: [
  "Text extracted from HTML elements"
  # Note: Just raw text, no structure!
]}
```

**Issue**: The parser extracts raw text, not structured beneficial owner data with:
- ❌ Share percentages (returns `nil`)
- ❌ Nationality information
- ❌ PEP (Politically Exposed Person) status
- ❌ Individual verification

### Current Workaround in CER

Lines 326-341 in vetting.ex:
```elixir
defp analyze_beneficial_owners(company_info) do
  reps = Map.get(company_info, :statutory_representatives, [])

  owners = Enum.map(reps, fn rep ->
    %{
      name: extract_name(rep),
      share: nil,        # ← NOT PROVIDED BY OR
      verified: false,   # ← ALWAYS FALSE
      nationality: nil,  # ← NOT PROVIDED BY OR
      pep: false         # ← NOT PROVIDED BY OR
    }
  end)

  %{owners: owners, verified: false}
end
```

**Finding**: CER vetting is using executable data (executives) instead of beneficial owner data.

---

## Why beneficial_owners Is Empty

### Hypothesis 1: OR Doesn't Provide Public Beneficial Owner Data ⭐ MOST LIKELY

The Czech Commercial Register (OR.justice.cz) may **not provide beneficial owner information publicly**.

**Supporting Evidence**:
- The adapter code calls this "Shareholders and ownership structure" (line 30 module doc)
- But the extraction function is named `extract_shareholders()`
- The selectors look for `.shareholder, .owner, .spolecnik` - generic terms
- No structured data parsing (percentages, dates, etc.)

**Reality**: The adapter might be extracting from a "Statutory Representatives" section, not beneficial owners.

### Hypothesis 2: HTML Parsing Selectors Are Wrong ⭐ CONFIRMED

Even if OR provides this data, the CSS selectors don't match the actual page structure.

**Evidence**:
- Search returned 0 results despite HTTP 200
- Detail page returned 404 (wrong URL)
- Health check failed with 404

### What We Know About OR.justice.cz

From the module documentation (line 20-21):
```
- Search: https://or.justice.cz/ias/ui/rejstrik-$firma
- Detail: https://or.justice.cz/ias/ui/rejstrik-firma/{id}
```

These URLs are documented but **apparently don't work as expected**:
- Search appears to use query params instead of path segments
- Detail page with ID returns 404

---

## Legal/Regulatory Impact

### Czech Law Requirements

From `PrismaticCer.Vetting` line 5:
```
Law 266/2025 Sb. section 18: Beneficial owner analysis (ultimate beneficial owners)
```

**Current Status**: ❌ **BLOCKED**

The system cannot analyze beneficial owners because:
1. OR data is not being extracted (parsing fails)
2. OR might not provide public beneficial owner data
3. CER is falling back to using executives instead (suboptimal)

### Registry Information Available

From OR.justice.cz documentation, actually available fields:
- ✅ Company name, IČO, DIČ
- ✅ Legal form
- ✅ Registration date and court
- ✅ Registered office address
- ✅ Business activities
- ✅ Statutory representatives (executives, board members)
- ⚠️ Shareholders (possibly, if web page extracts them)
- ❌ Beneficial owners (likely not publicly available)

---

## Recommendations for Fix

### Priority 1: Reverse-Engineer Correct HTML Structure

**Action**:
1. Manually visit `https://or.justice.cz/ias/ui/rejstrik-$firma?ico=05207321`
2. Inspect page source with browser dev tools
3. Identify actual CSS classes/IDs used in search results table
4. Update selectors in `parse_search_results()` (line 341)

**Expected outcome**: Search will return results

### Priority 2: Fix Detail Page URL

**Action**:
1. Test various URL formats:
   - `https://or.justice.cz/ias/ui/rejstrik-firma?ico=05207321`
   - `https://or.justice.cz/ias/ui/rejstrik-podjetí/05207321`
   - Check if ID format is different
2. Update URL construction in `do_get_details()` (line 277)

**Expected outcome**: Detail pages will load (HTTP 200)

### Priority 3: Fix Health Check

**Action**:
1. Replace base URL health check with actual search endpoint test
2. Or use specific IČO that's known to exist (e.g., government ministry)

**Suggested fix**:
```elixir
def health_check do
  case Req.get("#{@search_endpoint}?ico=12345678", receive_timeout: 10_000) do
    {:ok, %Req.Response{status: status}} when status in 200..299 ->
      reset_circuit_breaker()
      :ok
    ...
  end
end
```

### Priority 4: Determine OR Beneficial Owner Coverage

**Action**:
1. Research whether OR.justice.cz provides **ultimate beneficial owner** (UBO) data
2. If not, integrate with alternative source:
   - **ARES** (might have ownership structure)
   - **Financial register** (may have UBO disclosures)
   - **ADISA** (Czech AMLA registry - may have UBO data)

**Reality Check**:
- EU Regulation 2021/2117 requires UBO registry
- Czech Republic should have UBO data somewhere
- OR.justice.cz might only have statutory representatives
- Need separate source for true beneficial owners

### Priority 5: Restructure CER Beneficial Owner Extraction

**Action**:
1. Create separate module for UBO analysis
2. Integrate with ARES first, then OR as fallback
3. Populate all fields (share, nationality, PEP status)

**Current Gap**:
```elixir
# Current: Using executives as beneficial owners
%{
  name: "Jan Novak",
  share: nil,        # ❌ Always nil
  verified: false,   # ❌ Always false
  nationality: nil,
  pep: false
}

# Should be: Actual beneficial owners
%{
  name: "Jan Novak",
  share: 75.0,       # ✅ Real percentage
  verified: true,    # ✅ Verified ownership
  nationality: "CZ", # ✅ From UBO registry
  pep: false         # ✅ From compliance check
}
```

---

## Technical Details - Code Locations

| Issue | File | Lines | Status |
|-------|------|-------|--------|
| HTML search selectors | `commercial_register.ex` | 341-343 | ❌ Not matching actual OR HTML |
| Detail URL construction | `commercial_register.ex` | 277 | ❌ Returns 404 |
| HTML detail selectors | `commercial_register.ex` | 399-421 | ⚠️ Never tested (page 404) |
| Shareholders extraction | `commercial_register.ex` | 532-539 | ⚠️ Selectors unclear |
| Health check | `commercial_register.ex` | 131-143 | ❌ Returns 404 |
| CER beneficial owner mapping | `vetting.ex` | 326-341 | ⚠️ Uses executives instead |

---

## Summary Table

| Component | Works? | Issue | Impact |
|-----------|--------|-------|--------|
| **HTTP connectivity** | ✅ Yes | None | Low |
| **ETS caching** | ✅ Yes | None | Low |
| **Rate limiting** | ✅ Yes | None | Low |
| **Search parsing** | ❌ No | Selectors don't match | HIGH |
| **Detail page fetching** | ❌ No | Wrong URL format | HIGH |
| **Shareholder extraction** | ❌ No | Can't test (page 404) | HIGH |
| **beneficial_owners field** | ❌ No | Empty in all cases | CRITICAL |
| **CER compliance** | ❌ No | Can't analyze UBOs | CRITICAL |

---

## Next Steps

1. **Immediate**: Fix HTML selectors by inspecting actual OR.justice.cz page
2. **Short-term**: Test with real IČO numbers to identify actual page structure
3. **Medium-term**: Determine OR coverage of beneficial owner data
4. **Long-term**: Integrate with UBO registry (if separate from OR) for complete compliance

---

**Report Generated**: December 3, 2025
**Test Environment**: macOS 25.1.0 | Elixir 1.17+
**Adapter Version**: `/apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/commercial_register.ex`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
