defmodule Credo.Check.Regression.IoInspectInProduction do
  @moduledoc """
  Detects IO.inspect/1,2 calls in production code (lib/ directories).

  ## Rationale

  IO.inspect calls left in production code indicate incomplete debugging cleanup
  and can expose sensitive data in logs or degrade performance.

  ## Historical Context

  - 2025-11-28: Pattern identified from session context analysis
  - Multiple sessions showed debug artifacts requiring cleanup
  - Estimated impact: 40+ debug artifacts removed per quarter

  ## Safe Alternatives

  - Use `Logger.debug/1,2` for debug logging with proper levels
  - Use `dbg/1` in Elixir 1.14+ for development (auto-removed by compiler in prod)
  - Remove debug calls before committing

  ## Example

      # Bad - debug output in production
      def process_data(data) do
        data
        |> transform()
        |> IO.inspect(label: "transformed")  # Will output to console
        |> finalize()
      end

      # Good - use Logger if debugging needed
      def process_data(data) do
        transformed = data |> transform()
        Logger.debug("Transformed data: \#{inspect(transformed)}")
        finalize(transformed)
      end

      # Also Good - remove debug calls entirely
      def process_data(data) do
        data |> transform() |> finalize()
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_paths: ["test/", "priv/repo/seeds.exs", ".iex.exs"]
  ]

  use Credo.Check, category: :warning, base_priority: :high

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
    is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
    is_test_file = String.ends_with?(filename, "_test.exs")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    is_lib_file and not is_excluded and not (exclude_test_files and is_test_file)
  end

  # IO.inspect/1
  defp traverse({:., _, [{:__aliases__, meta, [:IO]}, :inspect]} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
  end

  # IO.inspect/2 with options
  defp traverse(
         {{:., _, [{:__aliases__, meta, [:IO]}, :inspect]}, _, _args} = ast,
         issues,
         issue_meta
       ) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "IO.inspect/1,2 found in production code. Use Logger.debug/1,2 or remove debug calls.",
      trigger: "IO.inspect",
      line_no: line_no
    )
  end
end
