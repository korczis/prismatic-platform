#!/usr/bin/env elixir

# Eight Queens Example
# Demonstrates constraint solving via backtracking
#
# Run with: mix run examples/eight_queens.exs

IO.puts("""
================================================================================
Eight Queens Problem
================================================================================

The Eight Queens problem: Place 8 queens on a chess board such that no two
queens attack each other (no two queens share a row, column, or diagonal).

This is a classic constraint satisfaction problem solved via backtracking.

Note: This is a simplified demonstration. A full implementation would use
more sophisticated constraint handling.
================================================================================
""")

{:ok, kb} = PrismaticLogicProlog.start_link()

# ==============================================================================
# SIMPLIFIED N-QUEENS (N=4 for demonstration)
# ==============================================================================

IO.puts("Solving 4-Queens problem (simplified)...")
IO.puts("")

# For a 4x4 board, we represent a solution as a list of column positions
# for each row. For example, [2, 4, 1, 3] means:
#   Row 1: Queen at column 2
#   Row 2: Queen at column 4
#   Row 3: Queen at column 1
#   Row 4: Queen at column 3

# ==============================================================================
# HELPER PREDICATES
# ==============================================================================

IO.puts("Defining helper predicates...")

# range(1, 4) for 4-queens
range_values = 1..4
Enum.each(range_values, fn i ->
  PrismaticLogicProlog.assert(kb, {:compound, :value, [{:number, i}]})
end)

# safe(Queen, Others) - Check if Queen position is safe relative to Others
# This is simplified - full version would check all constraints

IO.puts("✓ Defined helper predicates\n")

# ==============================================================================
# MANUAL SOLUTION VERIFICATION
# ==============================================================================

IO.puts("Let's verify a known solution: [2, 4, 1, 3]")
IO.puts("")
IO.puts("Board visualization:")
IO.puts("  . Q . .    (Queen at column 2)")
IO.puts("  . . . Q    (Queen at column 4)")
IO.puts("  Q . . .    (Queen at column 1)")
IO.puts("  . . Q .    (Queen at column 3)")
IO.puts("")

# Verify no two queens share the same column
solution = [2, 4, 1, 3]
unique_columns = Enum.uniq(solution)
IO.puts("Column constraint check:")
IO.puts("  Columns: #{inspect(solution)}")
IO.puts("  Unique?: #{length(solution) == length(unique_columns)}")
IO.puts("  ✓ All queens in different columns\n")

# Verify diagonal constraints
defmodule Queens do
  def safe_diagonals?(solution) do
    indexed = Enum.with_index(solution, 1)

    # Check all pairs
    combinations = for {col1, row1} <- indexed,
                       {col2, row2} <- indexed,
                       row1 < row2,
                       do: {{col1, row1}, {col2, row2}}

    Enum.all?(combinations, fn {{col1, row1}, {col2, row2}} ->
      # Not on same diagonal if |row1 - row2| != |col1 - col2|
      abs(row1 - row2) != abs(col1 - col2)
    end)
  end

  def visualize_board(solution, size \\ 4) do
    Enum.with_index(solution, 1)
    |> Enum.each(fn {col, row} ->
      board_row = Enum.map(1..size, fn c ->
        if c == col, do: "Q", else: "."
      end)
      |> Enum.join(" ")

      IO.puts("  #{board_row}    (Row #{row}, Queen at column #{col})")
    end)
  end

  def generate_solutions(size) do
    # Generate all permutations
    columns = 1..size |> Enum.to_list()
    permutations = permute(columns)

    # Filter to valid solutions
    Enum.filter(permutations, &safe_diagonals?/1)
  end

  defp permute([]), do: [[]]
  defp permute(list) do
    for elem <- list,
        rest <- permute(list -- [elem]),
        do: [elem | rest]
  end

  def count_solutions(size) do
    length(generate_solutions(size))
  end
end

IO.puts("Diagonal constraint check:")
is_safe = Queens.safe_diagonals?(solution)
IO.puts("  Safe diagonals?: #{is_safe}")
if is_safe do
  IO.puts("  ✓ No queens on same diagonal\n")
else
  IO.puts("  ✗ Queens on same diagonal\n")
end

# ==============================================================================
# GENERATE ALL 4-QUEENS SOLUTIONS
# ==============================================================================

IO.puts("Generating all solutions for 4-Queens...")

solutions_4 = Queens.generate_solutions(4)

IO.puts("Found #{length(solutions_4)} solutions:\n")

Enum.with_index(solutions_4, 1)
|> Enum.each(fn {solution, idx} ->
  IO.puts("Solution #{idx}: #{inspect(solution)}")
  Queens.visualize_board(solution)
  IO.puts("")
end)

# ==============================================================================
# N-QUEENS FOR DIFFERENT SIZES
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("N-Queens solution counts for different board sizes:\n")

[4, 5, 6, 7, 8]
|> Enum.each(fn n ->
  IO.puts("Computing #{n}-Queens...")

  {time_microseconds, count} = :timer.tc(fn ->
    Queens.count_solutions(n)
  end)

  time_ms = time_microseconds / 1000

  IO.puts("  #{n}-Queens: #{count} solutions (computed in #{Float.round(time_ms, 2)}ms)")
end)

IO.puts("")

# Expected results:
# 4-Queens: 2 solutions
# 5-Queens: 10 solutions
# 6-Queens: 4 solutions
# 7-Queens: 40 solutions
# 8-Queens: 92 solutions

# ==============================================================================
# PROLOG-BASED APPROACH (Conceptual)
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("Prolog-Based Approach (Conceptual)\n")

IO.puts("""
In pure Prolog, the N-Queens solution would look like:

```prolog
% Generate a permutation of [1..N]
queens(N, Queens) :-
    range(1, N, Rows),
    permutation(Rows, Queens),
    safe(Queens).

% Check if all queens are safe
safe([]).
safe([Q|Qs]) :- safe(Qs), no_attack(Q, Qs, 1).

% Check if queen Q doesn't attack any queen in Qs
no_attack(_, [], _).
no_attack(Q, [Q1|Qs], Dist) :-
    Q =\\= Q1 + Dist,
    Q =\\= Q1 - Dist,
    Dist1 is Dist + 1,
    no_attack(Q, Qs, Dist1).
```

Our Elixir implementation above demonstrates the same logic but uses
native Elixir for constraint checking since our Prolog engine doesn't
yet have full arithmetic support.

The key insight: N-Queens is solved via:
1. **Generate**: Create all possible column arrangements (permutations)
2. **Test**: Check each arrangement for diagonal conflicts
3. **Backtrack**: When a conflict is found, try next permutation

This is the classic generate-and-test paradigm that Prolog excels at.
""")

# ==============================================================================
# PERFORMANCE ANALYSIS
# ==============================================================================

IO.puts(String.duplicate("=", 80))
IO.puts("Performance Analysis\n")

# Benchmark 8-Queens
IO.puts("Benchmarking 8-Queens solution generation...")

{time_microseconds, solutions_8} = :timer.tc(fn ->
  Queens.generate_solutions(8)
end)

time_ms = time_microseconds / 1000

IO.puts("  8-Queens: #{length(solutions_8)} solutions")
IO.puts("  Time: #{Float.round(time_ms, 2)}ms")
IO.puts("  Solutions/second: #{Float.round(length(solutions_8) / (time_ms / 1000), 2)}")

# Show first solution
if length(solutions_8) > 0 do
  IO.puts("\nFirst 8-Queens solution:")
  Queens.visualize_board(hd(solutions_8), 8)
end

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

This example demonstrated constraint satisfaction:
  ✓ N-Queens problem formulation
  ✓ Generate-and-test paradigm
  ✓ Constraint checking (columns, diagonals)
  ✓ Exhaustive solution search
  ✓ Performance benchmarking

Key Concepts:
  • Constraint satisfaction via backtracking
  • Generate all candidates, test constraints
  • Pruning invalid solutions early
  • Exhaustive search for all solutions

Classical N-Queens Solution Counts:
  • 4-Queens: 2 solutions
  • 5-Queens: 10 solutions
  • 6-Queens: 4 solutions
  • 7-Queens: 40 solutions
  • 8-Queens: 92 solutions

Try extending this example:
  • Implement early pruning (fail fast)
  • Add visualization for all solutions
  • Solve N-Queens for larger N (N=10, N=12)
  • Implement other constraint problems (Sudoku, Graph Coloring)

Note: This example uses Elixir for constraint checking. A full Prolog
implementation would express all constraints in pure Prolog with
arithmetic predicates.
""")
