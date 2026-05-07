defmodule Prismatic.Credo.Check.EmptyCheckGuard do
  @moduledoc """
  Custom Credo check that detects inefficient or incorrect empty collection checks.

  ## Problem

  Common anti-patterns for checking empty collections:

  1. **Using `length/1` for empty checks**: O(n) operation when O(1) is available
  2. **Comparing with `[]` using `==`**: Works but less idiomatic than pattern matching
  3. **Using `Enum.count/1` for empty checks**: Traverses entire collection
  4. **Using `Enum.empty?/1` when pattern matching is cleaner**: Function call overhead

  ## Performance Impact

  | Pattern | Time Complexity | Notes |
  |---------|-----------------|-------|
  | `Enum.empty?(list)` | O(n) | Must traverse entire list |
  | `Enum.count(enum) == 0` | O(n) | Must traverse entire enumerable |
  | `list == []` | O(1) | Constant time but less idiomatic |
  | `Enum.empty?(list)` | O(1) for lists | Uses pattern matching internally |
  | `match?([], list)` | O(1) | Pattern matching is preferred |

  ## Solution

  Use pattern matching or `Enum.empty?/1` for O(1) empty checks:

  ## Examples

  ```elixir
  # Bad - O(n) time complexity
  if Enum.empty?(list) do
    :empty
  end

  if not Enum.empty?(users) do
    process(users)
  end

  if Enum.count(items) == 0 do
    :empty
  end

  # Good - O(1) pattern matching
  case list do
    [] -> :empty
    [_ | _] -> :not_empty
  end

  # Good - Enum.empty? is O(1) for lists
  if Enum.empty?(list) do
    :empty
  end

  # Good - guard clause with pattern matching
  def process([]), do: :empty
  def process([head | tail]), do: {:ok, head, tail}

  # Good - using match? for conditionals
  if match?([], list), do: :empty
  if match?([_ | _], list), do: :not_empty
  ```

  ## Map Empty Checks

  ```elixir
  # Bad - O(n) for large maps
  if map_size(map) == 0 do
    :empty
  end

  if Enum.count(map) == 0 do
    :empty
  end

  # Good - pattern matching is O(1)
  case map do
    empty when map_size(empty) == 0 -> :empty
    _ -> :not_empty
  end

  # Good - direct comparison for maps
  if map == %{} do
    :empty
  end

  # Good - using Enum.empty?
  if Enum.empty?(map) do
    :empty
  end
  ```

  ## Configuration

      {Prismatic.Credo.Check.EmptyCheckGuard,
       [
         priority: :normal,
         check_length: true,
         check_enum_count: true,
         check_map_size: true,
         suggest_pattern_matching: true,
         exclude_paths: ["test/"]
       ]}

  Based on Elixir performance best practices and Credo.Check.Warning.ExpensiveEmptyEnumCheck.
  """

  use Credo.Check,
    category: :warning,
    base_priority: :normal,
    explanations: [
      check: """
      Expensive operations for empty collection checks should be avoided.

      Problematic patterns:
        - Enum.empty?(list) is O(n)
        - Enum.count(enum) == 0 is O(n)
        - map_size(large_map) == 0 is O(n) for large maps

      Preferred alternatives:
        - Pattern matching: case list do [] -> :empty; [_|_] -> :not_empty end
        - Enum.empty?(collection) is O(1) for lists
        - match?([], list) for conditionals
      """
    ],
    param_defaults: [
      check_length: true,
      check_enum_count: true,
      check_map_size: true,
      suggest_pattern_matching: true,
      exclude_paths: ["test/"]
    ]

  @impl true
  def run(%SourceFile{} = source_file, params) do
    exclude_paths = Params.get(params, :exclude_paths, ["test/"])
    check_length = Params.get(params, :check_length, true)
    check_enum_count = Params.get(params, :check_enum_count, true)
    check_map_size = Params.get(params, :check_map_size, true)

    filename = source_file.filename

    if excluded?(filename, exclude_paths) do
      []
    else
      issue_meta = IssueMeta.for(source_file, params)
      opts = {check_length, check_enum_count, check_map_size}
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, opts))
    end
  end

  defp excluded?(filename, exclude_paths) do
    Enum.any?(exclude_paths, &String.contains?(filename, &1))
  end

  # Detect: Enum.empty?(x)
  defp traverse(
         {:==, meta, [{:length, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [length_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  # Detect: Enum.empty?(x)
  defp traverse(
         {:==, meta, [0, {:length, _, [_arg]}]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [length_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  # Detect: not Enum.empty?(x)
  defp traverse(
         {:>, meta, [{:length, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [length_issue_for(issue_meta, meta[:line], :greater_than_zero) | issues]}
  end

  # Detect: not Enum.empty?(x)
  defp traverse(
         {:<, meta, [0, {:length, _, [_arg]}]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [length_issue_for(issue_meta, meta[:line], :greater_than_zero) | issues]}
  end

  # Detect: not Enum.empty?(x)
  defp traverse(
         {:!=, meta, [{:length, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [length_issue_for(issue_meta, meta[:line], :not_equals_zero) | issues]}
  end

  # Detect: Enum.count(x) == 0
  defp traverse(
         {:==, meta,
          [{{:., _, [{:__aliases__, _, [:Enum]}, :count]}, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [enum_count_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  # Detect: 0 == Enum.count(x)
  defp traverse(
         {:==, meta,
          [0, {{:., _, [{:__aliases__, _, [:Enum]}, :count]}, _, [_arg]}]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [enum_count_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  # Detect: Enum.count(x) > 0
  defp traverse(
         {:>, meta,
          [{{:., _, [{:__aliases__, _, [:Enum]}, :count]}, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [enum_count_issue_for(issue_meta, meta[:line], :greater_than_zero) | issues]}
  end

  # Detect: map_size(x) == 0
  defp traverse(
         {:==, meta, [{:map_size, _, [_arg]}, 0]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [map_size_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  # Detect: 0 == map_size(x)
  defp traverse(
         {:==, meta, [0, {:map_size, _, [_arg]}]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [map_size_issue_for(issue_meta, meta[:line], :equals_zero) | issues]}
  end

  defp traverse(ast, issues, _issue_meta, _opts), do: {ast, issues}

  defp length_issue_for(issue_meta, line_no, :equals_zero) do
    format_issue(
      issue_meta,
      message: """
      `Enum.empty?(list)` is O(n). Use pattern matching or Enum.empty?/1 instead:
        - case list do [] -> :empty; [_|_] -> :has_items end
        - if Enum.empty?(list), do: :empty
        - if match?([], list), do: :empty
      """,
      trigger: "Enum.empty?(list)",
      line_no: line_no
    )
  end

  defp length_issue_for(issue_meta, line_no, :greater_than_zero) do
    format_issue(
      issue_meta,
      message: """
      `not Enum.empty?(list)` is O(n). Use pattern matching instead:
        - case list do [_|_] -> :has_items; [] -> :empty end
        - if match?([_|_], list), do: :has_items
      """,
      trigger: "not Enum.empty?(list)",
      line_no: line_no
    )
  end

  defp length_issue_for(issue_meta, line_no, :not_equals_zero) do
    format_issue(
      issue_meta,
      message: """
      `not Enum.empty?(list)` is O(n). Use pattern matching instead:
        - case list do [_|_] -> :has_items; [] -> :empty end
        - if match?([_|_], list), do: :has_items
      """,
      trigger: "not Enum.empty?(list)",
      line_no: line_no
    )
  end

  defp enum_count_issue_for(issue_meta, line_no, :equals_zero) do
    format_issue(
      issue_meta,
      message: """
      `Enum.count(enum) == 0` is O(n). Use Enum.empty?/1 instead:
        - if Enum.empty?(collection), do: :empty
        - case list do [] -> :empty; [_|_] -> :has_items end
      """,
      trigger: "Enum.count(enum) == 0",
      line_no: line_no
    )
  end

  defp enum_count_issue_for(issue_meta, line_no, :greater_than_zero) do
    format_issue(
      issue_meta,
      message: """
      `Enum.count(enum) > 0` is O(n). Use pattern matching or negated Enum.empty?/1:
        - if not Enum.empty?(collection), do: :has_items
        - if match?([_|_], list), do: :has_items
      """,
      trigger: "Enum.count(enum) > 0",
      line_no: line_no
    )
  end

  defp map_size_issue_for(issue_meta, line_no, :equals_zero) do
    format_issue(
      issue_meta,
      message: """
      `map_size(map) == 0` can be expensive for large maps. Consider:
        - if map == %{}, do: :empty
        - if Enum.empty?(map), do: :empty
        - Pattern matching in function heads
      """,
      trigger: "map_size(map) == 0",
      line_no: line_no
    )
  end
end
