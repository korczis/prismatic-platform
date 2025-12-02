# Demo script for PrismaticBlackboard.MCP.Client
#
# Run with: mix run apps/prismatic/test/prismatic/blackboard/mcp/demo.exs
#
# Prerequisites:
#   1. MCP server running: mix phx.server
#   2. Finch pool started (automatic with phx.server)

alias PrismaticBlackboard.MCP.Client

IO.puts("\n=== PrismaticBlackboard.MCP.Client Demo ===\n")

# Configuration
Client.configure(
  base_url: "http://localhost:4000",
  timeout: 30_000
)

IO.puts("✅ Client configured")

# Health check
case Client.health_check() do
  {:ok, stats} ->
    IO.puts("✅ MCP Server healthy")
    IO.puts("   - Total entries: #{Map.get(stats, "total_entries")}")
    IO.puts("   - Total frames: #{Map.get(stats, "total_frames")}")
    IO.puts("   - Memory: #{Map.get(stats, "memory_bytes")} bytes")

  {:error, reason} ->
    IO.puts("❌ MCP Server unreachable: #{inspect(reason)}")
    System.halt(1)
end

# Investigation lifecycle demo
IO.puts("\n--- Investigation Lifecycle Demo ---")

session_id = "demo-session-#{:rand.uniform(10000)}"
investigation_key = "investigation:#{session_id}"

# 1. Create investigation
{:ok, _} =
  Client.store(investigation_key, %{
    "session_id" => session_id,
    "investigation_type" => "email",
    "identifier" => "demo@example.com",
    "status" => "started",
    "started_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
    "agents" => [],
    "results" => []
  })

IO.puts("✅ Created investigation: #{investigation_key}")

# 2. Update progress
{:ok, _} =
  Client.patch(investigation_key, %{
    "status" => "running",
    "progress" => 50,
    "current_phase" => "detection"
  })

IO.puts("✅ Updated progress to 50%")

# 3. Append agent results
{:ok, _} =
  Client.append(investigation_key, "results", %{
    "agent_id" => "email-osint",
    "result" => %{"breaches" => 3},
    "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
  })

IO.puts("✅ Appended agent result: email-osint")

{:ok, _} =
  Client.append(investigation_key, "results", %{
    "agent_id" => "domain-intel",
    "result" => %{"registration" => "active"},
    "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
  })

IO.puts("✅ Appended agent result: domain-intel")

# 4. Retrieve final state
{:ok, final_state} = Client.retrieve(investigation_key)
IO.puts("✅ Retrieved final state:")
IO.puts("   - Session ID: #{Map.get(final_state, "session_id")}")
IO.puts("   - Status: #{Map.get(final_state, "status")}")
IO.puts("   - Progress: #{Map.get(final_state, "progress")}%")
IO.puts("   - Results count: #{length(Map.get(final_state, "results", []))}")

# 5. Cleanup
{:ok, _} = Client.delete(investigation_key)
IO.puts("✅ Deleted investigation")

# Verify deletion
case Client.retrieve(investigation_key) do
  {:error, :not_found} ->
    IO.puts("✅ Verified deletion (key not found)")

  {:ok, _} ->
    IO.puts("⚠️  Key still exists (unexpected)")
end

IO.puts("\n=== Demo Complete ===\n")
