#!/bin/bash
set -euo pipefail

# Test script to demonstrate authenticated smoke testing
# This script seeds a test user and tests login flow

set -Eeuo pipefail

echo "🧪 HAWKEYE Authenticated Smoke Test Demo"
echo "========================================="
echo ""

# Step 1: Seed the test user
echo "Step 1: Seeding smoke test user..."
echo "Running: mix hawkeye.seed_smoke_user"
echo ""
mix hawkeye.seed_smoke_user
echo ""

# Step 2: Show what an authenticated test would do
echo "Step 2: Authenticated test would perform:"
echo "  • POST /login with smoke@hawkeye.test credentials"
echo "  • Verify redirect to /dashboard (302/303 status)"
echo "  • Check Location header points to /dashboard"
echo ""

# Step 3: Show the credentials for manual testing
echo "Step 3: Test credentials created:"
echo "  Email:    smoke@hawkeye.test"
echo "  Password: SmokeTest123!"
echo ""
echo "You can now:"
echo "  1. Start the server: mix phx.server"
echo "  2. Run smoke test: SEED=1 ./scripts/hawkeye/smoke-4001.sh"
echo "  3. Or manually test login at http://localhost:4001/login"
echo ""
echo "✅ Demo complete!"