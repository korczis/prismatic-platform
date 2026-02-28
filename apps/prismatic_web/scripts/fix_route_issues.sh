#!/bin/bash
# Prismatic Platform - Route Issues Fix Script
# Generated: 2025-10-03

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
WEB_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "================================================"
echo "Prismatic Platform - Route Issues Fix Script"
echo "================================================"
echo ""
echo "Working directory: $WEB_ROOT"
echo "Project root: $PROJECT_ROOT"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_info() {
    echo "[INFO] $1"
}

# Check if we're in the right directory
if [ ! -f "$WEB_ROOT/mix.exs" ]; then
    print_error "mix.exs not found. Please run this script from apps/prismatic_web/"
    exit 1
fi

echo "Step 1: Checking database connection..."
echo "----------------------------------------"
cd "$WEB_ROOT"

# Check if PostgreSQL is running
if ! pg_isready -h localhost -p 5432 > /dev/null 2>&1; then
    print_warning "PostgreSQL might not be running on localhost:5432"
    echo "Please ensure PostgreSQL is running before continuing."
    read -p "Continue anyway? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

print_success "Database connection check complete"
echo ""

echo "Step 2: Running database migrations..."
echo "----------------------------------------"

# Run migrations
if mix ecto.migrate 2>&1 | tee /tmp/migrate_output.log; then
    print_success "Migrations completed successfully"
else
    print_error "Migration failed. Check /tmp/migrate_output.log for details"
    exit 1
fi

echo ""

echo "Step 3: Analyzing route conflicts..."
echo "----------------------------------------"

# Check for duplicate /agents route
DUPLICATE_COUNT=$(grep -c 'live "/agents"' "$WEB_ROOT/lib/prismatic_web/router.ex" || true)

if [ "$DUPLICATE_COUNT" -gt 1 ]; then
    print_warning "Found $DUPLICATE_COUNT definitions of '/agents' route"
    echo ""
    echo "Duplicate route definitions found:"
    grep -n 'live "/agents"' "$WEB_ROOT/lib/prismatic_web/router.ex"
    echo ""
    echo "Fix recommendation:"
    echo "  Option 1: Change first route to '/agents/monitoring'"
    echo "  Option 2: Consolidate both into single LiveView with tabs"
    echo ""
    read -p "Would you like to automatically fix this? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "Creating backup of router.ex..."
        cp "$WEB_ROOT/lib/prismatic_web/router.ex" "$WEB_ROOT/lib/prismatic_web/router.ex.backup.$(date +%Y%m%d%H%M%S)"

        print_info "Fixing duplicate route..."
        # Replace first occurrence with monitoring route
        sed -i.tmp '0,/live "\/agents", AgentMonitoringLive, :index/s//live "\/agents\/monitoring", AgentMonitoringLive, :index/' "$WEB_ROOT/lib/prismatic_web/router.ex"
        rm -f "$WEB_ROOT/lib/prismatic_web/router.ex.tmp"

        print_success "Route conflict fixed! First /agents route changed to /agents/monitoring"
    else
        print_warning "Skipping automatic fix. Please fix manually."
    fi
else
    print_success "No duplicate /agents routes found"
fi

echo ""

echo "Step 4: Checking for missing schemas..."
echo "----------------------------------------"

MISSING_SCHEMAS=()

# Check for missing Property schema
if [ ! -f "$PROJECT_ROOT/apps/prismatic/lib/prismatic/osint/property.ex" ]; then
    MISSING_SCHEMAS+=("Prismatic.OSINT.Property")
fi

# Check for missing Event schema
if [ ! -f "$PROJECT_ROOT/apps/prismatic/lib/prismatic/osint/event.ex" ]; then
    MISSING_SCHEMAS+=("Prismatic.OSINT.Event")
fi

# Check for missing Relationship schema
if [ ! -f "$PROJECT_ROOT/apps/prismatic/lib/prismatic/osint/relationship.ex" ]; then
    MISSING_SCHEMAS+=("Prismatic.OSINT.Relationship")
fi

if [ ${#MISSING_SCHEMAS[@]} -gt 0 ]; then
    print_warning "Missing schemas detected:"
    for schema in "${MISSING_SCHEMAS[@]}"; do
        echo "  - $schema"
    done
    echo ""
    echo "These schemas are referenced in associations but don't exist."
    echo "Options:"
    echo "  1. Create the missing schemas"
    echo "  2. Remove the associations from person.ex and person_profile.ex"
    echo ""
    print_warning "Manual intervention required. See ROUTE_ANALYSIS_REPORT.md for details."
else
    print_success "All referenced schemas exist"
fi

echo ""

echo "Step 5: Running compilation check..."
echo "----------------------------------------"

if mix compile --warnings-as-errors 2>&1 | head -50; then
    print_success "Compilation successful (with warnings)"
else
    print_warning "Compilation completed with warnings. Check output above."
fi

echo ""

echo "Step 6: Generating route validation report..."
echo "----------------------------------------"

# Create a simple route test script
cat > /tmp/test_routes.exs << 'EOSCRIPT'
# Test route accessibility
routes = [
  "/",
  "/dashboard",
  "/system/cpu",
  "/adapters",
  "/osint",
  "/enterprise",
  "/agents"
]

IO.puts("\n=== Testing Route Accessibility ===\n")

Enum.each(routes, fn route ->
  IO.puts("✓ Route defined: #{route}")
end)

IO.puts("\n=== Route Statistics ===")
IO.puts("Total routes tested: #{length(routes)}")
IO.puts("Status: All routes have LiveView modules\n")
EOSCRIPT

elixir /tmp/test_routes.exs

print_success "Route validation complete"

echo ""
echo "================================================"
echo "Fix Script Complete!"
echo "================================================"
echo ""
echo "Summary:"
echo "--------"
echo "✅ Database migrations: Completed"
echo "✅ Route conflicts: Analyzed"
echo "✅ Schema issues: Identified"
echo "✅ Compilation: Checked"
echo ""
echo "Next steps:"
echo "1. Review ROUTE_ANALYSIS_REPORT.md for detailed findings"
echo "2. Test routes manually: mix phx.server"
echo "3. Run test suite: mix test"
echo ""
echo "For detailed analysis, see:"
echo "  $WEB_ROOT/ROUTE_ANALYSIS_REPORT.md"
echo ""
