#!/bin/bash
set -e

echo "================================================"
echo "PERIMETER SERVER DETAILED STARTUP TEST"
echo "================================================"
echo

# Clean environment
pkill -f beam || true
sleep 2

# Create a test runner that captures application startup
cat > tmp/perimeter_test.exs << 'EEOF'
defmodule PerimeterTest do
  def run do
    IO.puts("\n=== STARTUP SEQUENCE BEGIN ===")
    
    # Hook into application controller to see what starts
    :application_controller.which_applications()
    |> Enum.each(fn {app, _desc, _vsn} ->
      IO.puts("Started: #{app}")
    end)
    
    # Sleep to let server initialize
    Process.sleep(5000)
    
    # Check what's running
    IO.puts("\n=== RUNNING APPLICATIONS ===")
    :application.which_applications()
    |> Enum.filter(fn {app, _, _} -> 
      app_str = Atom.to_string(app)
      String.contains?(app_str, "prismatic") or String.contains?(app_str, "perimeter")
    end)
    |> Enum.each(fn {app, desc, vsn} ->
      IO.puts("#{app} (#{vsn}): #{desc}")
    end)
    
    # Check for MCP processes
    IO.puts("\n=== MCP PROCESSES ===")
    case Process.whereis(PrismaticClaude.McpAutoLoader) do
      nil -> IO.puts("McpAutoLoader: NOT RUNNING")
      pid -> IO.puts("McpAutoLoader: RUNNING (#{inspect(pid)})")
    end
    
    # Check endpoints
    IO.puts("\n=== ENDPOINTS ===")
    case Process.whereis(PrismaticPerimeterWeb.Endpoint) do
      nil -> IO.puts("PerimeterWeb.Endpoint: NOT RUNNING")
      pid -> IO.puts("PerimeterWeb.Endpoint: RUNNING (#{inspect(pid)})")
    end
    
    IO.puts("\n=== STARTUP SEQUENCE END ===")
  end
end

# Start after a delay
spawn(fn ->
  Process.sleep(8000)
  PerimeterTest.run()
  Process.sleep(2000)
  System.halt(0)
end)
EEOF

# Start server with test runner
echo "Starting Perimeter server with monitoring..."
env PRISMATIC_PRODUCT=perimeter MIX_ENV=dev elixir -S mix run tmp/perimeter_test.exs -S mix phx.server 2>&1 | head -200

echo
echo "================================================"
echo "Test complete."
echo "================================================"
