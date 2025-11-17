#!/usr/bin/env elixir

# Graph Traversal Example
# Demonstrates path finding and graph algorithms
#
# Run with: mix run examples/graph_traversal.exs

IO.puts("""
================================================================================
Graph Traversal Example
================================================================================
""")

{:ok, kb} = PrismaticLogicProlog.start_link()

# ==============================================================================
# GRAPH DEFINITION: Directed graph
# ==============================================================================

IO.puts("Building graph...")
IO.puts("""
Graph structure:
      a → b → d
      ↓   ↓   ↓
      c → e → f
      ↓       ↓
      g → h → i
""")

edges = [
  # Row 1
  {:compound, :edge, [{:atom, :a}, {:atom, :b}]},
  {:compound, :edge, [{:atom, :b}, {:atom, :d}]},

  # Row 2
  {:compound, :edge, [{:atom, :a}, {:atom, :c}]},
  {:compound, :edge, [{:atom, :b}, {:atom, :e}]},
  {:compound, :edge, [{:atom, :d}, {:atom, :f}]},
  {:compound, :edge, [{:atom, :c}, {:atom, :e}]},
  {:compound, :edge, [{:atom, :e}, {:atom, :f}]},

  # Row 3
  {:compound, :edge, [{:atom, :c}, {:atom, :g}]},
  {:compound, :edge, [{:atom, :g}, {:atom, :h}]},
  {:compound, :edge, [{:atom, :h}, {:atom, :i}]},
  {:compound, :edge, [{:atom, :f}, {:atom, :i}]}
]

Enum.each(edges, fn edge ->
  PrismaticLogicProlog.assert(kb, edge)
end)

IO.puts("✓ Created graph with #{length(edges)} edges\n")

# ==============================================================================
# PATH FINDING: Find paths between nodes
# ==============================================================================

IO.puts("Defining path/2...")

# Base case: path(X, Y) :- edge(X, Y).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
)

# Recursive case: path(X, Z) :- edge(X, Y), path(Y, Z).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :path, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :path, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

IO.puts("✓ Defined path/2\n")

# ==============================================================================
# REACHABILITY QUERIES
# ==============================================================================

IO.puts("Testing reachability...\n")

# Query 1: Can we reach 'i' from 'a'?
IO.puts("1. Can we reach 'i' from 'a'?")
can_reach = PrismaticLogicProlog.exists?(
  kb,
  {:compound, :path, [{:atom, :a}, {:atom, :i}]},
  max_depth: 100
)
IO.puts("   Answer: #{can_reach}")
IO.puts("   Expected: true\n")

# Query 2: What nodes can we reach from 'a'?
IO.puts("2. What nodes can we reach from 'a'?")
reachable = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :path, [{:atom, :a}, {:var, "Node"}]},
  max_depth: 100
)

reachable_nodes = Enum.map(reachable, fn %{"Node" => {:atom, node}} -> node end)
|> Enum.uniq()
|> Enum.sort()

IO.puts("   Answer: #{Enum.join(reachable_nodes, ", ")}")
IO.puts("   Expected: b, c, d, e, f, g, h, i\n")

# Query 3: Which nodes can reach 'i'?
IO.puts("3. Which nodes can reach 'i'?")
sources = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :path, [{:var, "Source"}, {:atom, :i}]},
  max_depth: 100
)

source_nodes = Enum.map(sources, fn %{"Source" => {:atom, node}} -> node end)
|> Enum.uniq()
|> Enum.sort()

IO.puts("   Answer: #{Enum.join(source_nodes, ", ")}")
IO.puts("   Expected: a, b, c, d, e, f, g, h\n")

# ==============================================================================
# PATH WITH ACCUMULATOR (avoiding cycles)
# ==============================================================================

IO.puts("Defining path_with_history/3 to track visited nodes...")

# In Prolog, we'd track visited nodes to avoid cycles
# path_with_history(X, Y, Visited) :- edge(X, Y), not(member(Y, Visited)).
# This is a simplified version

# For demonstration, let's add a simple cycle detector
# by limiting path length

IO.puts("✓ Path finding uses max_depth to prevent infinite loops\n")

# ==============================================================================
# CONNECTED COMPONENTS
# ==============================================================================

IO.puts("Finding connected components...\n")

# Define bidirectional connection
IO.puts("Defining connected/2 (bidirectional)...")

# connected(X, Y) :- edge(X, Y).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
)

# connected(X, Y) :- edge(Y, X).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :edge, [{:var, "Y"}, {:var, "X"}]}]
)

# Transitive closure
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :connected, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

IO.puts("✓ Defined connected/2\n")

# ==============================================================================
# GRAPH PROPERTIES
# ==============================================================================

IO.puts("Analyzing graph properties...\n")

# Find all nodes
all_edges = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :edge, [{:var, "X"}, {:var, "Y"}]}
)

all_nodes = (Enum.map(all_edges, fn %{"X" => {:atom, x}} -> x end) ++
             Enum.map(all_edges, fn %{"Y" => {:atom, y}} -> y end))
|> Enum.uniq()
|> Enum.sort()

IO.puts("Graph has #{length(all_nodes)} nodes: #{Enum.join(all_nodes, ", ")}")
IO.puts("Graph has #{length(edges)} edges")

# Find nodes with no incoming edges (sources)
sources_only = Enum.filter(all_nodes, fn node ->
  not PrismaticLogicProlog.exists?(
    kb,
    {:compound, :edge, [{:var, "_"}, {:atom, node}]}
  )
end)

IO.puts("Source nodes (no incoming edges): #{Enum.join(sources_only, ", ")}")

# Find nodes with no outgoing edges (sinks)
sinks = Enum.filter(all_nodes, fn node ->
  not PrismaticLogicProlog.exists?(
    kb,
    {:compound, :edge, [{:atom, node}, {:var, "_"}]}
  )
end)

IO.puts("Sink nodes (no outgoing edges): #{Enum.join(sinks, ", ")}\n")

# ==============================================================================
# DISTANCE CALCULATION
# ==============================================================================

IO.puts("Defining distance/3 (simplified)...")

# This is a simplified version - full implementation would need arithmetic
# distance(X, Y, 1) :- edge(X, Y).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :distance, [{:var, "X"}, {:var, "Y"}, {:number, 1}]},
  [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
)

# For demonstration, manually assert some distances
# In a full implementation, we'd use arithmetic to compute distances

IO.puts("✓ Defined distance/3 (base case)\n")

# Query: What is the distance from a to b?
IO.puts("What is the distance from 'a' to 'b'?")
distance_result = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :distance, [{:atom, :a}, {:atom, :b}, {:var, "Dist"}]},
  max_depth: 100
)

if length(distance_result) > 0 do
  dist = hd(distance_result)["Dist"]
  IO.puts("   Answer: #{inspect(dist)}")
  IO.puts("   Expected: {:number, 1}\n")
end

# ==============================================================================
# UNDIRECTED GRAPH EXAMPLE
# ==============================================================================

IO.puts("\nAdding undirected graph example...")

# Clear and create undirected graph
{:ok, kb2} = PrismaticLogicProlog.start_link()

# Define undirected edges (both directions)
undirected_edges = [
  {{:atom, :x}, {:atom, :y}},
  {{:atom, :y}, {:atom, :z}},
  {{:atom, :z}, {:atom, :w}}
]

Enum.each(undirected_edges, fn {from, to} ->
  PrismaticLogicProlog.assert(kb2, {:compound, :edge, [from, to]})
  PrismaticLogicProlog.assert(kb2, {:compound, :edge, [to, from]})  # Reverse direction
end)

# Define path
PrismaticLogicProlog.assert_rule(
  kb2,
  {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
)

PrismaticLogicProlog.assert_rule(
  kb2,
  {:compound, :path, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :path, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

IO.puts("✓ Created undirected graph: x — y — z — w\n")

# Test bidirectional reachability
IO.puts("Can we reach 'w' from 'x' in undirected graph?")
can_reach_undirected = PrismaticLogicProlog.exists?(
  kb2,
  {:compound, :path, [{:atom, :x}, {:atom, :w}]},
  max_depth: 100
)
IO.puts("   Answer: #{can_reach_undirected}")
IO.puts("   Expected: true\n")

IO.puts("Can we reach 'x' from 'w' in undirected graph (reverse)?")
can_reach_reverse = PrismaticLogicProlog.exists?(
  kb2,
  {:compound, :path, [{:atom, :w}, {:atom, :x}]},
  max_depth: 100
)
IO.puts("   Answer: #{can_reach_reverse}")
IO.puts("   Expected: true\n")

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

This example demonstrated graph algorithms:
  ✓ Graph representation with edge/2 facts
  ✓ Path finding with recursive rules
  ✓ Reachability queries
  ✓ Transitive closure
  ✓ Graph properties (sources, sinks, nodes, edges)
  ✓ Bidirectional/undirected graphs
  ✓ Distance calculation (simplified)

Key Concepts:
  • Recursive path finding
  • Depth limiting to prevent infinite loops
  • Bidirectional relationships
  • Graph analysis queries

Try extending this example:
  • Implement cycle detection
  • Add weighted edges and shortest path
  • Implement breadth-first search
  • Add graph coloring
  • Detect strongly connected components
""")
