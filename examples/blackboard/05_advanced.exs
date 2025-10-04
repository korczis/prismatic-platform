#!/usr/bin/env elixir

# Advanced Blackboard Usage
# Demonstrates control strategies, persistence, and complex workflows

Mix.install([
  {:prismatic, path: "../..", override: true}
])

alias Prismatic.Blackboard

IO.puts("\n=== Advanced Blackboard Usage ===\n")

# Start the blackboard
{:ok, _pid} = Blackboard.start_link([])
IO.puts("✓ Blackboard started")

# ===== 1. CONTROL STRATEGIES =====
IO.puts("\n=== 1. Control Strategies ===\n")

# Priority-based control
IO.puts("1a. Priority-based control strategy...")
Blackboard.set_control_strategy(:priority)

Blackboard.post_frame(%{id: "task_low", type: :task, priority: 1, content: %{name: "Low priority"}})
Blackboard.post_frame(%{id: "task_high", type: :task, priority: 10, content: %{name: "High priority"}})
Blackboard.post_frame(%{id: "task_med", type: :task, priority: 5, content: %{name: "Medium priority"}})

next_frame = Blackboard.get_next_frame()
IO.puts("  Next frame (priority): #{next_frame.id} (priority: #{next_frame.priority})")

# FIFO control
IO.puts("\n1b. FIFO control strategy...")
Blackboard.clear()
Blackboard.set_control_strategy(:fifo)

Blackboard.post_frame(%{id: "first", type: :task, content: %{order: 1}})
Process.sleep(10)
Blackboard.post_frame(%{id: "second", type: :task, content: %{order: 2}})
Process.sleep(10)
Blackboard.post_frame(%{id: "third", type: :task, content: %{order: 3}})

next_frame = Blackboard.get_next_frame()
IO.puts("  Next frame (FIFO): #{next_frame.id}")

# Custom control strategy
IO.puts("\n1c. Custom control strategy (shortest ID)...")
Blackboard.clear()

custom_strategy = fn frames ->
  frames
  |> Enum.min_by(&String.length(&1.id), fn -> nil end)
end

Blackboard.set_control_strategy({:custom, custom_strategy})

Blackboard.post_frame(%{id: "very_long_identifier", type: :task, content: %{}})
Blackboard.post_frame(%{id: "short", type: :task, content: %{}})
Blackboard.post_frame(%{id: "medium_id", type: :task, content: %{}})

next_frame = Blackboard.get_next_frame()
IO.puts("  Next frame (custom): #{next_frame.id} (length: #{String.length(next_frame.id)})")

# ===== 2. FRAME HISTORY & VERSIONING =====
IO.puts("\n=== 2. Frame History & Versioning ===\n")

Blackboard.clear()

# Create a frame and track its evolution
IO.puts("2a. Tracking frame evolution...")

Blackboard.post_frame(%{
  id: "evolving_hypothesis",
  type: :hypothesis,
  content: %{description: "Initial guess", confidence: 0.5, version: 1}
})

Blackboard.update_frame("evolving_hypothesis", %{
  content: %{description: "Refined hypothesis", confidence: 0.7, version: 2}
})

Process.sleep(10)

Blackboard.update_frame("evolving_hypothesis", %{
  content: %{description: "Final hypothesis", confidence: 0.95, version: 3}
})

history = Blackboard.get_frame_history("evolving_hypothesis")
IO.puts("  Frame history (#{length(history)} versions):")
Enum.each(history, fn version ->
  IO.puts("    v#{version.content.version}: confidence=#{version.content.confidence}")
end)

# ===== 3. COMPLEX FILTERING & QUERIES =====
IO.puts("\n=== 3. Complex Filtering & Queries ===\n")

Blackboard.clear()

# Post diverse frames
frames_data = [
  %{id: "hyp_1", type: :hypothesis, confidence: 0.9, domain: "search"},
  %{id: "hyp_2", type: :hypothesis, confidence: 0.6, domain: "search"},
  %{id: "hyp_3", type: :hypothesis, confidence: 0.95, domain: "booking"},
  %{id: "data_1", type: :data, value: 100, category: "metrics"},
  %{id: "data_2", type: :data, value: 250, category: "metrics"},
  %{id: "goal_1", type: :goal, priority: :high, domain: "search"}
]

Enum.each(frames_data, &Blackboard.post_frame/1)

# Complex filter: high-confidence search hypotheses
IO.puts("3a. Complex filter: high-confidence search hypotheses...")

high_conf_search = Blackboard.filter_frames(fn frame ->
  frame.type == :hypothesis &&
  Map.get(frame, :confidence, 0) > 0.8 &&
  Map.get(frame, :domain) == "search"
end)

IO.puts("  Found #{length(high_conf_search)} frames:")
Enum.each(high_conf_search, fn f ->
  IO.puts("    - #{f.id}: confidence=#{f.confidence}")
end)

# Search by value range
IO.puts("\n3b. Search by value range...")

high_value_data = Blackboard.search_frames(fn frame ->
  frame.type == :data &&
  Map.has_key?(frame, :value) &&
  frame.value > 200
end)

IO.puts("  Found #{length(high_value_data)} high-value data frames")

# ===== 4. PERSISTENCE & RECOVERY =====
IO.puts("\n=== 4. Persistence & Recovery ===\n")

IO.puts("4a. Saving blackboard state...")
{:ok, save_path} = Blackboard.save_to_disk()
IO.puts("  Saved to: #{save_path}")

original_count = Blackboard.get_stats().total_frames
IO.puts("  Original frame count: #{original_count}")

IO.puts("\n4b. Clearing and reloading...")
Blackboard.clear()
IO.puts("  After clear: #{Blackboard.get_stats().total_frames} frames")

{:ok, loaded_count} = Blackboard.load_from_disk(save_path)
IO.puts("  Loaded #{loaded_count} frames")
IO.puts("  After load: #{Blackboard.get_stats().total_frames} frames")

# Cleanup
File.rm(save_path)

# ===== 5. CONCURRENT FRAME PROCESSING =====
IO.puts("\n=== 5. Concurrent Frame Processing ===\n")

Blackboard.clear()

IO.puts("5a. Concurrent frame posting...")

# Spawn multiple processes posting frames
tasks = Enum.map(1..20, fn i ->
  Task.async(fn ->
    Blackboard.post_frame(%{
      id: "concurrent_#{i}",
      type: :data,
      content: %{thread: i, timestamp: System.system_time(:millisecond)}
    })
  end)
end)

Task.await_many(tasks)
IO.puts("  ✓ Posted 20 frames concurrently")

# Concurrent reads
IO.puts("\n5b. Concurrent frame reading...")

read_tasks = Enum.map(1..10, fn i ->
  Task.async(fn ->
    Blackboard.get_frame("concurrent_#{i * 2}")
  end)
end)

results = Task.await_many(read_tasks)
successful_reads = Enum.count(results, & &1 != nil)
IO.puts("  ✓ Successful reads: #{successful_reads}/10")

# ===== 6. DEPENDENCY GRAPHS =====
IO.puts("\n=== 6. Dependency Graphs ===\n")

Blackboard.clear()

# Create a dependency tree
IO.puts("6a. Building dependency tree...")

Blackboard.post_frame(%{id: "root_goal", type: :goal, content: %{name: "Main Goal"}})
Blackboard.post_frame(%{id: "plan_a", type: :plan, content: %{name: "Plan A"}})
Blackboard.post_frame(%{id: "plan_b", type: :plan, content: %{name: "Plan B"}})
Blackboard.post_frame(%{id: "task_1", type: :task, content: %{name: "Task 1"}})
Blackboard.post_frame(%{id: "task_2", type: :task, content: %{name: "Task 2"}})
Blackboard.post_frame(%{id: "result", type: :result, content: %{name: "Final Result"}})

# Build dependency relationships
Blackboard.add_dependency("plan_a", "root_goal")
Blackboard.add_dependency("plan_b", "root_goal")
Blackboard.add_dependency("task_1", "plan_a")
Blackboard.add_dependency("task_2", "plan_b")
Blackboard.add_dependency("result", "task_1")
Blackboard.add_dependency("result", "task_2")

# Traverse dependency chain
chain = Blackboard.get_dependency_chain("result")
IO.puts("  Dependency chain for 'result': #{inspect(chain)}")

# ===== 7. METADATA & ANNOTATIONS =====
IO.puts("\n=== 7. Rich Metadata & Annotations ===\n")

frame_id = "annotated_frame"

Blackboard.post_frame(%{
  id: frame_id,
  type: :hypothesis,
  content: %{description: "Complex reasoning"}
})

# Add comprehensive metadata
Blackboard.add_metadata(frame_id, %{
  author: "reasoning_engine_v3",
  created_by: "agent_007",
  confidence_source: "bayesian_network",
  processing_time_ms: 234,
  resource_usage: %{cpu: 12, memory_mb: 45}
})

# Add reasoning trace
Blackboard.add_annotation(frame_id, "Step 1: Analyzed user input patterns")
Blackboard.add_annotation(frame_id, "Step 2: Cross-referenced with historical data")
Blackboard.add_annotation(frame_id, "Step 3: Applied Bayesian inference")
Blackboard.add_annotation(frame_id, "Step 4: Validated against constraints")

enriched_frame = Blackboard.get_frame(frame_id)
IO.puts("  Metadata fields: #{map_size(enriched_frame.metadata)}")
IO.puts("  Annotation count: #{length(enriched_frame.annotations)}")

IO.puts("\n  Reasoning trace:")
Enum.each(enriched_frame.annotations, fn annotation ->
  IO.puts("    • #{annotation}")
end)

# ===== 8. FINAL STATISTICS =====
IO.puts("\n=== 8. Final Statistics ===\n")

stats = Blackboard.get_stats()

IO.puts("Blackboard Summary:")
IO.puts("  Total frames: #{stats.total_frames}")
IO.puts("  Frame types: #{map_size(stats.frame_types)}")
IO.puts("  Knowledge sources: #{stats.knowledge_sources_count}")

IO.puts("\n  Frame type distribution:")
Enum.each(stats.frame_types, fn {type, count} ->
  IO.puts("    #{type}: #{count}")
end)

state = Blackboard.get_state()
IO.puts("\n  Control strategy: #{inspect(state.control_strategy)}")

IO.puts("\n=== Advanced Examples Complete ===\n")
