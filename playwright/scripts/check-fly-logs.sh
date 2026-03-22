#!/bin/bash
# Monitor fly.io logs for errors after deployment
# Usage: ./check-fly-logs.sh [time-window]
# Example: ./check-fly-logs.sh 5m

WINDOW=${1:-5m}
APP=${FLY_APP:-prismatic-prod}

echo "=== Checking fly.io logs for $APP (last $WINDOW) ==="

# Capture logs
LOGS=$(fly logs -a "$APP" --since "$WINDOW" 2>/dev/null)

if [ $? -ne 0 ]; then
  echo "ERROR: Failed to fetch fly.io logs. Is flyctl installed and authenticated?"
  exit 2
fi

# Filter for errors
ERRORS=$(echo "$LOGS" | grep -iE "(500|Internal Server Error|\[error\]|CrashError|GenServer.*terminated|** \()" || true)

if [ -n "$ERRORS" ]; then
  ERROR_COUNT=$(echo "$ERRORS" | wc -l | tr -d ' ')
  echo "PRODUCTION ERRORS DETECTED ($ERROR_COUNT):"
  echo "$ERRORS" | head -20
  echo ""
  echo "Full logs: fly logs -a $APP --since $WINDOW"
  exit 1
fi

echo "No production errors found in the last $WINDOW"
exit 0
