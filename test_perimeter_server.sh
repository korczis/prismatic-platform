#!/bin/bash
set -e

echo "================================================"
echo "PERIMETER SERVER STARTUP TEST"
echo "================================================"
echo

# Clean environment
pkill -f beam || true
sleep 2

# Test 1: Check which apps are enabled with PRISMATIC_PRODUCT=perimeter
echo "TEST 1: Product isolation check"
echo "--------------------------------"
env PRISMATIC_PRODUCT=perimeter elixir -e '
  if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
    IO.puts("Current product: #{inspect(PrismaticKernel.ProductGate.current_product())}")
    IO.puts("Should start prismatic_perimeter: #{PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter)}")
    IO.puts("Should start prismatic_perimeter_web: #{PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter_web)}")
    IO.puts("Should start ai_drift: #{PrismaticKernel.ProductGate.should_start?(:ai_drift)}")
    IO.puts("Should start sparkline: #{PrismaticKernel.ProductGate.should_start?(:sparkline)}")
    IO.puts("Should start prismatic: #{PrismaticKernel.ProductGate.should_start?(:prismatic)}")
  else
    IO.puts("ProductGate not loaded")
  end
' 2>&1

echo
echo "TEST 2: Start server and check ports"
echo "-------------------------------------"

# Start server with timeout
(
  env PRISMATIC_PRODUCT=perimeter MIX_ENV=dev PORT=4025 elixir -S mix phx.server &
  SERVER_PID=$!
  echo "Started server PID: $SERVER_PID"
  
  # Wait for startup
  sleep 15
  
  # Check ports
  echo "Checking listening ports:"
  lsof -iTCP -sTCP:LISTEN -n -P 2>/dev/null | grep beam | awk '{print $9}' | sort -u || echo "No ports listening"
  
  # Kill server
  kill $SERVER_PID 2>/dev/null || true
  pkill -f beam || true
) 2>&1 | tee tmp/startup_audit/perimeter_server_test.log | head -50

echo
echo "================================================"
echo "Test complete. Check logs for details."
echo "================================================"
