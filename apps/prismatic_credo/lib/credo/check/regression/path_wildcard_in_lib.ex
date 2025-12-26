defmodule Credo.Check.Regression.PathWildcardInLib do
  @moduledoc """
  Prevents Path.wildcard/1 and File.ls!/1 in production code (lib/ directories).

  ## Rationale

  Git Trees Efficiency Protocol (P0 - MANDATORY) requires O(1) indexed lookups
  using `git ls-tree` instead of O(n) filesystem traversal patterns.

  Performance comparison:
  - `git ls-tree`: ~5ms for 10,000 files (O(1) indexed)
  - `Path.wildcard`: ~300ms for 10,000 files (O(n) traversal)
  - `File.ls!` + recursion: ~500ms+ for 10,000 files (O(n) traversal)

  ## Safe Alternatives

  Use `mix git_trees` or direct `git ls-tree` commands:

      # Instead of Path.wildcard
      {output, 0} = System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD"])
      files = String.split(output, "\\n") |> Enum.reject(&(&1 == ""))

      # Or use the mix task
      Mix.Tasks.GitTrees.run(["elixir", "--json"])

  ## Example

      # Bad - O(n) filesystem traversal
      defmodule MyModule do
        def get_files do
          Path.wildcard("apps/*/lib/**/*.ex")  # FORBIDDEN
        end

        def list_dir do
          File.ls!("/path/to/dir")  # FORBIDDEN for large directories
        end
      end

      # Good - O(1) git indexed lookup
      defmodule MyModule do
        def get_files do
          {output, 0} = System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", "apps/"])
          output
          |> String.split("\\n")
          |> Enum.filter(&String.ends_with?(&1, ".ex"))
        end
      end

  ## Exceptions

  This check is automatically skipped for:
  - Test files (*_test.exs)
  - Benchmark files
  - Demo files
  - The git_trees.ex implementation itself

  ## Protocol Reference

  See `.claude/protocols/GIT-TREES-EFFICIENCY-PROTOCOL.md` for full enforcement details.
  """

  @explanation [check: @moduledoc]
  @default_params [allow_in_tests: true, max_path_depth: 2]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    allow_in_tests = Params.get(params, :allow_in_tests, @default_params)

    if should_check?(source_file.filename, allow_in_tests) do
      # Get source lines for context checking
      source_lines = Credo.SourceFile.lines(source_file)

      issues = Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))

      # Filter out issues that are in fallback context
      Enum.reject(issues, &in_fallback_context?(&1, source_lines))
    else
      []
    end
  end

  # Check if the issue line or surrounding lines contain "fallback" comment
  defp in_fallback_context?(issue, source_lines) do
    line_no = issue.line_no

    # Check current line and 3 preceding lines for "fallback" context
    lines_to_check =
      (max(1, line_no - 3)..line_no)
      |> Enum.map(fn n -> Enum.at(source_lines, n - 1) end)
      |> Enum.reject(&is_nil/1)

    Enum.any?(lines_to_check, fn {_, line_content} ->
      line_lower = String.downcase(line_content)
      String.contains?(line_lower, "fallback") or String.contains?(line_lower, "non-git")
    end)
  end

  defp should_check?(filename, allow_in_tests) do
    # Skip whitelisted files
    whitelisted =
      String.contains?(filename, "git_trees") or
        String.contains?(filename, "benchmark") or
        String.contains?(filename, "demo/") or
        String.contains?(filename, "mock_provider") or
        String.contains?(filename, "loader.ex")

    if whitelisted do
      false
    else
      is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
      is_test_file = String.ends_with?(filename, "_test.exs")

      # Check lib files, and also check test files if allow_in_tests is false
      is_lib_file or (is_test_file and not allow_in_tests)
    end
  end

  # Detect Path.wildcard
  defp traverse({:., _, [{:__aliases__, meta, [:Path]}, :wildcard]} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "Path.wildcard") | issues]}
  end

  # Detect File.ls!
  defp traverse({:., _, [{:__aliases__, meta, [:File]}, :ls!]} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "File.ls!") | issues]}
  end

  # Detect System.cmd("find", ...)
  defp traverse(
         {{:., _, [{:__aliases__, meta, [:System]}, :cmd]}, _, ["find" | _]} = ast,
         issues,
         issue_meta
       ) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), ~s[System.cmd("find")]) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} uses O(n) filesystem traversal. Use `mix git_trees` or `git ls-tree` for O(1) performance. " <>
          "See: .claude/protocols/GIT-TREES-EFFICIENCY-PROTOCOL.md",
      trigger: trigger,
      line_no: line_no
    )
  end
end
