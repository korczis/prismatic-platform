#!/bin/bash
# Test script to verify domain boundary closure for Prismatic Perimeter
# This ensures the web layer doesn't directly access Repo/Ecto.Multi or repositories

set -euo pipefail

echo "=== Domain Boundary Regression Test ==="
echo

# Test 1: No Repo usage in web layer (except health check)
echo -n "Test 1: No Repo in web controllers/discovery... "
if rg -q "\\bRepo\\b" apps/prismatic_perimeter_web/lib/perimeter_web/controllers apps/prismatic_perimeter_web/lib/perimeter_web/discovery 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Found Repo usage in web layer:"
  rg "\\bRepo\\b" apps/prismatic_perimeter_web/lib/perimeter_web/controllers apps/prismatic_perimeter_web/lib/perimeter_web/discovery
  exit 1
else
  echo "✅ PASS"
fi

# Test 2: No Ecto.Multi in web layer
echo -n "Test 2: No Ecto.Multi in web layer... "
if rg -q "Ecto\\.Multi" apps/prismatic_perimeter_web/lib/perimeter_web 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Found Ecto.Multi usage in web layer:"
  rg "Ecto\\.Multi" apps/prismatic_perimeter_web/lib/perimeter_web
  exit 1
else
  echo "✅ PASS"
fi

# Test 3: No pending defaults in domain schemas
echo -n "Test 3: No 'pending' defaults in schemas... "
if rg -q 'default:\s*"pending"' apps/prismatic/lib/prismatic/perimeter 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Found pending default:"
  rg 'default:\s*"pending"' apps/prismatic/lib/prismatic/perimeter
  exit 1
else
  echo "✅ PASS"
fi

# Test 4: No confidence 1.0 defaults
echo -n "Test 4: No confidence 1.0 defaults... "
if rg -q 'field\(:confidence.*default:\s*1\.0' apps/prismatic/lib/prismatic/perimeter 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Found confidence default 1.0:"
  rg 'field\(:confidence.*default:\s*1\.0' apps/prismatic/lib/prismatic/perimeter
  exit 1
else
  echo "✅ PASS"
fi

# Test 5: Domain service exists
echo -n "Test 5: Domain service entry point exists... "
if [ ! -f "apps/prismatic/lib/prismatic/perimeter/discovery_service.ex" ]; then
  echo "❌ FAIL"
  echo "  Missing domain service file"
  exit 1
else
  echo "✅ PASS"
fi

# Test 6: Repository in domain layer
echo -n "Test 6: Repository in domain layer... "
if [ ! -f "apps/prismatic/lib/prismatic/perimeter/discovery_repository.ex" ]; then
  echo "❌ FAIL"
  echo "  Repository not in domain layer"
  exit 1
else
  echo "✅ PASS"
fi

# Test 7: No repository in web layer
echo -n "Test 7: No repository files in web layer... "
if ls apps/prismatic_perimeter_web/lib/perimeter_web/discovery/repository.ex 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Found repository in web layer"
  exit 1
else
  echo "✅ PASS"
fi

# Test 8: Orchestrator uses service
echo -n "Test 8: Orchestrator uses domain service... "
if ! rg -q "Prismatic.Perimeter.DiscoveryService" apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex 2>/dev/null; then
  echo "❌ FAIL"
  echo "  Orchestrator doesn't use domain service"
  exit 1
else
  echo "✅ PASS"
fi

echo
echo "=== All Tests Passed ✅ ==="
echo "Domain boundary is properly closed!"