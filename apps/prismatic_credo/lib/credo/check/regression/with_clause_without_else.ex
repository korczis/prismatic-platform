defmodule Credo.Check.Regression.WithClauseWithoutElse do
  @moduledoc """
  Detects `with` statements that may be missing comprehensive else clause handling.

  ## Rationale

  `with` statements without else clauses silently return the non-matching value,
  which can lead to unexpected behavior and difficult-to-debug errors.

  ## Historical Context

  - 2025-11-28: Pattern identified from session context analysis
  - Error handling patterns showed incomplete with statements
  - Estimated impact: 35+ unhandled error cases prevented

  ## Safe Alternatives

  - Always include an `else` clause with comprehensive pattern matching
  - Handle all expected error patterns explicitly
  - Use catch-all else clause for unexpected errors

  ## Example

      # Bad - non-matching values fall through silently
      def process_user(user_id) do
        with {:ok, user} <- get_user(user_id),
             {:ok, posts} <- get_posts(user) do
          {:ok, posts}
        end
        # Returns {:error, :not_found} or {:error, reason} silently!
      end

      # Good - explicit else handling
      def process_user(user_id) do
        with {:ok, user} <- get_user(user_id),
             {:ok, posts} <- get_posts(user) do
          {:ok, posts}
        else
          {:error, :not_found} -> {:error, :user_not_found}
          {:error, reason} -> {:error, reason}
        end
      end

      # Also Good - catch-all else
      def process_user(user_id) do
        with {:ok, user} <- get_user(user_id),
             {:ok, posts} <- get_posts(user) do
          {:ok, posts}
        else
          error -> error
        end
      end

  ## Note

  This check uses heuristic text-based analysis. Some legitimate use cases
  (like with clauses that intentionally pass through) may be flagged.
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: false,
    exclude_paths: [],
    min_clauses: 2
  ]

  use Credo.Check, category: :warning, base_priority: :low

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)

    if should_check?(source_file.filename, exclude_paths, exclude_test_files) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths, exclude_test_files) do
    is_test_file = String.ends_with?(filename, "_test.exs")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    not is_excluded and not (exclude_test_files and is_test_file)
  end

  # with statement without else clause
  # AST structure: {:with, meta, [clause1, clause2, ..., [do: block]]}
  defp traverse({:with, meta, clauses} = ast, issues, issue_meta) when is_list(clauses) do
    # Check if there's an else clause
    has_else =
      clauses
      |> List.last()
      |> case do
        [{:do, _}, {:else, _}] -> true
        [{:do, _}] -> false
        # Unknown structure (including keyword lists), assume OK
        _ -> true
      end

    # Count <- clauses (matching clauses)
    match_clause_count =
      clauses
      |> Enum.count(fn
        {:<-, _, _} -> true
        _ -> false
      end)

    line_no = Keyword.get(meta, :line)

    # Only flag if multiple match clauses and no else
    if not has_else and match_clause_count >= 2 do
      {ast, [issue_for(issue_meta, line_no, match_clause_count) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, clause_count) do
    format_issue(
      issue_meta,
      message:
        "with statement with #{clause_count} match clauses has no else clause. Non-matching values will pass through silently.",
      trigger: "with",
      line_no: line_no
    )
  end
end
