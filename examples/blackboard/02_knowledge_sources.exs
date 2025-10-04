#!/usr/bin/env elixir

# Knowledge Sources Example
# Demonstrates how knowledge sources (KS) register and react to blackboard changes

Mix.install([
  {:prismatic, path: "../..", override: true}
])

alias Prismatic.Blackboard

IO.puts("\n=== Knowledge Sources Example ===\n")

# Start the blackboard
{:ok, _pid} = Blackboard.start_link([])

IO.puts("✓ Blackboard started")

# 1. Register knowledge sources
IO.puts("\n1. Registering knowledge sources...")

:ok = Blackboard.register_ks(IntentClassifierKS)
:ok = Blackboard.register_ks(QueryAnalyzerKS)
:ok = Blackboard.register_ks(ResultRankerKS)

registered = Blackboard.list_knowledge_sources()
IO.puts("Registered KS: #{inspect(registered)}")

# 2. Register a KS with activation trigger
IO.puts("\n2. Registering KS with activation trigger...")

goal_planner_config = %{
  module: GoalPlannerKS,
  trigger: fn frames ->
    # Activate when we have a goal frame
    Enum.any?(frames, fn f -> f.type == :goal end)
  end
}

:ok = Blackboard.register_ks_with_config(goal_planner_config)
IO.puts("✓ Registered GoalPlannerKS with trigger")

# 3. Post a goal frame to trigger activation
IO.puts("\n3. Posting goal frame to trigger KS activation...")

:ok = Blackboard.post_frame(%{
  id: "goal_001",
  type: :goal,
  content: %{
    objective: "Find best restaurant for dinner",
    constraints: ["Italian cuisine", "within 5 miles", "good reviews"]
  }
})

# Check activation history
activations = Blackboard.get_activation_history()
IO.puts("Activations triggered: #{length(activations)}")

if length(activations) > 0 do
  IO.inspect(List.first(activations), label: "Latest activation")
end

# 4. Register a conditional KS
IO.puts("\n4. Registering conditional KS...")

confidence_booster_config = %{
  module: ConfidenceBoosterKS,
  trigger: fn frames ->
    # Activate when we have a hypothesis with low confidence
    Enum.any?(frames, fn f ->
      f.type == :hypothesis &&
      Map.has_key?(f, :content) &&
      Map.has_key?(f.content, :confidence) &&
      f.content.confidence < 0.8
    end)
  end
}

:ok = Blackboard.register_ks_with_config(confidence_booster_config)

# 5. Post low-confidence hypothesis
IO.puts("\n5. Posting low-confidence hypothesis...")

:ok = Blackboard.post_frame(%{
  id: "hypothesis_low",
  type: :hypothesis,
  content: %{
    description: "User wants pizza",
    confidence: 0.65
  }
})

activations = Blackboard.get_activation_history()
IO.puts("Total activations: #{length(activations)}")

# Show which KS were activated
activation_counts = Blackboard.get_stats().activation_counts
IO.inspect(activation_counts, label: "Activation counts by KS")

# 6. Complex trigger - multiple conditions
IO.puts("\n6. Registering KS with complex trigger...")

plan_executor_config = %{
  module: PlanExecutorKS,
  trigger: fn frames ->
    # Activate when we have both a goal and a plan
    has_goal = Enum.any?(frames, fn f -> f.type == :goal end)
    has_plan = Enum.any?(frames, fn f -> f.type == :plan end)

    has_goal && has_plan
  end
}

:ok = Blackboard.register_ks_with_config(plan_executor_config)

# 7. Post a plan to trigger the executor
IO.puts("\n7. Posting plan frame...")

:ok = Blackboard.post_frame(%{
  id: "plan_001",
  type: :plan,
  content: %{
    steps: [
      "Search for Italian restaurants",
      "Filter by distance",
      "Rank by reviews",
      "Present top 3 options"
    ]
  }
})

# 8. Check final state
IO.puts("\n8. Final blackboard state...")

stats = Blackboard.get_stats()
IO.puts("\nFinal Statistics:")
IO.puts("  Total frames: #{stats.total_frames}")
IO.puts("  Knowledge sources: #{stats.knowledge_sources_count}")
IO.puts("  Total activations: #{map_size(stats.activation_counts)}")

IO.puts("\nActivation Details:")
Enum.each(stats.activation_counts, fn {ks, count} ->
  IO.puts("  #{ks}: #{count} activations")
end)

# 9. Unregister a KS
IO.puts("\n9. Unregistering a knowledge source...")

:ok = Blackboard.unregister_ks(ResultRankerKS)
remaining_ks = Blackboard.list_knowledge_sources()
IO.puts("Remaining KS: #{inspect(remaining_ks)}")

IO.puts("\n=== Example Complete ===\n")
