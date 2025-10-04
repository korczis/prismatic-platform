#!/usr/bin/env elixir

# Multi-Agent Collaboration Example
# Demonstrates how multiple agents collaborate via the Blackboard

Mix.install([
  {:prismatic, path: "../..", override: true}
])

alias Prismatic.Blackboard

IO.puts("\n=== Multi-Agent Collaboration Example ===\n")

# Start the blackboard
{:ok, _pid} = Blackboard.start_link([])
IO.puts("✓ Blackboard started")

# Define agent behaviors
defmodule SearchAgent do
  def execute(query) do
    IO.puts("  🔍 SearchAgent: Analyzing query '#{query}'")
    Process.sleep(100)

    Prismatic.Blackboard.post_frame(%{
      id: "search_analysis_#{:rand.uniform(1000)}",
      type: :hypothesis,
      content: %{
        query: query,
        intent: detect_intent(query),
        entities: extract_entities(query),
        confidence: 0.85
      },
      source: "SearchAgent"
    })
  end

  defp detect_intent(query) do
    cond do
      String.contains?(query, "restaurant") -> :find_restaurant
      String.contains?(query, "hotel") -> :find_accommodation
      String.contains?(query, "flight") -> :book_flight
      true -> :general_search
    end
  end

  defp extract_entities(query) do
    query
    |> String.split()
    |> Enum.filter(fn word -> String.length(word) > 3 end)
    |> Enum.map(&String.downcase/1)
  end
end

defmodule PlanningAgent do
  def execute(hypothesis) do
    IO.puts("  📋 PlanningAgent: Creating plan for #{hypothesis.content.intent}")
    Process.sleep(150)

    steps = case hypothesis.content.intent do
      :find_restaurant ->
        ["Search restaurants", "Filter by cuisine", "Rank by reviews"]
      :find_accommodation ->
        ["Search hotels", "Filter by location", "Sort by price"]
      :book_flight ->
        ["Search flights", "Compare prices", "Show best options"]
      _ ->
        ["Analyze query", "Search database", "Return results"]
    end

    Prismatic.Blackboard.post_frame(%{
      id: "plan_#{:rand.uniform(1000)}",
      type: :plan,
      content: %{
        goal: hypothesis.content.intent,
        steps: steps,
        estimated_time: length(steps) * 500
      },
      source: "PlanningAgent"
    })
  end
end

defmodule ExecutionAgent do
  def execute(plan) do
    IO.puts("  ⚙️  ExecutionAgent: Executing plan with #{length(plan.content.steps)} steps")

    results = Enum.map(plan.content.steps, fn step ->
      Process.sleep(50)
      IO.puts("     → #{step}")
      %{step: step, status: :completed, duration_ms: 50}
    end)

    Prismatic.Blackboard.post_frame(%{
      id: "result_#{:rand.uniform(1000)}",
      type: :result,
      content: %{
        plan_id: plan.id,
        status: :success,
        steps_completed: results,
        total_time_ms: length(results) * 50
      },
      source: "ExecutionAgent"
    })
  end
end

defmodule MonitorAgent do
  def start_monitoring(parent) do
    spawn(fn ->
      {:ok, _ref} = Prismatic.Blackboard.subscribe(:result)

      receive do
        {:blackboard_update, :result, frame} ->
          IO.puts("\n  📊 MonitorAgent: Task completed!")
          IO.inspect(frame.content, label: "    Result")
          send(parent, {:workflow_complete, frame})
      after
        10_000 -> :timeout
      end
    end)
  end
end

# Scenario: Restaurant Search Workflow
IO.puts("\n=== Scenario: Multi-Agent Restaurant Search ===\n")

# 1. Register knowledge sources with triggers
IO.puts("1. Registering agents as knowledge sources...")

Blackboard.register_ks_with_config(%{
  module: SearchAgent,
  trigger: fn frames ->
    # Don't auto-trigger for this example
    false
  end
})

Blackboard.register_ks_with_config(%{
  module: PlanningAgent,
  trigger: fn frames ->
    Enum.any?(frames, fn f ->
      f.type == :hypothesis && Map.get(f, :source) == "SearchAgent"
    end)
  end
})

Blackboard.register_ks_with_config(%{
  module: ExecutionAgent,
  trigger: fn frames ->
    Enum.any?(frames, fn f ->
      f.type == :plan && Map.get(f, :source) == "PlanningAgent"
    end)
  end
})

IO.puts("✓ Registered 3 agents")

# 2. Start monitoring
IO.puts("\n2. Starting monitoring agent...")
parent = self()
MonitorAgent.start_monitoring(parent)
Process.sleep(50)

# 3. Execute workflow
IO.puts("\n3. Starting workflow: User query -> Analysis -> Plan -> Execute\n")

query = "find Italian restaurant near me"
IO.puts("📝 User query: '#{query}'\n")

# Search agent analyzes query
SearchAgent.execute(query)
Process.sleep(200)

# Get the hypothesis
hypotheses = Blackboard.get_frames_by_type(:hypothesis)
hypothesis = List.first(hypotheses)

if hypothesis do
  IO.puts("\n✓ Hypothesis created:")
  IO.puts("  Intent: #{hypothesis.content.intent}")
  IO.puts("  Entities: #{inspect(hypothesis.content.entities)}")

  # Planning agent creates plan
  PlanningAgent.execute(hypothesis)
  Process.sleep(200)

  # Get the plan
  plans = Blackboard.get_frames_by_type(:plan)
  plan = List.first(plans)

  if plan do
    IO.puts("\n✓ Plan created:")
    IO.puts("  Steps: #{length(plan.content.steps)}")
    IO.puts("  Estimated time: #{plan.content.estimated_time}ms\n")

    # Execution agent executes plan
    ExecutionAgent.execute(plan)
  end
end

# 4. Wait for completion
receive do
  {:workflow_complete, result} ->
    IO.puts("\n✅ Workflow completed successfully!")
    IO.puts("   Total execution time: #{result.content.total_time_ms}ms")
after
  5000 ->
    IO.puts("\n❌ Workflow timeout")
end

# 5. Show frame dependencies
IO.puts("\n4. Frame dependency analysis...")

result_frames = Blackboard.get_frames_by_type(:result)
if length(result_frames) > 0 do
  result = List.first(result_frames)

  # Add dependencies
  if hypothesis do
    Blackboard.add_dependency(result.id, hypothesis.id)
  end

  plans = Blackboard.get_frames_by_type(:plan)
  if length(plans) > 0 do
    plan = List.first(plans)
    Blackboard.add_dependency(result.id, plan.id)
  end

  # Show dependency chain
  deps = Blackboard.get_dependencies(result.id)
  IO.puts("Result dependencies: #{inspect(deps)}")

  chain = Blackboard.get_dependency_chain(result.id)
  IO.puts("Full dependency chain: #{inspect(chain)}")
end

# 6. Final statistics
IO.puts("\n5. Workflow statistics...")

stats = Blackboard.get_stats()
IO.puts("\nFrames created:")
Enum.each(stats.frame_types, fn {type, count} ->
  IO.puts("  #{type}: #{count}")
end)

IO.puts("\nKnowledge source activations:")
Enum.each(stats.activation_counts, fn {ks, count} ->
  IO.puts("  #{ks}: #{count}")
end)

# 7. Save workflow state
IO.puts("\n6. Saving workflow state...")

{:ok, path} = Blackboard.save_to_disk()
IO.puts("✓ Saved to: #{path}")

IO.puts("\n=== Workflow Complete ===\n")
