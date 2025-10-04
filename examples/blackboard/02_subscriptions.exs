#!/usr/bin/env elixir

# Subscription Example
Code.prepend_path("_build/dev/lib/prismatic/ebin")

alias Prismatic.Blackboard

IO.puts "Real-time Subscription Example\n"

{:ok, _pid} = Blackboard.start_link()

# Subscribe to hypothesis frames
{:ok, ref} = Blackboard.subscribe(:hypothesis)
IO.puts "✓ Subscribed to :hypothesis frames"

# Post a hypothesis  
IO.puts "\nPosting hypothesis..."
:ok = Blackboard.post_frame(%{
  id: "hyp_001",
  type: :hypothesis,
  content: %{description: "Test", confidence: 0.8}
})

# Receive the update
receive do
  {:blackboard_update, type, frame} ->
    IO.puts "✓ Received update: #{type} - #{frame.id}"
after
  1000 -> IO.puts "No update received"
end

IO.puts "\n✅ Subscription example complete!"
