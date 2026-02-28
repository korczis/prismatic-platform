#!/usr/bin/env elixir

# Advanced PrismaticTraits Demo Script
# Demonstrates the full power of 947 psychological trait modules

alias PrismaticTraits.{Manager, Cognitive, Emotional, Behavioral}

IO.puts("🧠 PrismaticTraits Advanced Demo")
IO.puts("=" |> String.duplicate(50))
IO.puts("Total traits available: #{PrismaticTraits.stats().total_traits}")
IO.puts("Categories: #{length(PrismaticTraits.categories())}")

# Demo 1: Create a complex AI personality
IO.puts("\n🎭 Demo 1: Complex AI Personality Creation")

# Check if traits exist before using them
analytical_available = PrismaticTraits.exists?(:cognitive, :analytical)
calm_available = PrismaticTraits.exists?(:emotional, :calm)
assertive_available = PrismaticTraits.exists?(:behavioral, :assertive)

IO.puts("Analytical trait available: #{analytical_available}")
IO.puts("Calm trait available: #{calm_available}")
IO.puts("Assertive trait available: #{assertive_available}")

if analytical_available and calm_available do
  # Create a sophisticated AI personality for a technical advisor
  traits = Manager.new([
    {PrismaticTraits.Cognitive.Analytical,
     %PrismaticTraits.Cognitive.Analytical{
       logical_thinking: 0.95,
       detail_focus: 0.85,
       systematic_approach: 0.90,
       objectivity: 0.88,
       skepticism: 0.75
     }},
    {PrismaticTraits.Emotional.Calm,
     %PrismaticTraits.Emotional.Calm{
       serenity: 0.80,
       composure: 0.85,
       emotional_stability: 0.88,
       stress_tolerance: 0.82,
       tranquility: 0.78
     }}
  ])

  # Add behavioral traits if available
  if assertive_available do
    traits = Manager.add_trait(traits, PrismaticTraits.Behavioral.Assertive)
  end

  IO.puts("✅ Created complex AI personality with #{map_size(traits)} traits")

  # Demo 2: Event-driven trait evolution
  IO.puts("\n⚡ Demo 2: Event-Driven Trait Evolution")

  # Simulate a challenging technical problem
  evolved_traits = Manager.process_event(traits, %{
    type: :complex_technical_challenge,
    difficulty: :high,
    domain: :artificial_intelligence
  })

  # Check if traits evolved
  original_analytical = traits[PrismaticTraits.Cognitive.Analytical].logical_thinking
  evolved_analytical = evolved_traits[PrismaticTraits.Cognitive.Analytical].logical_thinking

  IO.puts("Original analytical thinking: #{Float.round(original_analytical * 100, 1)}%")
  IO.puts("Evolved analytical thinking: #{Float.round(evolved_analytical * 100, 1)}%")
  IO.puts("Trait evolution: #{if evolved_analytical > original_analytical, do: "Enhanced! 📈", else: "Maintained 📊"}")

  # Demo 3: Contextual adaptation
  IO.puts("\n🎯 Demo 3: Contextual Adaptation")

  technical_context = %{topic: :technical, complexity: :high, audience: :experts}
  casual_context = %{topic: :personal, complexity: :low, audience: :general}

  technical_weights = Manager.calculate_weights(traits, technical_context)
  casual_weights = Manager.calculate_weights(traits, casual_context)

  IO.puts("Technical context weights:")
  Enum.each(technical_weights, fn {module, weight} ->
    trait_name = module.name()
    IO.puts("  #{trait_name}: #{Float.round(weight * 100, 1)}%")
  end)

  # Demo 4: System message generation
  IO.puts("\n💬 Demo 4: LLM System Message Generation")

  system_msg = Manager.to_system_message(
    evolved_traits,
    technical_context,
    name: "AdvancedAI",
    format: :detailed,
    include_weights: true
  )

  IO.puts("Generated system message (first 300 chars):")
  IO.puts("#{String.slice(system_msg, 0, 300)}...")

  # Demo 5: Trait compatibility analysis
  IO.puts("\n🤝 Demo 5: Trait Compatibility Analysis")

  analytical_trait = PrismaticTraits.Cognitive.Analytical
  compatible_traits = Manager.compatible_with(traits, analytical_trait)
  opposing_traits = Manager.opposing_to(traits, analytical_trait)

  IO.puts("Traits compatible with Analytical:")
  Enum.each(compatible_traits, fn trait_module ->
    IO.puts("  ✅ #{trait_module.name()}")
  end)

  IO.puts("Traits opposing Analytical:")
  Enum.each(opposing_traits, fn trait_module ->
    IO.puts("  ⚔️ #{trait_module.name()}")
  end)

  # Demo 6: Performance at scale
  IO.puts("\n🚀 Demo 6: Performance Validation")

  start_time = System.monotonic_time()

  # Process 1000 events
  final_traits = Enum.reduce(1..1000, evolved_traits, fn i, acc ->
    event_type = Enum.random([:challenge, :success, :learning, :innovation])
    Manager.process_event(acc, %{type: event_type, iteration: i})
  end)

  end_time = System.monotonic_time()
  duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

  IO.puts("Processed 1000 events in #{duration_ms}ms")
  IO.puts("Average: #{Float.round(duration_ms / 1000, 2)}ms per event")

  # Check final trait evolution
  final_analytical = final_traits[PrismaticTraits.Cognitive.Analytical].logical_thinking
  total_evolution = final_analytical - original_analytical

  IO.puts("Total analytical evolution: #{Float.round(total_evolution * 100, 1)} percentage points")

  # Demo 7: Dominant trait analysis
  IO.puts("\n👑 Demo 7: Dominant Trait Analysis")

  {dominant_module, dominant_weight} = Manager.dominant_trait(final_traits, technical_context)
  IO.puts("Dominant trait: #{dominant_module.name()}")
  IO.puts("Dominance weight: #{Float.round(dominant_weight * 100, 1)}%")

  # Demo 8: Collection statistics
  IO.puts("\n📊 Demo 8: Collection Statistics")

  stats = Manager.stats(final_traits)
  IO.puts("Final collection stats:")
  IO.puts("  Total traits: #{stats.total_traits}")
  IO.puts("  By type:")
  Enum.each(stats.by_type, fn {type, count} ->
    IO.puts("    #{type}: #{count}")
  end)

else
  IO.puts("❌ Required traits not available for full demo")
end

IO.puts("\n🎉 Demo Complete!")
IO.puts("PrismaticTraits demonstrates comprehensive psychological modeling")
IO.puts("ready for advanced AI personality creation.")