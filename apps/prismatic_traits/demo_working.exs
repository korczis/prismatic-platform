#!/usr/bin/env elixir

# Working PrismaticTraits Demo
# Demonstrates the psychological trait library with actual migrated modules

IO.puts("🧠 PrismaticTraits Working Demo")
IO.puts("=" |> String.duplicate(50))

# Demo 1: Library Statistics
IO.puts("\n📊 Demo 1: Library Statistics")

stats = PrismaticTraits.stats()
IO.puts("Total traits: #{stats.total_traits}")
IO.puts("Total categories: #{stats.total_categories}")
IO.puts("Version: #{stats.version}")
IO.puts("Source: #{stats.source}")

# Demo 2: Category Exploration
IO.puts("\n📚 Demo 2: Category Exploration")

categories = PrismaticTraits.categories()
IO.puts("All #{length(categories)} categories:")

Enum.each(categories, fn category ->
  traits = PrismaticTraits.list_category(category)
  count = length(traits)
  if count > 0 do
    IO.puts("  #{category}: #{count} traits")
  end
end)

# Demo 3: Cognitive Traits
IO.puts("\n🧠 Demo 3: Cognitive Traits Sample")

cognitive_traits = PrismaticTraits.list_category(:cognitive)
IO.puts("Found #{length(cognitive_traits)} cognitive traits")
IO.puts("Sample cognitive traits:")
cognitive_traits |> Enum.take(10) |> Enum.each(fn trait ->
  IO.puts("  - #{inspect(trait)}")
end)

# Demo 4: Emotional Traits
IO.puts("\n💖 Demo 4: Emotional Traits Sample")

emotional_traits = PrismaticTraits.list_category(:emotional)
IO.puts("Found #{length(emotional_traits)} emotional traits")
IO.puts("Sample emotional traits:")
emotional_traits |> Enum.take(10) |> Enum.each(fn trait ->
  IO.puts("  - #{inspect(trait)}")
end)

# Demo 5: Behavioral Traits
IO.puts("\n🎭 Demo 5: Behavioral Traits Sample")

behavioral_traits = PrismaticTraits.list_category(:behavioral)
IO.puts("Found #{length(behavioral_traits)} behavioral traits")
IO.puts("Sample behavioral traits:")
behavioral_traits |> Enum.take(10) |> Enum.each(fn trait ->
  IO.puts("  - #{inspect(trait)}")
end)

# Demo 6: Search Functionality
IO.puts("\n🔍 Demo 6: Trait Search")

searches = ["analytical", "calm", "creative", "social", "leader"]

Enum.each(searches, fn query ->
  results = PrismaticTraits.search(query)
  IO.puts("Search '#{query}': #{length(results)} results")
  if length(results) > 0 do
    results |> Enum.take(3) |> Enum.each(fn trait ->
      IO.puts("    - #{inspect(trait)}")
    end)
  end
end)

# Demo 7: Manager Usage with Real Traits
IO.puts("\n⚙️ Demo 7: Trait Manager")

alias PrismaticTraits.Manager

# Get actual trait modules
cognitive_list = PrismaticTraits.list_category(:cognitive)
emotional_list = PrismaticTraits.list_category(:emotional)

if length(cognitive_list) > 0 and length(emotional_list) > 0 do
  # Take first available traits
  cognitive_trait = Enum.at(cognitive_list, 0)
  emotional_trait = Enum.at(emotional_list, 0)

  IO.puts("Using traits:")
  IO.puts("  Cognitive: #{inspect(cognitive_trait)}")
  IO.puts("  Emotional: #{inspect(emotional_trait)}")

  # Create trait collection
  traits = Manager.new([])
  traits = Manager.add_trait(traits, cognitive_trait)
  traits = Manager.add_trait(traits, emotional_trait)

  IO.puts("Created collection with #{map_size(traits)} traits")

  # Process events
  events = [
    %{type: :challenge, difficulty: :high},
    %{type: :success, magnitude: :significant},
    %{type: :learning, domain: :technical}
  ]

  evolved_traits = Enum.reduce(events, traits, fn event, acc ->
    Manager.process_event(acc, event)
  end)

  IO.puts("Processed #{length(events)} events")

  # Calculate weights
  context = %{topic: :technical, complexity: :high}
  weights = Manager.calculate_weights(evolved_traits, context)

  IO.puts("Contextual weights:")
  Enum.each(weights, fn {module, weight} ->
    IO.puts("  #{inspect(module)}: #{Float.round(weight * 100, 1)}%")
  end)

  # Generate system message
  system_msg = Manager.to_system_message(
    evolved_traits,
    context,
    name: "AIAssistant",
    format: :minimal
  )

  IO.puts("\nGenerated system message:")
  IO.puts("#{system_msg}")

  # Collection stats
  stats = Manager.stats(evolved_traits)
  IO.puts("\nCollection statistics:")
  IO.puts("  Total traits: #{stats.total_traits}")
  if map_size(stats.by_type) > 0 do
    IO.puts("  By type:")
    Enum.each(stats.by_type, fn {type, count} ->
      IO.puts("    #{type}: #{count}")
    end)
  end
else
  IO.puts("No traits available in cognitive or emotional categories")
end

# Demo 8: Performance Test
IO.puts("\n🚀 Demo 8: Performance Test")

if length(cognitive_list) > 0 do
  trait_module = Enum.at(cognitive_list, 0)
  traits = Manager.new([{trait_module, trait_module.new_state()}])

  start_time = System.monotonic_time()

  # Process 100 events
  _final = Enum.reduce(1..100, traits, fn i, acc ->
    event = %{type: :iteration, number: i}
    Manager.process_event(acc, event)
  end)

  end_time = System.monotonic_time()
  duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

  IO.puts("Processed 100 events in #{duration_ms}ms")
  IO.puts("Average: #{Float.round(duration_ms / 100, 3)}ms per event")
end

IO.puts("\n🎉 Demo Complete!")
IO.puts("PrismaticTraits successfully demonstrates:")
IO.puts("  ✅ #{stats.total_traits} trait modules loaded")
IO.puts("  ✅ #{stats.total_categories} psychological categories")
IO.puts("  ✅ Event-driven trait evolution")
IO.puts("  ✅ Contextual weight calculation")
IO.puts("  ✅ LLM system message generation")
IO.puts("  ✅ Search and discovery functionality")
IO.puts("\nReady for production AI personality modeling! 🚀")
