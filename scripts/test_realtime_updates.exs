#!/usr/bin/env elixir

# Test script to verify real-time updates on /mcp and /blackboard routes
# This script broadcasts test events to PubSub topics that both LiveViews subscribe to

IO.puts("🚀 Starting real-time update test...")
IO.puts("📡 Broadcasting test events to PubSub topics...")
IO.puts("")

# Function to broadcast MCP events
defmodule RealtimeTestHelper do
  def broadcast_mcp_event(event_type, message) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:broadcast",
      {:pubsub_event, event_type, %{message: message, timestamp: DateTime.utc_now()}}
    )

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:system",
      {:pubsub_event, event_type, %{message: message, timestamp: DateTime.utc_now()}}
    )
  end

  def broadcast_chat_message(from, message) do
    message_data = %{
      from: from,
      message: message,
      message_type: "test",
      timestamp: DateTime.utc_now(),
      instance_id: "test-instance-#{System.unique_integer([:positive])}"
    }

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:chat",
      {:chat_message, message_data}
    )
  end

  def broadcast_coordination_message(from, to, message) do
    message_data = %{
      from: from,
      to: to,
      message: message,
      timestamp: DateTime.utc_now(),
      metadata: %{priority: :normal, type: :coordination}
    }

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:coordination",
      {:coordination_message, message_data}
    )
  end

  def broadcast_agent_progress(agent_id, agent_name, progress) do
    progress_data = %{
      agent_id: agent_id,
      agent_name: agent_name,
      progress: progress,
      status: "active",
      current_step: "Testing real-time updates - #{progress}%"
    }

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:agents",
      {:agent_progress, progress_data}
    )
  end

  def broadcast_artifact_created(artifact_name, agent) do
    artifact_data = %{
      id: "artifact-#{System.unique_integer([:positive])}",
      artifact_name: artifact_name,
      artifact_type: "test",
      agent: agent,
      path: "/tmp/test_#{artifact_name}",
      size: :rand.uniform(1000) * 1024,
      timestamp: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:artifacts",
      {:artifact_created, artifact_data}
    )
  end

  def broadcast_blackboard_event(frame, event_type, data) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "blackboard:frames",
      {:frame_created, %{
        id: "frame-#{System.unique_integer([:positive])}",
        type: event_type,
        level: :raw,
        data: data,
        meta: %{created_at: DateTime.utc_now()}
      }}
    )
  end
end

# Test 1: Broadcast system events
IO.puts("1️⃣  Broadcasting MCP system events...")
RealtimeTestHelper.broadcast_mcp_event("system_startup", "Test system event - Real-time updates verified")
Process.sleep(500)

# Test 2: Broadcast chat messages
IO.puts("2️⃣  Broadcasting chat messages...")
RealtimeTestHelper.broadcast_chat_message("ARCHER SUPREME", "🏹 Testing real-time chat - Message 1")
Process.sleep(300)
RealtimeTestHelper.broadcast_chat_message("Test Agent", "Real-time updates are working! Message 2")
Process.sleep(300)
RealtimeTestHelper.broadcast_chat_message("System", "This message should appear instantly in the UI!")
Process.sleep(500)

# Test 3: Broadcast coordination messages
IO.puts("3️⃣  Broadcasting coordination messages...")
RealtimeTestHelper.broadcast_coordination_message("Agent A", "Agent B", "Coordinating task execution")
Process.sleep(300)
RealtimeTestHelper.broadcast_coordination_message("Agent B", "Agent A", "Task acknowledged, proceeding")
Process.sleep(500)

# Test 4: Broadcast agent progress
IO.puts("4️⃣  Broadcasting agent progress updates...")
for progress <- [10, 25, 50, 75, 90, 100] do
  RealtimeTestHelper.broadcast_agent_progress(
    "test-agent-#{:rand.uniform(1000)}",
    "Test ARCHER Agent #{:rand.uniform(10)}",
    progress
  )
  Process.sleep(200)
end

# Test 5: Broadcast artifacts
IO.puts("5️⃣  Broadcasting artifact creation events...")
artifacts = [
  {"test_report.md", "ARCHER Agent"},
  {"analysis.json", "Intelligence Agent"},
  {"results.csv", "Data Agent"}
]

for {artifact_name, agent} <- artifacts do
  RealtimeTestHelper.broadcast_artifact_created(artifact_name, agent)
  Process.sleep(300)
end

# Test 6: Broadcast blackboard events
IO.puts("6️⃣  Broadcasting blackboard frame events...")
RealtimeTestHelper.broadcast_blackboard_event("agents", "test_frame", %{
  test: "blackboard real-time update",
  message: "This should appear on /blackboard route"
})
Process.sleep(500)

IO.puts("")
IO.puts("✅ Real-time update test complete!")
IO.puts("")
IO.puts("📊 Check your browser at:")
IO.puts("   • http://localhost:4000/mcp (should show new events)")
IO.puts("   • http://localhost:4000/blackboard (should show new frames)")
IO.puts("")
IO.puts("🎯 If you see the test messages, real-time updates are working!")
