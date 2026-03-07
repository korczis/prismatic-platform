#!/usr/bin/env bash
set -euo pipefail
# Start 48-hour staging burn-in protocol
# Usage: ./scripts/start-burn-in.sh [--environment staging]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default configuration
ENVIRONMENT="${ENVIRONMENT:-staging}"
DRY_RUN=false
AUTO_APPROVE=false

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --environment)
      ENVIRONMENT="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --auto-approve)
      AUTO_APPROVE=true
      shift
      ;;
    --help)
      echo "Usage: $0 [OPTIONS]"
      echo ""
      echo "Options:"
      echo "  --environment ENV    Target environment (default: staging)"
      echo "  --dry-run            Show what would be done without executing"
      echo "  --auto-approve       Skip confirmation prompts"
      echo "  --help               Show this help message"
      exit 0
      ;;
    *)
      echo -e "${RED}Unknown option: $1${NC}"
      exit 1
      ;;
  esac
done

# Verify environment
if [[ "$ENVIRONMENT" != "staging" ]]; then
  echo -e "${RED}ERROR: Burn-in protocol only allowed in staging environment${NC}"
  echo -e "${RED}       Got: $ENVIRONMENT${NC}"
  exit 1
fi

echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}  48-Hour Staging Burn-In Protocol${NC}"
echo -e "${BLUE}================================================${NC}"
echo ""
echo -e "Environment: ${GREEN}$ENVIRONMENT${NC}"
echo -e "Dry Run:     ${YELLOW}$DRY_RUN${NC}"
echo ""

# Pre-flight checks
echo -e "${BLUE}Running pre-flight checks...${NC}"

# Check if staging is healthy
echo -n "Checking staging health... "
if mix run -e "Prismatic.Upgrades.Safety.assess_health() |> IO.inspect()" | grep -q "healthy"; then
  echo -e "${GREEN}OK${NC}"
else
  echo -e "${RED}FAILED${NC}"
  echo -e "${RED}Staging environment is not healthy. Fix issues before starting burn-in.${NC}"
  exit 1
fi

# Check if burn-in is already running
echo -n "Checking for existing burn-in... "
if mix run -e "Process.whereis(Prismatic.Chaos.BurnIn) |> IO.inspect()" | grep -q "nil"; then
  echo -e "${GREEN}OK${NC}"
else
  echo -e "${RED}FAILED${NC}"
  echo -e "${RED}Burn-in protocol already running. Stop it first.${NC}"
  exit 1
fi

# Check database connectivity
echo -n "Checking database connectivity... "
if mix run -e "Prismatic.Repo.query!(\"SELECT 1\") |> IO.inspect()" > /dev/null 2>&1; then
  echo -e "${GREEN}OK${NC}"
else
  echo -e "${RED}FAILED${NC}"
  exit 1
fi

# Check MCP servers
echo -n "Checking MCP servers... "
if mix run -e "PrismaticClaude.McpAutoLoader.health_status() |> IO.inspect()" | grep -q "healthy"; then
  echo -e "${GREEN}OK${NC}"
else
  echo -e "${YELLOW}WARNING${NC}"
fi

echo ""
echo -e "${BLUE}Burn-In Configuration:${NC}"
echo "  Duration:     48 hours"
echo "  Phases:       4 (12h each)"
echo "  Scenarios:    15+ chaos scenarios"
echo "  SLO Checks:   5 continuous monitors"
echo ""

# Confirm
if [[ "$AUTO_APPROVE" != "true" ]]; then
  read -p "Start burn-in protocol? [y/N] " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Aborted${NC}"
    exit 0
  fi
fi

if [[ "$DRY_RUN" == "true" ]]; then
  echo -e "${YELLOW}DRY RUN MODE - No changes made${NC}"
  exit 0
fi

# Start burn-in
echo -e "${BLUE}Starting burn-in protocol...${NC}"

mix run -e '
{:ok, pid} = Prismatic.Chaos.BurnIn.start_link(environment: :staging)
IO.puts("Burn-in started with PID: #{inspect(pid)}")
IO.puts("Monitor at: http://localhost:4000/burn-in-dashboard")
'

# Create monitoring script
cat > "$PROJECT_ROOT/tmp/monitor-burn-in.sh" << 'EOF'
#!/usr/bin/env bash
# Auto-generated burn-in monitor

watch -n 5 "curl -s http://localhost:4000/api/burn-in/status | jq"
EOF

chmod +x "$PROJECT_ROOT/tmp/monitor-burn-in.sh"

echo ""
echo -e "${GREEN}✓ Burn-in protocol started successfully${NC}"
echo ""
echo -e "${BLUE}Monitoring:${NC}"
echo "  Dashboard: http://localhost:4000/burn-in-dashboard"
echo "  CLI:       ./tmp/monitor-burn-in.sh"
echo ""
echo -e "${BLUE}Commands:${NC}"
echo "  Status:    mix run -e 'Prismatic.Chaos.BurnIn.get_status() |> IO.inspect()'"
echo "  Metrics:   mix run -e 'Prismatic.Chaos.BurnIn.get_phase_metrics() |> IO.inspect()'"
echo "  E-Stop:    mix run -e 'Prismatic.Chaos.BurnIn.emergency_stop(\"reason\")'"
echo ""
echo -e "${YELLOW}WARNING: Burn-in will run for 48 hours. Monitor closely!${NC}"
