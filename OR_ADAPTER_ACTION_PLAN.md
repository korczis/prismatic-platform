# Commercial Register (OR) Adapter - Action Plan

**Priority**: CRITICAL
**Blocking Issue**: CER beneficial_owners functionality
**Effort Estimate**: 4-6 hours
**Dependencies**: None

---

## Issue Summary

The Commercial Register adapter successfully connects to OR.justice.cz but **fails to extract any data** due to:

1. **HTML parsing failure** - CSS selectors don't match actual page structure
2. **Wrong URL formats** - Detail page construction returns 404
3. **beneficial_owners field empty** - Never populated in search or detail results
4. **CER vetting blocked** - Can't analyze beneficial owners per Law 266/2025 Sb.

**Impact**: CER screening cannot determine ownership structure, violating Czech critical infrastructure protection requirements.

---

## Action Items

### Phase 1: Reverse-Engineer Current Page Structure (1-2 hours)

#### Step 1.1: Inspect OR.justice.cz Live

```bash
# Open in browser and inspect:
https://or.justice.cz/ias/ui/rejstrik-$firma?ico=05207321

# Or search by name:
https://or.justice.cz/ias/ui/rejstrik-$firma?subjektNazev=ACME
```

**Tasks**:
- [ ] Visit search page in browser
- [ ] Open DevTools (F12)
- [ ] Right-click on company name in results → Inspect Element
- [ ] Note the actual CSS classes/IDs used
  - Look for table classes (not `.company-results`, `.search-results`)
  - Look for row/cell selectors (not `tr.company-row`)
- [ ] Copy the actual HTML structure

#### Step 1.2: Inspect Detail Page

```bash
# Try various URL formats:
# 1. With query param
https://or.justice.cz/ias/ui/rejstrik-firma?ico=05207321

# 2. Direct ID (current implementation)
https://or.justice.cz/ias/ui/rejstrik-firma/05207321

# 3. Alternative paths
https://or.justice.cz/ias/ui/rejstrik-podjetí/05207321
```

**Tasks**:
- [ ] Find which URL format works
- [ ] Inspect the page structure for company details
- [ ] Find selectors for:
  - Company name
  - IČO/DIČ
  - Legal form
  - Registered office
  - **Statutory body (executives)**
  - **Shareholders/beneficial owners** (if exists)

#### Step 1.3: Document Real Selectors

Create test file: `/Users/linhnguyen/dev/prismatic-platform/OR_SELECTORS_FOUND.txt`

```
SEARCH PAGE SELECTORS:
- Results table: [actual selector found]
- Company name cell: [actual selector]
- ICO cell: [actual selector]
- Legal form cell: [actual selector]
- Company link: [actual selector]

DETAIL PAGE:
- URL format that works: [actual URL]
- Company name: [actual selector]
- ICO: [actual selector]
- Statutory body section: [actual selector]
  - Executive name: [actual selector]
  - Title: [actual selector]
- Shareholders section: [actual selector]
  - Owner name: [actual selector]
  - Share %: [actual selector]
  - Notes: [actual notes]
```

---

### Phase 2: Determine Data Availability (30 minutes)

#### Step 2.1: Research OR Coverage

**Question**: Does OR.justice.cz actually provide beneficial owner data?

**Research tasks**:
- [ ] Check OR.justice.cz FAQ/documentation
- [ ] Search for "OR ultimate beneficial owner" OR "OR UBO"
- [ ] Check if shares/percentages are shown
- [ ] Check if PEP information is available
- [ ] Check if nationality is shown

**Expected findings**:
- Likely: OR provides statutory representatives only
- Unlikely: OR provides beneficial owner percentages
- Unlikely: OR provides PEP/nationality info

#### Step 2.2: Identify Alternative Sources

If OR doesn't provide beneficial owners:

**Option A: ARES (Czech business registry)**
- File: `PrismaticOsintSources.Adapters.Czech.Ares`
- Check if includes ownership structure
- Check fields available

**Option B: Financial statements**
- Check if ownership disclosed in annual reports
- Research availability

**Option C: ADISA**
- Czech AML registry
- May have UBO disclosures
- Would need separate adapter

**Decision point**: Pick source that has:
- ✅ Ownership percentages
- ✅ Beneficial owner names
- ✅ Regular updates

---

### Phase 3: Fix HTML Parser (2-3 hours)

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/commercial_register.ex`

#### Step 3.1: Fix Search Selectors

**Current (broken) - Line 341**:
```elixir
document
|> Floki.find(
  "table.company-results tbody tr, table.search-results tbody tr, tr.company-row"
)
```

**Action**: Replace with actual selectors found in Phase 1

**Example fix**:
```elixir
document
|> Floki.find("table.rejstrik tbody tr, tr[data-ico]")
```

**Validation**: Run search again, should return >0 results

#### Step 3.2: Fix Detail Page URL

**Current (broken) - Line 277**:
```elixir
detail_url = "#{@base_url}/rejstrik-firma/#{URI.encode(company_id)}"
```

**Action**: Update with correct URL format from Phase 1

**Example fix** (if query param is needed):
```elixir
defp do_get_details(company_id) do
  detail_url = "#{@base_url}/rejstrik-firma?ico=#{URI.encode(company_id)}"
  # ... rest of function
end
```

**Validation**: Detail fetch should return HTTP 200

#### Step 3.3: Fix Detail Page Selectors

**Current - Line 399-421**:
```elixir
details = %{
  company_id: company_id,
  company_name:
    extract_text(document, ".company-name, .detail-name, h1.name") || "Unknown Company",
  ico: extract_text(document, ".ico, .company-ico, td.ico"),
  # ... etc
}
```

**Action**: Update all selectors with ones found in Phase 1

**Priority selectors to fix**:
- [ ] Company name
- [ ] IČO extraction
- [ ] DIČ extraction
- [ ] Registered office
- [ ] Statutory body section (`extract_statutory_body`)
- [ ] Shareholders section (`extract_shareholders`)

#### Step 3.4: Fix Health Check

**Current (broken) - Line 131**:
```elixir
def health_check do
  case Req.get(@base_url, receive_timeout: 10_000) do
```

**Better approach**: Test actual search functionality

```elixir
def health_check do
  # Use a known valid IČO (e.g., government entity)
  case Req.get("#{@search_endpoint}",
    params: [{"ico", "00007064"}],  # Known ministry
    receive_timeout: 10_000) do
    {:ok, %Req.Response{status: status}} when status in 200..299 ->
      reset_circuit_breaker()
      :ok
    {:ok, %Req.Response{status: status}} ->
      {:error, {:http_error, status}}
    {:error, reason} ->
      {:error, reason}
  end
end
```

---

### Phase 4: Handle Beneficial Owners (1-2 hours)

#### Step 4.1: Determine OR Shareholder Coverage

**After detail page parsing works**, check:
- [ ] Does extracted shareholders data include percentages?
- [ ] Does it include individual names?
- [ ] Is there any beneficial owner notation?

**If YES**: Update CER vetting to use actual shareholder data

**If NO**: Plan integration with alternative source

#### Step 4.2: Update CER beneficial_owners Extraction

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic_cer/lib/prismatic_cer/vetting.ex`

**Current problem - Line 326**:
```elixir
defp analyze_beneficial_owners(company_info) do
  reps = Map.get(company_info, :statutory_representatives, [])  # ← Using executives!

  owners = Enum.map(reps, fn rep ->
    %{
      name: extract_name(rep),
      share: nil,        # ← Always nil!
      verified: false,   # ← Always false!
      nationality: nil,
      pep: false
    }
  end)
```

**Fix Option A**: Use OR shareholders if available
```elixir
defp analyze_beneficial_owners(company_info) do
  # Try to get actual shareholders from OR
  shareholders = Map.get(company_info, :shareholders, %{})
  owners = Map.get(shareholders, :owners, [])

  # If no shareholders, fall back to executives with unknown shares
  owners = if Enum.empty?(owners) do
    reps = Map.get(company_info, :statutory_representatives, [])
    Enum.map(reps, fn rep ->
      %{
        name: extract_name(rep),
        share: nil,
        verified: false,
        nationality: nil,
        pep: false
      }
    end)
  else
    owners  # Use actual shareholders
  end

  %{owners: owners, verified: !Enum.empty?(owners)}
end
```

**Fix Option B**: Parse owner data from OR shareholders
```elixir
defp parse_shareholder_data(shareholder_text) do
  # Example: "Jan Novak (75%)"
  case Regex.run(~r/(.+?)\s*\((\d+(?:,\d+)?)\s*%\)/, shareholder_text) do
    [_, name, share_str] ->
      {String.trim(name), String.to_float(String.replace(share_str, ",", "."))}
    _ ->
      {shareholder_text, nil}
  end
end
```

---

### Phase 5: Test & Validation (1 hour)

#### Step 5.1: Run Updated Tests

```bash
cd /Users/linhnguyen/dev/prismatic-platform
mix test_or  # Should show successful parsing
```

**Expected output**:
```
✓ Search successful
  Found 1 company(ies)

✓ Detail fetch successful
  - company_name: [actual name]
  - ico: 05207321
  - statutory_body: [executives]
  - shareholders: [owners with percentages]

✓ Health check passed
```

#### Step 5.2: Test CER Integration

```bash
cd /Users/linhnguyen/dev/prismatic-platform/apps/prismatic_cer
mix test
```

**Verify**:
- [ ] `test_beneficial_owners_extraction` passes
- [ ] `test_vetting_with_or_data` passes
- [ ] `test_statutory_vs_beneficial` passes

#### Step 5.3: Test with Real Czech Companies

**Find a known Czech company**:
- Check ARES registry for a real company
- Get its IČO
- Test adapter and CER vetting
- Verify beneficial owners are extracted

**Example test companies**:
- Government ministries (known ICOs)
- Listed companies (publicly available data)
- Well-known Czech companies

---

## Testing Code Template

Create test file: `/Users/linhnguyen/dev/prismatic-platform/test_or_detailed.exs`

```elixir
defmodule ORAdapterTest do
  use ExUnit.Case
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  test "search by ico returns results with proper structure" do
    {:ok, results} = CommercialRegister.search_by_ico("05207321")

    assert length(results) > 0
    [result | _] = results

    assert result.source == :czech_or
    assert Map.has_key?(result.data, :company_name)
    assert Map.has_key?(result.data, :ico)
    assert Map.has_key?(result.data, :legal_form)
  end

  test "detail fetch returns company info with shareholders" do
    {:ok, details} = CommercialRegister.get_details("05207321")

    assert is_map(details)
    assert details.company_name != nil
    assert details.ico == "05207321"
    assert Map.has_key?(details, :shareholders)
  end

  test "shareholders extracted with names and percentages" do
    {:ok, details} = CommercialRegister.get_details("05207321")

    shareholders = details.shareholders
    assert is_list(shareholders.owners)

    # At least one owner should have percentage if data exists
    owners_with_share = Enum.filter(shareholders.owners, & &1.share != nil)
    assert length(owners_with_share) > 0 or length(shareholders.owners) == 0
  end

  test "health check passes" do
    assert :ok == CommercialRegister.health_check()
  end
end
```

---

## Definition of Done

✅ Task is complete when ALL of these pass:

- [ ] HTML selectors match actual OR.justice.cz page structure
- [ ] `search_by_ico("05207321")` returns >0 results
- [ ] `get_details("05207321")` returns HTTP 200 and extracts company data
- [ ] `extract_shareholders()` extracts owner information (names at minimum)
- [ ] Health check passes consistently
- [ ] `PrismaticCer.Vetting.vet_supplier()` returns non-empty beneficial_owners list
- [ ] CER vetting tests pass with >0 beneficial owners
- [ ] All adapter tests pass (`mix test`)
- [ ] No compilation warnings introduced
- [ ] Manual test with real Czech company succeeds

---

## Rollback Plan

If new selectors break existing functionality:

1. Save current working code: `git stash`
2. Create feature branch: `git checkout -b fix/or-adapter-selectors`
3. Test each change independently
4. Keep previous selectors as fallback alternatives:

```elixir
# Try new selectors first, fallback to old ones
document
|> Floki.find("actual.new.selector")  # New
|> case do
  [] -> Floki.find(document, "old.fallback.selector")  # Fallback
  results -> results
end
```

---

## Success Metrics

| Metric | Current | Target |
|--------|---------|--------|
| Search result count | 0 | >0 |
| Detail page fetch success | 0% | 100% |
| beneficial_owners populated | 0% | >50% (if available) |
| CER compliance coverage | 0% | 100% |
| Adapter tests passing | ⚠️ Partial | ✅ All |

---

## Time Breakdown

| Phase | Task | Estimate |
|-------|------|----------|
| 1 | Reverse-engineer page | 1.5 hours |
| 2 | Research coverage | 0.5 hours |
| 3 | Fix parsing | 2.5 hours |
| 4 | Handle beneficial owners | 1.5 hours |
| 5 | Testing & validation | 1 hour |
| **Total** | | **7 hours** |

---

**Next action**: Start Phase 1 - Reverse-engineer OR.justice.cz page structure by inspecting live site

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
