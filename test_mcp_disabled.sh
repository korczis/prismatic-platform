#!/bin/bash

# Test script to verify PRISMATIC_MCP_DISABLED functionality
# This validates the emergency repair for Phase 2 STRICT

echo "🔧 Testing MCP Disabled Functionality..."

export PRISMATIC_MCP_DISABLED=1
export MIX_ENV=dev

echo "📋 Environment:"
echo "  PRISMATIC_MCP_DISABLED=$PRISMATIC_MCP_DISABLED"
echo "  MIX_ENV=$MIX_ENV"

echo ""
echo "🚀 Starting Elixir shell with MCP disabled..."
echo "   Expected: MCP AutoBootOrchestrator should enter dormant state"

timeout 15 iex -S mix <<'EOF'
# Test that MCP is in dormant state
pid = GenServer.whereis(Prismatic.MCP.AutoBootOrchestrator)
if pid do
  state = :sys.get_state(pid)
  IO.puts("✅ MCP AutoBootOrchestrator state: #{state.phase}")
  if state.phase == :dormant do
    IO.puts("✅ SUCCESS: MCP is properly disabled and dormant")
  else
    IO.puts("❌ FAILURE: MCP is not dormant (phase: #{state.phase})")
  end
else
  IO.puts("❌ FAILURE: MCP AutoBootOrchestrator not found")
end

# Exit gracefully
System.halt(0)
EOF

echo ""
echo "✅ Test completed"