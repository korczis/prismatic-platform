#!/usr/bin/env elixir

# Basic Blackboard Usage Example
# Run with: elixir examples/blackboard/01_basic_usage.exs

# Add project to load path  
Code.prepend_path("_build/dev/lib/prismatic/ebin")

alias Prismatic.Blackboard

IO.puts """
╔════════════════════════════════════════════════════════════════╗
║           Blackboard Basic Usage Example                       ║
║         Demonstrating Frame Management Basics                  ║
╚════════════════════════════════════════════════════════════════╝
"""

# Start the Blackboard server
{:ok, _pid} = Blackboard.start_link()

IO.puts "\n📋 Step 1: Posting Frames"
:ok = Blackboard.post_frame(%{
  id: "hyp_001",
  type: :hypothesis,
  content: %{description: "User searching for product", confidence: 0.75}
})
IO.puts "✓ Posted hypothesis"

:ok = Blackboard.post_frame(%{
  id: "data_001",
  type: :data,
  content: %{search_terms: ["laptop", "programming"]}
})
IO.puts "✓ Posted data"

IO.puts "\n📖 Step 2: Retrieving Frames"
frame = Blackboard.get_frame("hyp_001")
IO.puts "Retrieved: #{frame.content.description}"

all = Blackboard.get_all_frames()
IO.puts "Total frames: #{length(all)}"

IO.puts "\n🔍 Step 3: Filtering"
hypotheses = Blackboard.get_frames_by_type(:hypothesis)
IO.puts "Hypotheses: #{length(hypotheses)}"

IO.puts "\n📊 Statistics"
stats = Blackboard.get_stats()
IO.puts "Total: #{stats.total_frames}"

IO.puts "\n✅ Example complete!"
