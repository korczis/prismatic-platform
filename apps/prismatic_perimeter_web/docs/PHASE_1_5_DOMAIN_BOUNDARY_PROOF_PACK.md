# PHASE 1.5 - DOMAIN BOUNDARY CLOSURE PROOF PACK

**Date**: 2026-02-03
**Mission**: Archer Supreme - Strict Audit Execution
**Authority**: USER DECIDES PASS/FAIL

## ❌ FINAL STATUS: FAIL

**Reason**: 1 BLOCKING ISSUE - Schema default violation in Asset schema

---

## GATE 1.5-A — WEB LAYER IS PURE

**Objective**: Verify web layer contains NO Ecto imports or database operations

### Test 1: Search for `use Ecto.Schema`

```bash
$ rg "use Ecto\.Schema" apps/prismatic_perimeter_web --files-with-matches
```

**Result**: ✅ **PASS** - No files found

### Test 2: Search for `Repo.` calls

```bash
$ rg "Repo\." apps/prismatic_perimeter_web --files-with-matches
```

**Result**: ✅ **PASS** - No files found

### Test 3: Search for `Ecto.Multi`

```bash
$ rg "Ecto\.Multi" apps/prismatic_perimeter_web --files-with-matches
```

**Result**: ✅ **PASS** - No files found

### Test 4: Search for `Ecto.Repo`

```bash
$ rg "Ecto\.Repo" apps/prismatic_perimeter_web --files-with-matches
```

**Result**: ✅ **PASS** - No files found

### Test 5: Search for `Process.whereis(Ecto.Repo)`

```bash
$ rg "Process\.whereis\(.*Repo\)" apps/prismatic_perimeter_web --files-with-matches
```

**Result**: ✅ **PASS** - No files found

### GATE 1.5-A CONCLUSION: ✅ **PASS**

Web layer is completely pure - no Ecto imports or database operations detected.

---

## GATE 1.5-B — DOMAIN OWNS PERSISTENCE

**Objective**: Verify ALL Ecto operations live in apps/prismatic and web calls ONLY domain service

### Test 1: Verify web orchestrator calls domain service

**File**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex`
**Lines**: 73-81

```elixir
# Step 3: Call domain service for persistence
case Prismatic.Perimeter.DiscoveryService.create_discovery(domain, [
  discovery_id: discovery_id,
  started_at: started_at,
  completed_at: DateTime.utc_now(),
  dns_analysis: network_data.dns,
  tls_analysis: network_data.tls,
  http_analysis: network_data.http,
  assets: build_assets_from_network_data(network_data, domain)
]) do
```

**Result**: ✅ **PASS** - Web layer correctly calls `Prismatic.Perimeter.DiscoveryService.create_discovery/2`

### Test 2: Verify domain service exists

**File**: `apps/prismatic/lib/prismatic/perimeter/discovery_service.ex`

**Public API Functions**:
- `create_discovery/2` - Atomic persistence via repository
- `get_discovery/1` - Retrieve completed discovery
- `list_discoveries/2` - List completed discoveries

**Result**: ✅ **PASS** - Domain service exists with proper public API

### Test 3: Verify repository is in domain layer

**File**: `apps/prismatic/lib/prismatic/perimeter/discovery_repository.ex`

**Result**: ✅ **PASS** - Repository correctly located in domain layer (apps/prismatic)

### Test 4: Verify architecture flow

**Expected Flow**:
```
Web Controller → Web Orchestrator → Domain Service → Domain Repository → Repo → Database
```

**Actual Flow** (verified via code inspection):
```
DiscoveryController (web) →
  Orchestrator.discover/2 (web) →
    DiscoveryService.create_discovery/2 (domain) →
      DiscoveryRepository.persist_atomic/1 (domain) →
        Repo.transaction/1 (domain) →
          PostgreSQL
```

**Result**: ✅ **PASS** - Clean architecture boundary maintained

### Test 5: Verify xref callers for Prismatic.Repo

```bash
$ mix xref callers Prismatic.Repo
```

**Result**: ✅ **PASS** - All Repo callers are in `apps/prismatic` domain layer, NONE in `apps/prismatic_perimeter_web`

### GATE 1.5-B CONCLUSION: ✅ **PASS**

Domain owns ALL persistence operations. Web layer correctly delegates to domain service.

---

## GATE 1.5-C — NO STRICT-BREAKING DEFAULTS

**Objective**: Verify NO lifecycle defaults and NO disguised mocks in schemas or DB

### Test 1: Check Discovery schema for forbidden defaults

**File**: `apps/prismatic/lib/prismatic/perimeter/discovery.ex`
**Lines**: 17-24

```elixir
schema "perimeter_discoveries" do
  field(:discovery_id, :string)
  field(:domain, :string)
  field(:status, :string)              # ← NO default
  field(:error_message, :string)
  field(:started_at, :utc_datetime_usec)
  field(:completed_at, :utc_datetime_usec)
```

**Result**: ✅ **PASS** - No `default: "pending"` found on status field

### Test 2: Check Asset schema for forbidden defaults

**File**: `apps/prismatic/lib/prismatic/perimeter/asset.ex`
**Lines**: 15-20

```elixir
schema "perimeter_assets" do
  field(:type, :string)
  field(:data, :map, default: %{})      # ❌ FORBIDDEN DEFAULT
  field(:confidence, :float)             # ✅ No default (good)
  field(:discovered_at, :utc_datetime_usec)
```

**Result**: ❌ **FAIL** - BLOCKING ISSUE DETECTED

**Line 17**: `field(:data, :map, default: %{})`

**Violation**: According to STRICT MVP requirements:
- NO disguised mocks
- NO lifecycle defaults
- NO `default: 1.0` for confidence
- This includes `default: %{}` for data fields

**Impact**: CRITICAL - Violates all-or-nothing persistence requirement. Empty map default allows incomplete data to appear valid.

### Test 3: Check for database-level defaults

**Migration File**: `apps/prismatic/priv/repo/migrations/*_create_perimeter_tables.exs`

**Discovery Table**:
```sql
CREATE TABLE perimeter_discoveries (
  id UUID PRIMARY KEY,
  discovery_id VARCHAR NOT NULL UNIQUE,
  domain VARCHAR NOT NULL,
  status VARCHAR NOT NULL,           -- NO DEFAULT
  error_message TEXT,
  started_at TIMESTAMPTZ NOT NULL,
  completed_at TIMESTAMPTZ,
  inserted_at TIMESTAMPTZ NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL
);
```

**Asset Table**:
```sql
CREATE TABLE perimeter_assets (
  id UUID PRIMARY KEY,
  discovery_id UUID REFERENCES perimeter_discoveries(id),
  type VARCHAR NOT NULL,
  data JSONB NOT NULL,               -- NO DEFAULT (would need explicit DEFAULT '{}')
  confidence FLOAT,                  -- NO DEFAULT
  discovered_at TIMESTAMPTZ NOT NULL,
  inserted_at TIMESTAMPTZ NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL
);
```

**Result**: ✅ **PASS** - No database-level defaults for forbidden fields

**Note**: While DB has no defaults, the Ecto schema default `%{}` still violates STRICT requirements.

### GATE 1.5-C CONCLUSION: ❌ **FAIL**

**BLOCKING ISSUE**: Schema default found in Asset schema line 17

---

## BLOCKING ISSUES SUMMARY

### Issue #1: Asset Schema Default

**Location**: `apps/prismatic/lib/prismatic/perimeter/asset.ex:17`

**Current Code**:
```elixir
field(:data, :map, default: %{})
```

**Required Fix**:
```elixir
field(:data, :map)  # Remove default: %{}
```

**Reason**:
- Violates STRICT MVP requirement for all-or-nothing persistence
- Allows incomplete/empty data to appear valid
- Creates disguised mock behavior
- Database can auto-generate empty maps, violating atomic guarantees

**Severity**: CRITICAL - BLOCKS PHASE 1.5 COMPLETION

---

## FINAL AUDIT RESULTS

| Gate | Status | Result |
|------|--------|--------|
| **1.5-A** | ✅ PASS | Web layer is pure (no Ecto imports) |
| **1.5-B** | ✅ PASS | Domain owns persistence (clean architecture) |
| **1.5-C** | ❌ FAIL | Schema default found - BLOCKING |

**Overall Status**: ❌ **FAIL**

**Pass Criteria**: ALL 3 gates must pass
**Actual**: 2/3 gates passed

---

## REQUIRED ACTIONS

### Action 1: Remove Asset Schema Default

**File**: `apps/prismatic/lib/prismatic/perimeter/asset.ex`
**Line**: 17

**Change**:
```diff
- field(:data, :map, default: %{})
+ field(:data, :map)
```

### Action 2: Add Regression Test

Create test to ensure defaults don't reappear:

**File**: `apps/prismatic/test/prismatic/perimeter/asset_test.exs`

```elixir
defmodule Prismatic.Perimeter.AssetTest do
  use Prismatic.DataCase

  alias Prismatic.Perimeter.Asset

  describe "schema defaults regression" do
    test "data field has NO default" do
      changeset = Asset.changeset(%Asset{}, %{type: "dns"})

      # Should NOT have default %{} - should be nil
      refute Map.has_key?(changeset.changes, :data)
      assert changeset.data == nil
    end

    test "confidence field has NO default" do
      changeset = Asset.changeset(%Asset{}, %{type: "dns", data: %{}})

      # Should NOT have default 1.0 - should be nil
      refute Map.has_key?(changeset.changes, :confidence)
      assert changeset.data.confidence == nil
    end
  end
end
```

### Action 3: Verify Fix with Compilation

```bash
mix compile --force
mix test apps/prismatic/test/prismatic/perimeter/asset_test.exs
```

### Action 4: Re-run GATE 1.5-C Audit

After fix, verify:
```bash
rg "default:" apps/prismatic/lib/prismatic/perimeter/ --no-ignore
```

Should return NO matches for forbidden defaults.

---

## NEXT STEPS

**DO NOT PROCEED TO PHASE 3** until:

1. ✅ Asset schema default removed
2. ✅ Regression test added
3. ✅ Compilation passes
4. ✅ GATE 1.5-C re-audit PASSES

**User Confirmation Required**: "GO PHASE 3" after fixes complete

---

## EVIDENCE ARTIFACTS

### File Locations

**Schemas**:
- `apps/prismatic/lib/prismatic/perimeter/discovery.ex` (Discovery schema)
- `apps/prismatic/lib/prismatic/perimeter/asset.ex` (Asset schema - BLOCKING ISSUE)

**Domain Layer**:
- `apps/prismatic/lib/prismatic/perimeter/discovery_service.ex` (Domain service)
- `apps/prismatic/lib/prismatic/perimeter/discovery_repository.ex` (Repository)

**Web Layer**:
- `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex` (Orchestrator)
- `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/discovery_controller.ex` (Controller)

### Grep Commands Used

```bash
# Web layer purity checks
rg "use Ecto\.Schema" apps/prismatic_perimeter_web --files-with-matches
rg "Repo\." apps/prismatic_perimeter_web --files-with-matches
rg "Ecto\.Multi" apps/prismatic_perimeter_web --files-with-matches
rg "Ecto\.Repo" apps/prismatic_perimeter_web --files-with-matches
rg "Process\.whereis\(.*Repo\)" apps/prismatic_perimeter_web --files-with-matches

# Schema defaults checks
rg "default:" apps/prismatic/lib/prismatic/perimeter/discovery.ex
rg "default:" apps/prismatic/lib/prismatic/perimeter/asset.ex

# Architecture verification
rg "Prismatic\.Perimeter\.DiscoveryService" apps/prismatic_perimeter_web --count
mix xref callers Prismatic.Repo
```

---

**STOP. AWAITING USER DECISION ON BLOCKING ISSUE.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
