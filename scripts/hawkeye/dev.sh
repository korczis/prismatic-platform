#!/bin/bash
set -euo pipefail

# HAWKEYE Development Server
# Purpose: Start Hawkeye server on port 4001 with correct environment
# No destructive actions - just starts the server

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$PROJECT_ROOT"

# Ensure log directory exists
LOG_DIR="$PROJECT_ROOT/.hawkeye/logs"
mkdir -p "$LOG_DIR"

echo -e "${BLUE}🦅 HAWKEYE Development Server${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Check if another server is already running on port 4001
if lsof -Pi :4001 -sTCP:LISTEN -t >/dev/null 2>&1; then
    echo -e "${YELLOW}⚠️  Port 4001 is already in use${NC}"
    echo "Another process is using port 4001. Please stop it first."
    echo ""
    echo "To find the process:"
    echo "  lsof -i :4001"
    echo ""
    echo "To kill it:"
    echo "  kill \$(lsof -t -i:4001)"
    exit 1
fi

# Set environment for Hawkeye
export MIX_ENV=dev
export PHX_SERVER=true
export PORT=4001
export DATABASE_NAME=hawkeye_dev

echo -e "${GREEN}📋 Configuration:${NC}"
echo "  • Environment: $MIX_ENV"
echo "  • Port: $PORT"
echo "  • Database: $DATABASE_NAME"
echo "  • Server: Phoenix with LiveView"
echo ""

# Check dependencies
echo -e "${BLUE}📦 Checking dependencies...${NC}"
if ! mix deps.get >/dev/null 2>&1; then
    echo -e "${YELLOW}Installing dependencies...${NC}"
    mix deps.get
fi

# Compile with logging (allow warnings for development)
echo -e "${BLUE}🔨 Compiling with logging...${NC}"
COMPILE_LOG="$LOG_DIR/compile.log"

# Run compile and capture output
if mix compile > "$COMPILE_LOG" 2>&1; then
    # Success - check for warnings
    WARNING_COUNT=$(grep -c "warning:" "$COMPILE_LOG" 2>/dev/null || echo "0")
    if [ "$WARNING_COUNT" -gt 0 ]; then
        echo -e "${GREEN}✅ Compile OK${NC} (warnings: $WARNING_COUNT)"
    else
        echo -e "${GREEN}✅ Compile OK${NC}"
    fi
else
    # Failed - show last 40 lines of log
    echo -e "${RED}❌ Compilation failed${NC}"
    echo ""
    echo "Last 40 lines of compile log:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    tail -40 "$COMPILE_LOG"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "Full log: $COMPILE_LOG"
    exit 1
fi

# Check if database exists
echo -e "${BLUE}🗄️  Checking database...${NC}"
if ! mix ecto.migrate --migrations-path apps/prismatic/priv/repo/hawkeye_migrations --repo PrismaticHawkeye.Repo --log-level=warn 2>/dev/null; then
    echo -e "${YELLOW}Database not ready. Run './scripts/hawkeye/reset.sh' first${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}🚀 Starting HAWKEYE server on http://localhost:4001${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Server log location
SERVER_LOG="$LOG_DIR/server.log"
echo -e "${BLUE}📝 Server log: $SERVER_LOG${NC}"
echo "Press Ctrl+C to stop the server"
echo ""

# Start the Hawkeye server with logging
# Using tee to both show output and save to log
exec mix hawkeye.server 2>&1 | tee -a "$SERVER_LOG"