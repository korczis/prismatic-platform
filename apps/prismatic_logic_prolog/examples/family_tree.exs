#!/usr/bin/env elixir

# Family Tree Example
# Demonstrates basic facts, rules, and queries
#
# Run with: mix run examples/family_tree.exs

IO.puts("""
================================================================================
Family Tree Reasoning Example
================================================================================
""")

# Start the knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

IO.puts("Setting up family tree...")

# ==============================================================================
# FACTS: Direct parent-child relationships
# ==============================================================================

facts = [
  # Generation 1 -> Generation 2
  {:compound, :parent, [{:atom, :george}, {:atom, :charles}]},
  {:compound, :parent, [{:atom, :george}, {:atom, :anne}]},
  {:compound, :parent, [{:atom, :elizabeth}, {:atom, :charles}]},
  {:compound, :parent, [{:atom, :elizabeth}, {:atom, :anne}]},

  # Generation 2 -> Generation 3
  {:compound, :parent, [{:atom, :charles}, {:atom, :william}]},
  {:compound, :parent, [{:atom, :charles}, {:atom, :harry}]},
  {:compound, :parent, [{:atom, :anne}, {:atom, :peter}]},
  {:compound, :parent, [{:atom, :anne}, {:atom, :zara}]},

  # Generation 3 -> Generation 4
  {:compound, :parent, [{:atom, :william}, {:atom, :george_jr}]},
  {:compound, :parent, [{:atom, :william}, {:atom, :charlotte}]},
  {:compound, :parent, [{:atom, :william}, {:atom, :louis}]},

  # Gender facts
  {:compound, :male, [{:atom, :george}]},
  {:compound, :male, [{:atom, :charles}]},
  {:compound, :male, [{:atom, :william}]},
  {:compound, :male, [{:atom, :harry}]},
  {:compound, :male, [{:atom, :peter}]},
  {:compound, :male, [{:atom, :george_jr}]},
  {:compound, :male, [{:atom, :louis}]},
  {:compound, :female, [{:atom, :elizabeth}]},
  {:compound, :female, [{:atom, :anne}]},
  {:compound, :female, [{:atom, :zara}]},
  {:compound, :female, [{:atom, :charlotte}]}
]

Enum.each(facts, fn fact ->
  PrismaticLogicProlog.assert(kb, fact)
end)

IO.puts("✓ Asserted #{length(facts)} facts\n")

# ==============================================================================
# RULES: Derived relationships
# ==============================================================================

IO.puts("Defining rules...")

# grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# great_grandparent(X, Z) :- parent(X, Y), grandparent(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :great_grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :grandparent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# sibling(X, Y) :- parent(P, X), parent(P, Y), X != Y
# Note: In pure Prolog, we'd need to add X != Y check
# For simplicity, we'll just define it without the inequality check
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "P"}, {:var, "X"}]},
    {:compound, :parent, [{:var, "P"}, {:var, "Y"}]}
  ]
)

# grandfather(X, Y) :- grandparent(X, Y), male(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandfather, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :male, [{:var, "X"}]}
  ]
)

# grandmother(X, Y) :- grandparent(X, Y), female(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandmother, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :female, [{:var, "X"}]}
  ]
)

# uncle(X, Y) :- parent(P, Y), sibling(X, P), male(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :uncle, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "P"}, {:var, "Y"}]},
    {:compound, :sibling, [{:var, "X"}, {:var, "P"}]},
    {:compound, :male, [{:var, "X"}]}
  ]
)

# aunt(X, Y) :- parent(P, Y), sibling(X, P), female(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :aunt, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "P"}, {:var, "Y"}]},
    {:compound, :sibling, [{:var, "X"}, {:var, "P"}]},
    {:compound, :female, [{:var, "X"}]}
  ]
)

# ancestor(X, Y) :- parent(X, Y)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
)

# ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

IO.puts("✓ Defined 8 rules\n")

# ==============================================================================
# QUERIES: Test the knowledge base
# ==============================================================================

IO.puts("Running queries...\n")

# Query 1: Who are Charles's children?
IO.puts("1. Who are Charles's children?")
children = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :parent, [{:atom, :charles}, {:var, "Child"}]}
)

IO.puts("   Answer: #{Enum.map(children, fn %{"Child" => {:atom, name}} -> name end) |> Enum.join(", ")}")
IO.puts("   Expected: william, harry\n")

# Query 2: Who are Elizabeth's grandchildren?
IO.puts("2. Who are Elizabeth's grandchildren?")
grandchildren = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :grandparent, [{:atom, :elizabeth}, {:var, "Grandchild"}]}
)

IO.puts("   Answer: #{Enum.map(grandchildren, fn %{"Grandchild" => {:atom, name}} -> name end) |> Enum.join(", ")}")
IO.puts("   Expected: william, harry, peter, zara\n")

# Query 3: Who are George's great-grandchildren?
IO.puts("3. Who are George's great-grandchildren?")
great_grandchildren = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :great_grandparent, [{:atom, :george}, {:var, "GreatGrandchild"}]},
  max_depth: 100
)

IO.puts("   Answer: #{Enum.map(great_grandchildren, fn %{"GreatGrandchild" => {:atom, name}} -> name end) |> Enum.join(", ")}")
IO.puts("   Expected: george_jr, charlotte, louis\n")

# Query 4: Is George a grandfather of William?
IO.puts("4. Is George a grandfather of William?")
is_grandfather = PrismaticLogicProlog.exists?(
  kb,
  {:compound, :grandfather, [{:atom, :george}, {:atom, :william}]}
)

IO.puts("   Answer: #{is_grandfather}")
IO.puts("   Expected: true\n")

# Query 5: Who are William's siblings?
IO.puts("5. Who are William's siblings?")
siblings = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :sibling, [{:atom, :william}, {:var, "Sibling"}]}
)

sibling_names = Enum.map(siblings, fn %{"Sibling" => {:atom, name}} -> name end)
|> Enum.filter(fn name -> name != :william end)  # Filter out William himself
|> Enum.uniq()

IO.puts("   Answer: #{Enum.join(sibling_names, ", ")}")
IO.puts("   Expected: harry (plus william due to sibling being symmetric)\n")

# Query 6: Who are all of George's descendants (ancestors in reverse)?
IO.puts("6. Who are all of George's descendants?")
descendants = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :ancestor, [{:atom, :george}, {:var, "Descendant"}]},
  max_depth: 100
)

IO.puts("   Answer (#{length(descendants)} total): #{Enum.map(descendants, fn %{"Descendant" => {:atom, name}} -> name end) |> Enum.join(", ")}")
IO.puts("   Expected: charles, anne, william, harry, peter, zara, george_jr, charlotte, louis\n")

# Query 7: Who are Harry's uncles?
IO.puts("7. Who are Harry's uncles?")
uncles = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :uncle, [{:var, "Uncle"}, {:atom, :harry}]}
)

IO.puts("   Answer: #{Enum.map(uncles, fn %{"Uncle" => {:atom, name}} -> name end) |> Enum.uniq() |> Enum.join(", ")}")
IO.puts("   Expected: (none in this family tree)\n")

# Query 8: Multi-goal query - Find male grandchildren of Elizabeth
IO.puts("8. Who are Elizabeth's male grandchildren?")
male_grandchildren = PrismaticLogicProlog.query_all(
  kb,
  [
    {:compound, :grandparent, [{:atom, :elizabeth}, {:var, "Grandchild"}]},
    {:compound, :male, [{:var, "Grandchild"}]}
  ]
)
|> Enum.to_list()

IO.puts("   Answer: #{Enum.map(male_grandchildren, fn %{"Grandchild" => {:atom, name}} -> name end) |> Enum.join(", ")}")
IO.puts("   Expected: william, harry, peter\n")

# ==============================================================================
# STATISTICS
# ==============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
stats = PrismaticLogicProlog.stats(kb)
IO.puts("Knowledge Base Statistics:")
IO.puts("  Total clauses: #{stats.clause_count}")
IO.puts("  Table size: #{stats.table_size} bytes")
IO.puts("  Memory usage: #{Float.round(stats.table_size / 1024, 2)} KB")

IO.puts("""

================================================================================
Example Complete!
================================================================================

This example demonstrated:
  ✓ Asserting facts (parent relationships, gender)
  ✓ Defining rules (grandparent, ancestor, uncle, aunt, etc.)
  ✓ Simple queries (direct relationships)
  ✓ Complex queries (derived relationships)
  ✓ Recursive queries (ancestor/descendant)
  ✓ Multi-goal queries (conjunction)

Try modifying this example:
  • Add more family members
  • Define cousin relationships
  • Add age facts and query for relationships by age
  • Implement inheritance rules
""")
