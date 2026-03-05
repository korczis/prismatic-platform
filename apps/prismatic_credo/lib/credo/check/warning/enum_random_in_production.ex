defmodule Credo.Check.Warning.EnumRandomInProduction do
  @moduledoc """
  Detects usage of Enum.random/1 which introduces non-determinism.

  ## Rationale

  Based on NMND (No Mercy, No Doubts) doctrine enforcement, Enum.random/1
  introduces non-deterministic behavior that can make debugging difficult,
  testing inconsistent, and behavior unpredictable in production systems.

  ## Historical Context

  - NMND optimized scanner: Line 65 warns on Enum.random usage
  - Production issues: Non-reproducible bugs due to random selection
  - Testing failures: Flaky tests due to non-deterministic behavior

  ## Safe Alternatives

  - Hash-based selection using deterministic input (user ID, timestamp)
  - Seeded random generators for controllable randomness
  - Round-robin or other deterministic distribution patterns
  - Weighted selection based on business logic

  ## Example

      # Bad
      def select_server(servers) do
        Enum.random(servers)  # ❌ Non-deterministic
      end

      # Good - Hash-based deterministic selection
      def select_server(servers, user_id) do
        hash = :crypto.hash(:md5, user_id) |> :binary.decode_unsigned()
        index = rem(hash, length(servers))
        Enum.at(servers, index)  # ✅ Deterministic based on user_id
      end

      # Good - Seeded for testing
      def select_server(servers, seed \\ nil) do
        if seed do
          :rand.seed(:exsss, {seed, seed, seed})
        end
        Enum.random(servers)  # ✅ Controllable randomness
      end

      # Good - Round-robin
      def select_server(servers, counter) do
        index = rem(counter, length(servers))
        Enum.at(servers, index)  # ✅ Deterministic distribution
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_seed_files: true
  ]

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_seed_files = Params.get(params, :exclude_seed_files, @default_params)

    if should_check?(source_file.filename, exclude_test_files, exclude_seed_files) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files, exclude_seed_files) do
    # Skip test files if configured
    is_test_file =
      String.ends_with?(filename, "_test.exs") or
        String.contains?(filename, "/test/")

    # Skip seed files that may legitimately use random data
    is_seed_file =
      String.contains?(filename, "seed") or
        String.contains?(filename, "factory") or
        String.contains?(filename, "fixture")

    cond do
      exclude_test_files and is_test_file -> false
      exclude_seed_files and is_seed_file -> false
      true -> true
    end
  end

  # Match Enum.random(collection)
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Enum]}, :random]}, _, [_collection]} = ast,
         issues,
         issue_meta
       ) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, "Enum.random") | issues]}
  end

  # Match Enum.random(collection, count) - Elixir 1.13+
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Enum]}, :random]}, _, [_collection, _count]} = ast,
         issues,
         issue_meta
       ) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, "Enum.random") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line)
      _ -> 1
    end
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} introduces non-determinism. Use hash-based selection or seeded generators.",
      trigger: trigger,
      line_no: line_no,
      severity: :high
    )
  end
end
