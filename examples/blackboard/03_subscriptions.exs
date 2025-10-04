#!/usr/bin/env elixir

# Subscriptions Example
# Demonstrates real-time subscription system for blackboard updates

Mix.install([
  {:prismatic, path: "../..", override: true}
])

alias Prismatic.Blackboard

IO.puts("\n=== Blackboard Subscriptions Example ===\n")

# Start the blackboard
{:ok, _pid} = Blackboard.start_link([])

IO.puts("✓ Blackboard started")

# 1. Subscribe to hypothesis updates
IO.puts("\n1. Subscribing to hypothesis updates...")

{:ok, hyp_ref} = Blackboard.subscribe(:hypothesis)
IO.puts("✓ Subscribed to :hypothesis updates (ref: #{inspect(hyp_ref)})")

# 2. Spawn a listener process
IO.puts("\n2. Spawning listener process...")

parent = self()

listener_pid = spawn(fn ->
  receive do
    {:blackboard_update, type, frame} ->
      send(parent, {:received_update, type, frame.id})
      IO.puts("  📢 Listener received: #{type} - #{frame.id}")
  after
    5000 ->
      send(parent, :timeout)
  end
end)

# Give the listener a subscription
send(listener_pid, :subscribed)

# 3. Post a hypothesis to trigger notification
IO.puts("\n3. Posting hypothesis...")

:ok = Blackboard.post_frame(%{
  id: "hypothesis_001",
  type: :hypothesis,
  content: %{
    description: "User wants to book a flight",
    confidence: 0.85
  }
})

# Wait for notification
receive do
  {:blackboard_update, type, frame} ->
    IO.puts("✅ Main process received update: #{type} - #{frame.id}")
after
  1000 ->
    IO.puts("❌ No update received in main process")
end

# 4. Multiple subscribers
IO.puts("\n4. Testing multiple subscribers...")

# Subscribe multiple processes
subscriber_count = 3

subscribers = Enum.map(1..subscriber_count, fn i ->
  spawn(fn ->
    {:ok, _ref} = Blackboard.subscribe(:data)

    receive do
      {:blackboard_update, :data, frame} ->
        IO.puts("  Subscriber #{i} received: #{frame.id}")
        send(parent, {:subscriber, i, :received})
    after
      3000 -> :timeout
    end
  end)
end)

# Give subscribers time to subscribe
Process.sleep(100)

# Post data frame
:ok = Blackboard.post_frame(%{
  id: "data_broadcast",
  type: :data,
  content: %{value: 42}
})

# Wait for all subscribers to report
Enum.each(1..subscriber_count, fn i ->
  receive do
    {:subscriber, ^i, :received} ->
      IO.puts("  ✓ Subscriber #{i} confirmed receipt")
  after
    2000 ->
      IO.puts("  ✗ Subscriber #{i} timeout")
  end
end)

# 5. Subscribe to multiple frame types
IO.puts("\n5. Subscribing to multiple frame types...")

{:ok, goal_ref} = Blackboard.subscribe(:goal)
{:ok, plan_ref} = Blackboard.subscribe(:plan)

IO.puts("✓ Subscribed to :goal and :plan")

# Post both types
:ok = Blackboard.post_frame(%{id: "goal_001", type: :goal, content: %{}})
:ok = Blackboard.post_frame(%{id: "plan_001", type: :plan, content: %{}})

# Receive both notifications
updates_received = Enum.reduce(1..2, [], fn _, acc ->
  receive do
    {:blackboard_update, type, frame} ->
      IO.puts("  📬 Received: #{type} - #{frame.id}")
      [frame.id | acc]
  after
    1000 -> acc
  end
end)

IO.puts("✓ Received #{length(updates_received)} updates")

# 6. Unsubscribe
IO.puts("\n6. Testing unsubscribe...")

:ok = Blackboard.unsubscribe(goal_ref)
IO.puts("✓ Unsubscribed from :goal")

# Post another goal (should not receive)
:ok = Blackboard.post_frame(%{id: "goal_002", type: :goal, content: %{}})

receive do
  {:blackboard_update, :goal, _frame} ->
    IO.puts("❌ Still receiving :goal updates (unsubscribe failed)")
after
  500 ->
    IO.puts("✅ No :goal update received (unsubscribe successful)")
end

# 7. Subscription with filtering
IO.puts("\n7. Manual subscription filtering...")

{:ok, event_ref} = Blackboard.subscribe(:event)

# Spawn a filtering subscriber
spawn(fn ->
  receive do
    {:blackboard_update, :event, frame} ->
      # Filter by content
      if Map.get(frame, :priority) == :high do
        IO.puts("  🚨 High priority event: #{frame.id}")
        send(parent, {:high_priority, frame.id})
      else
        IO.puts("  📋 Normal event: #{frame.id}")
      end
  after
    2000 -> :ok
  end
end)

Process.sleep(50)

# Post events with different priorities
:ok = Blackboard.post_frame(%{
  id: "event_normal",
  type: :event,
  priority: :normal,
  content: %{}
})

:ok = Blackboard.post_frame(%{
  id: "event_high",
  type: :event,
  priority: :high,
  content: %{}
})

# Wait for high priority notification
receive do
  {:high_priority, frame_id} ->
    IO.puts("✅ High priority filter worked: #{frame_id}")
after
  1000 ->
    IO.puts("❌ High priority filter timeout")
end

# 8. Statistics
IO.puts("\n8. Subscription statistics...")

state = Blackboard.get_state()
IO.puts("Active subscription types: #{state.subscriptions_count}")

IO.puts("\n=== Example Complete ===\n")
