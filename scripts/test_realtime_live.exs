# This script should be run with: iex -S mix
# Then call: RealtimeTest.run()

defmodule RealtimeTest do
  def run do
    IO.puts("\n🚀 Testing Real-Time Updates on RUNNING Server...")
    IO.puts("📡 Broadcasting events to PubSub topics...\n")

    # Test 1: MCP System Events
    IO.puts("1️⃣  Testing MCP system events...")
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:broadcast",
      {:pubsub_event, "test_event", %{
        message: "🏹 ARCHER SUPREME - Real-time test event",
        timestamp: DateTime.utc_now(),
        priority: "high"
      }}
    )
    IO.puts("   ✅ Broadcasted to mcp:broadcast")
    Process.sleep(300)

    # Test 2: Chat Messages
    IO.puts("\n2️⃣  Testing chat messages...")
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "mcp:chat",
      {:chat_message, %{
        from: "ARCHER SUPREME",
        message: "Testing real-time chat updates! 🎯",
        message_type: "test",
        timestamp: DateTime.utc_now(),
        instance_id: "test-#{System.unique_integer([:positive])}"
      }}
    )
    IO.puts("   ✅ Broadcasted chat message")
    Process.sleep(300)

    # Test 3: Agent Progress
    IO.puts("\n3️⃣  Testing agent progress updates...")
    for progress <- [25, 50, 75, 100] do
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "mcp:agents",
        {:agent_progress, %{
          agent_id: "test-agent-#{:rand.uniform(1000)}",
          agent_name: "Test ARCHER Agent",
          progress: progress,
          status: "active",
          current_step: "Real-time test - #{progress}% complete"
        }}
      )
      IO.puts("   ✅ Progress: #{progress}%")
      Process.sleep(200)
    end

    # Test 4: Blackboard Frames
    IO.puts("\n4️⃣  Testing blackboard frame events...")
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "blackboard:frames",
      {:frame_created, %{
        id: "frame-#{System.unique_integer([:positive])}",
        type: "test",
        level: :raw,
        data: %{message: "Real-time blackboard test"},
        meta: %{created_at: DateTime.utc_now()}
      }}
    )
    IO.puts("   ✅ Broadcasted blackboard frame")
    Process.sleep(300)

    # Test 5: Activations
    IO.puts("\n5️⃣  Testing activation events...")
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "blackboard:activations",
      {:activation_completed, %{
        id: "activation-#{System.unique_integer([:positive])}",
        ks_id: "TestKnowledgeSource",
        salience: 0.95,
        status: :completed,
        timestamp: DateTime.utc_now()
      }}
    )
    IO.puts("   ✅ Broadcasted activation")

    IO.puts("\n✅ Real-time update test COMPLETE!")
    IO.puts("\n📊 Check your browser:")
    IO.puts("   • http://localhost:4000/mcp - Should show test messages in real-time")
    IO.puts("   • http://localhost:4000/blackboard - Should show new frames")
    IO.puts("\n🎯 If you see the updates appearing instantly, real-time is working!\n")

    :ok
  end

  def continuous_test(interval_ms \\ 2000) do
    IO.puts("\n🔄 Starting continuous real-time testing (every #{interval_ms}ms)...")
    IO.puts("Press Ctrl+C twice to stop\n")

    Stream.interval(interval_ms)
    |> Stream.each(fn _ -> run() end)
    |> Stream.run()
  end
end

# Auto-run if loaded directly
if __ENV__.file == __ENV__.file do
  RealtimeTest.run()
end
