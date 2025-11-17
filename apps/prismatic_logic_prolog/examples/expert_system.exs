#!/usr/bin/env elixir

# Expert System Example
# Demonstrates rule-based reasoning for decision making
#
# Run with: mix run examples/expert_system.exs

IO.puts("""
================================================================================
Expert System: Animal Classification
================================================================================

This example demonstrates a simple expert system that classifies animals
based on their characteristics using rule-based reasoning.

================================================================================
""")

{:ok, kb} = PrismaticLogicProlog.start_link()

# ==============================================================================
# KNOWLEDGE BASE: Animal Characteristics
# ==============================================================================

IO.puts("Building animal knowledge base...")

# Physical characteristics
characteristics = [
  # Mammals
  {:compound, :has_hair, [{:atom, :dog}]},
  {:compound, :has_hair, [{:atom, :cat}]},
  {:compound, :has_hair, [{:atom, :lion}]},
  {:compound, :gives_milk, [{:atom, :dog}]},
  {:compound, :gives_milk, [{:atom, :cat}]},
  {:compound, :gives_milk, [{:atom, :lion}]},

  # Birds
  {:compound, :has_feathers, [{:atom, :eagle}]},
  {:compound, :has_feathers, [{:atom, :penguin}]},
  {:compound, :lays_eggs, [{:atom, :eagle}]},
  {:compound, :lays_eggs, [{:atom, :penguin}]},
  {:compound, :can_fly, [{:atom, :eagle}]},

  # Fish
  {:compound, :has_scales, [{:atom, :salmon}]},
  {:compound, :has_scales, [{:atom, :shark}]},
  {:compound, :lives_in_water, [{:atom, :salmon}]},
  {:compound, :lives_in_water, [{:atom, :shark}]},
  {:compound, :lives_in_water, [{:atom, :penguin}]},

  # Specific behaviors
  {:compound, :is_carnivore, [{:atom, :lion}]},
  {:compound, :is_carnivore, [{:atom, :eagle}]},
  {:compound, :is_carnivore, [{:atom, :shark}]},
  {:compound, :is_pet, [{:atom, :dog}]},
  {:compound, :is_pet, [{:atom, :cat}]},

  # Sizes
  {:compound, :is_large, [{:atom, :lion}]},
  {:compound, :is_large, [{:atom, :eagle}]},
  {:compound, :is_large, [{:atom, :shark}]},
  {:compound, :is_small, [{:atom, :cat}]},
  {:compound, :is_small, [{:atom, :dog}]}
]

Enum.each(characteristics, &PrismaticLogicProlog.assert(kb, &1))

IO.puts("✓ Asserted #{length(characteristics)} characteristics\n")

# ==============================================================================
# CLASSIFICATION RULES
# ==============================================================================

IO.puts("Defining classification rules...")

# Rule: mammal(X) :- has_hair(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :mammal, [{:var, "X"}]},
  [{:compound, :has_hair, [{:var, "X"}]}]
)

# Rule: mammal(X) :- gives_milk(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :mammal, [{:var, "X"}]},
  [{:compound, :gives_milk, [{:var, "X"}]}]
)

# Rule: bird(X) :- has_feathers(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :bird, [{:var, "X"}]},
  [{:compound, :has_feathers, [{:var, "X"}]}]
)

# Rule: fish(X) :- has_scales(X), lives_in_water(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :fish, [{:var, "X"}]},
  [
    {:compound, :has_scales, [{:var, "X"}]},
    {:compound, :lives_in_water, [{:var, "X"}]}
  ]
)

# Rule: predator(X) :- is_carnivore(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :predator, [{:var, "X"}]},
  [{:compound, :is_carnivore, [{:var, "X"}]}]
)

# Rule: dangerous(X) :- predator(X), is_large(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :dangerous, [{:var, "X"}]},
  [
    {:compound, :predator, [{:var, "X"}]},
    {:compound, :is_large, [{:var, "X"}]}
  ]
)

# Rule: safe_pet(X) :- is_pet(X), is_small(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :safe_pet, [{:var, "X"}]},
  [
    {:compound, :is_pet, [{:var, "X"}]},
    {:compound, :is_small, [{:var, "X"}]}
  ]
)

# Rule: flightless_bird(X) :- bird(X), lives_in_water(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :flightless_bird, [{:var, "X"}]},
  [
    {:compound, :bird, [{:var, "X"}]},
    {:compound, :lives_in_water, [{:var, "X"}]}
  ]
)

# Rule: apex_predator(X) :- predator(X), is_large(X), lives_in_water(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :apex_predator, [{:var, "X"}]},
  [
    {:compound, :predator, [{:var, "X"}]},
    {:compound, :is_large, [{:var, "X"}]},
    {:compound, :lives_in_water, [{:var, "X"}]}
  ]
)

IO.puts("✓ Defined 9 classification rules\n")

# ==============================================================================
# QUERIES: Classification
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("CLASSIFICATION QUERIES\n")

queries = [
  {"Which animals are mammals?", {:compound, :mammal, [{:var, "X"}]}},
  {"Which animals are birds?", {:compound, :bird, [{:var, "X"}]}},
  {"Which animals are fish?", {:compound, :fish, [{:var, "X"}]}},
  {"Which animals are predators?", {:compound, :predator, [{:var, "X"}]}},
  {"Which animals are dangerous?", {:compound, :dangerous, [{:var, "X"}]}},
  {"Which animals are safe pets?", {:compound, :safe_pet, [{:var, "X"}]}},
  {"Which birds are flightless?", {:compound, :flightless_bird, [{:var, "X"}]}},
  {"Which animals are apex predators?", {:compound, :apex_predator, [{:var, "X"}]}}
]

Enum.each(queries, fn {question, goal} ->
  IO.puts("Q: #{question}")

  solutions = PrismaticLogicProlog.find_all(kb, goal, max_depth: 100)

  if length(solutions) > 0 do
    animals = Enum.map(solutions, fn %{"X" => {:atom, animal}} -> animal end)
    |> Enum.uniq()
    |> Enum.sort()

    IO.puts("A: #{Enum.join(animals, ", ")}\n")
  else
    IO.puts("A: None found\n")
  end
end)

# ==============================================================================
# SPECIFIC ANIMAL ANALYSIS
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("SPECIFIC ANIMAL ANALYSIS\n")

animals = [:dog, :cat, :lion, :eagle, :penguin, :salmon, :shark]

Enum.each(animals, fn animal ->
  IO.puts("Analyzing: #{animal}")

  # Check all classifications
  classifications = [
    {:mammal, "Mammal"},
    {:bird, "Bird"},
    {:fish, "Fish"},
    {:predator, "Predator"},
    {:dangerous, "Dangerous"},
    {:safe_pet, "Safe Pet"},
    {:flightless_bird, "Flightless Bird"},
    {:apex_predator, "Apex Predator"}
  ]

  matching = Enum.filter(classifications, fn {predicate, _label} ->
    PrismaticLogicProlog.exists?(
      kb,
      {:compound, predicate, [{:atom, animal}]},
      max_depth: 100
    )
  end)

  if length(matching) > 0 do
    labels = Enum.map(matching, fn {_pred, label} -> label end)
    IO.puts("  Classifications: #{Enum.join(labels, ", ")}")
  else
    IO.puts("  Classifications: None")
  end

  IO.puts("")
end)

# ==============================================================================
# DIAGNOSTIC QUERIES
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("DIAGNOSTIC QUERIES\n")

# Complex multi-criteria query
IO.puts("Find animals that are:")
IO.puts("  - Mammals")
IO.puts("  - Carnivores")
IO.puts("  - Large\n")

complex_query = PrismaticLogicProlog.query_all(
  kb,
  [
    {:compound, :mammal, [{:var, "X"}]},
    {:compound, :is_carnivore, [{:var, "X"}]},
    {:compound, :is_large, [{:var, "X"}]}
  ],
  max_depth: 100
)
|> Enum.to_list()

if length(complex_query) > 0 do
  animals = Enum.map(complex_query, fn %{"X" => {:atom, animal}} -> animal end)
  |> Enum.uniq()

  IO.puts("Result: #{Enum.join(animals, ", ")}")
  IO.puts("Expected: lion\n")
end

# Another complex query
IO.puts("Find animals that live in water but are NOT fish:")

water_animals = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :lives_in_water, [{:var, "X"}]},
  max_depth: 100
)
|> Enum.map(fn %{"X" => {:atom, animal}} -> animal end)
|> Enum.uniq()

fish = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :fish, [{:var, "X"}]},
  max_depth: 100
)
|> Enum.map(fn %{"X" => {:atom, animal}} -> animal end)
|> Enum.uniq()

non_fish_water = Enum.filter(water_animals, fn animal ->
  animal not in fish
end)

IO.puts("Result: #{Enum.join(non_fish_water, ", ")}")
IO.puts("Expected: penguin\n")

# ==============================================================================
# EXPLANATION SYSTEM
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("EXPLANATION SYSTEM\n")

defmodule ExpertExplainer do
  def explain_classification(kb, animal, classification) do
    IO.puts("Why is #{animal} classified as #{classification}?")

    # Find the rule that matches
    case classification do
      :mammal ->
        cond do
          exists?(kb, :has_hair, animal) ->
            IO.puts("  Because: #{animal} has hair")
          exists?(kb, :gives_milk, animal) ->
            IO.puts("  Because: #{animal} gives milk")
          true ->
            IO.puts("  Not classified as mammal")
        end

      :dangerous ->
        if exists?(kb, :predator, animal) and exists?(kb, :is_large, animal) do
          IO.puts("  Because: #{animal} is a predator AND is large")
          IO.puts("    - Predator because: #{animal} is a carnivore")
          IO.puts("    - Large: explicitly stated")
        else
          IO.puts("  Not classified as dangerous")
        end

      :apex_predator ->
        checks = [
          {:predator, exists?(kb, :predator, animal)},
          {:is_large, exists?(kb, :is_large, animal)},
          {:lives_in_water, exists?(kb, :lives_in_water, animal)}
        ]

        all_true = Enum.all?(checks, fn {_key, value} -> value end)

        if all_true do
          IO.puts("  Because ALL of the following are true:")
          Enum.each(checks, fn {key, _value} ->
            IO.puts("    ✓ #{key}")
          end)
        else
          IO.puts("  Not classified as apex predator")
          IO.puts("  Failed checks:")
          Enum.each(checks, fn {key, value} ->
            if not value do
              IO.puts("    ✗ #{key}")
            end
          end)
        end

      _ ->
        IO.puts("  Unknown classification")
    end
  end

  defp exists?(kb, predicate, animal) do
    PrismaticLogicProlog.exists?(
      kb,
      {:compound, predicate, [{:atom, animal}]},
      max_depth: 100
    )
  end
end

ExpertExplainer.explain_classification(kb, :lion, :mammal)
IO.puts("")
ExpertExplainer.explain_classification(kb, :lion, :dangerous)
IO.puts("")
ExpertExplainer.explain_classification(kb, :shark, :apex_predator)
IO.puts("")
ExpertExplainer.explain_classification(kb, :eagle, :apex_predator)
IO.puts("")

# ==============================================================================
# SUMMARY
# ==============================================================================

IO.puts(String.duplicate("=", 80))
stats = PrismaticLogicProlog.stats(kb)
IO.puts("Knowledge Base Statistics:")
IO.puts("  Total clauses: #{stats.clause_count}")
IO.puts("  Memory usage: #{Float.round(stats.table_size / 1024, 2)} KB")

IO.puts("""

================================================================================
Example Complete!
================================================================================

This example demonstrated expert system capabilities:
  ✓ Knowledge base with facts and rules
  ✓ Classification via rule chaining
  ✓ Multi-criteria queries
  ✓ Diagnostic reasoning
  ✓ Explanation generation

Key Concepts:
  • Facts represent domain knowledge
  • Rules encode classification logic
  • Queries combine multiple criteria
  • Explanations trace rule application

Expert System Architecture:
  1. Facts: Observable characteristics
  2. Rules: Classification logic
  3. Inference: Derive conclusions
  4. Explanation: Justify results

Try extending this example:
  • Add more animals and characteristics
  • Implement confidence scores
  • Add user interaction (ask questions)
  • Build a medical diagnosis system
  • Create a product recommendation engine

Common Expert System Applications:
  • Medical diagnosis
  • Technical troubleshooting
  • Financial planning
  • Product configuration
  • Risk assessment
""")
