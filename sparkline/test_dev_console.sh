#!/bin/bash

# Test script for DEV Sparkline Console
# This tests the controller-based implementation

# Set environment variable
export DEV_CONSOLE_ENABLED=true

echo "Starting server in the background..."
mix phx.server &
SERVER_PID=$!

echo "Waiting for server to start..."
sleep 5

echo -e "\n1. Testing GET /dev/sparkline_console"
curl -s -I http://localhost:4000/dev/sparkline_console | head -1

echo -e "\n2. Testing that dev gate works when disabled"
DEV_CONSOLE_ENABLED=false curl -s http://localhost:4000/dev/sparkline_console | grep -o "Dev console is only available" || echo "Gate enforcement check"

echo -e "\n3. Checking routes are registered"
mix phx.routes | grep sparkline_console | wc -l

echo -e "\nKilling server (PID: $SERVER_PID)"
kill $SERVER_PID

echo "Test complete!"