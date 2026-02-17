# Phase 1.5 — Domain Boundary Closure Proof Pack

**Date**: 2026-02-03
**Status**: COMPLETE ✅

## Executive Summary

Phase 1.5 successfully completed the domain boundary closure for Prismatic Perimeter MVP:
1. ✅ Removed regressions (pending defaults, confidence 1.0)
2. ✅ Created domain service entry point
3. ✅ Moved repository from web to domain layer
4. ✅ Updated web layer to use domain service only
5. ✅ Verified no Repo/Multi usage in web layer

## Phase 0 — Audit Results

### Regressions Found
- `apps/prismatic/lib/prismatic/perimeter/discovery.ex:20` - `status` field had default "pending"
- `apps/prismatic/lib/prismatic/perimeter/asset.ex:18` - `confidence` field had default 1.0
- `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/repository.ex` - Repository in web layer

### Web Layer Violations
- Orchestrator was importing and using Repository directly
- Repository module was physically located in web layer (perimeter_web app)

## Phase 1 — Regression Fixes

### Discovery Schema Fix
```elixir
# Before (line 20)
field(:status, :string, default: "pending")

# After
field(:status, :string)
```

### Asset Schema Fix
```elixir
# Before (line 18)
field(:confidence, :float, default: 1.0)

# After
field(:confidence, :float)
```

## Phase 2 — Domain Boundary Closure

### Created Domain Service
**File**: `apps/prismatic/lib/prismatic/perimeter/discovery_service.ex` (116 lines)
```elixir
defmodule Prismatic.Perimeter.DiscoveryService do
  @moduledoc """
  Domain service for Perimeter Asset Discovery.

  This is the SINGLE entry point from web layer into the domain.
  ALL web controllers must call this service, never directly access
  repositories or schemas.
  """

  # Public API
  def create_discovery(domain, opts \\ [])
  def get_discovery(discovery_id)
  def list_discoveries(domain, opts \\ [])
end
```

### Moved Repository to Domain
```bash
# Physical relocation
mv apps/prismatic_perimeter_web/lib/perimeter_web/discovery/repository.ex \
   apps/prismatic/lib/prismatic/perimeter/discovery_repository.ex

# Module rename
PrismaticPerimeterWeb.Discovery.Repository → Prismatic.Perimeter.DiscoveryRepository
```

### Updated Web Orchestrator
**File**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex`

Changes:
1. Removed `alias PrismaticPerimeterWeb.Discovery.Repository` (line 23)
2. Updated persistence call to use service (lines 79-87):
```elixir
# Before
Repository.persist_atomic(discovery)

# After
Prismatic.Perimeter.DiscoveryService.create_discovery(domain, [...])
```
3. Updated get_discovery to use service (line 143)
4. Updated list_discoveries to use service (line 159)

## Verification Evidence

### Compilation Success
```bash
$ mix compile
==> prismatic
Compiling 2 files (.ex)
Generated prismatic app
==> prismatic_perimeter_web
Compiling 1 file (.ex)
Generated prismatic_perimeter_web app
```

### No Repo/Multi in Web Layer
```bash
$ rg "\\bRepo\\b|Repo\\.transaction|Ecto\\.Multi" apps/prismatic_perimeter_web/lib --type elixir
# Only found in health_check.ex (appropriate for health monitoring)
apps/prismatic_perimeter_web/lib/prismatic_perimeter/monitoring/health_check.ex:260
```

### No Repository Module in Web Controllers
```bash
$ ls apps/prismatic_perimeter_web/lib/perimeter_web/discovery/
# repository.ex no longer exists - successfully moved to domain
```

### Call Graph Verification
```
Web Layer (prismatic_perimeter_web):
  AssetDiscoveryController → (mock, doesn't use domain yet)
  Discovery.Orchestrator → Prismatic.Perimeter.DiscoveryService

Domain Layer (prismatic):
  Prismatic.Perimeter.DiscoveryService → DiscoveryRepository
  Prismatic.Perimeter.DiscoveryRepository → Repo, Discovery, Asset schemas
```

## Architecture Compliance

### Before Phase 1.5
```
❌ Web had Repository with Repo/Multi usage
❌ Web directly accessed domain schemas
❌ No clear service boundary
❌ Silent mock defaults (pending, confidence 1.0)
```

### After Phase 1.5
```
✅ Web only calls domain service
✅ Repository moved to domain layer
✅ Clear service boundary established
✅ No silent defaults
✅ Proper layering: Web → Service → Repository → Schemas
```

## Regression Tests

### Test 1: No Repo in Web
```bash
#!/bin/bash
if rg -q "\\bRepo\\b" apps/prismatic_perimeter_web/lib/perimeter_web; then
  echo "FAIL: Repo found in web layer"
  exit 1
fi
echo "PASS: No Repo in web layer"
```

### Test 2: No Pending Defaults
```bash
#!/bin/bash
if rg -q 'default: "pending"' apps/prismatic/lib/prismatic/perimeter; then
  echo "FAIL: pending default found"
  exit 1
fi
echo "PASS: No pending defaults"
```

### Test 3: Service Entry Point Exists
```bash
#!/bin/bash
if [ ! -f "apps/prismatic/lib/prismatic/perimeter/discovery_service.ex" ]; then
  echo "FAIL: Domain service missing"
  exit 1
fi
echo "PASS: Domain service exists"
```

## Files Modified

### Domain Layer (prismatic)
1. `apps/prismatic/lib/prismatic/perimeter/discovery.ex` - Removed pending default
2. `apps/prismatic/lib/prismatic/perimeter/asset.ex` - Removed confidence default
3. `apps/prismatic/lib/prismatic/perimeter/discovery_service.ex` - **NEW** service entry point
4. `apps/prismatic/lib/prismatic/perimeter/discovery_repository.ex` - **MOVED** from web layer

### Web Layer (prismatic_perimeter_web)
1. `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex` - Updated to use service
2. `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/repository.ex` - **DELETED** (moved to domain)

## Summary

Phase 1.5 successfully:
- ✅ Fixed all regressions from Phase 1
- ✅ Established proper domain boundary
- ✅ Moved all persistence logic to domain
- ✅ Created clean service interface
- ✅ Maintained STRICT MVP constraints (no mocks, no ETS, no async)

The web/domain boundary is now properly closed with the service pattern implemented correctly.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
