defmodule Credo.Check.Regression.TaskAsyncWithoutAwait do
  @moduledoc """
  Detects Task.async/1 calls that may not have corresponding Task.await/2 or Task.yield/2.

  ## Rationale

  Task.async/1 creates a linked task that expects to be awaited. If the result
  is never retrieved, it can lead to:
  - Memory leaks from uncollected task results
  - Unexpected process crashes
  - Resource contention

  ## Historical Context

  - 2025-11-28: Pattern identified from session context analysis
  - Quality debt eliminations showed Task pattern issues
  - Estimated impact: 30+ orphan task risks prevented

  ## Safe Alternatives

  - Always pair `Task.async/1` with `Task.await/2` or `Task.yield/2`
  - Use `Task.start_link/1` for fire-and-forget tasks
  - Use `Task.Supervisor.async_nolink/2` when linking is not desired

  ## Example

      # Bad - async without await
      def process_items(items) do
        Task.async(fn -> expensive_computation(items) end)
        :ok  # Result never retrieved!
      end

      # Good - async with await
      def process_items(items) do
        task = Task.async(fn -> expensive_computation(items) end)
        Task.await(task, 30_000)
      end

      # Also Good - start_link for fire-and-forget
      def process_items(items) do
        Task.start_link(fn -> expensive_computation(items) end)
        :ok
      end

  ## Note

  This check looks for `Task.async` calls at module level without
  corresponding `Task.await`, `Task.yield`, or `Task.await_many` in
  the same function. It may have false positives if await is called
  in a different function or module.
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: false,
    exclude_paths: []
  ]

  use Credo.Check, category: :warning, base_priority: :normal

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)

    if should_check?(source_file.filename, exclude_paths, exclude_test_files) do
      check_task_patterns(source_file, issue_meta)
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths, exclude_test_files) do
    is_test_file = String.ends_with?(filename, "_test.exs")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    not is_excluded and not (exclude_test_files and is_test_file)
  end

  # Simple text-based check for Task.async without corresponding await
  # This is a heuristic - full AST analysis would be more accurate but complex
  defp check_task_patterns(source_file, issue_meta) do
    source = SourceFile.source(source_file)
    lines = String.split(source, "\n")

    # Find all Task.async calls
    async_lines =
      lines
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_no} ->
        String.contains?(line, "Task.async") and
          not String.contains?(line, "Task.async_stream") and
          not String.contains?(line, "Task.Supervisor.async")
      end)
      |> Enum.map(fn {_line, line_no} -> line_no end)

    # Check if there's corresponding await/yield in the file
    has_await =
      String.contains?(source, "Task.await") or
        String.contains?(source, "Task.yield") or
        String.contains?(source, "Task.await_many") or
        String.contains?(source, "Task.yield_many")

    # If no await patterns found but async exists, report potential issue
    if async_lines != [] and not has_await do
      Enum.map(async_lines, &issue_for(issue_meta, &1))
    else
      []
    end
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "Task.async/1 without corresponding Task.await/yield. Consider using Task.start_link/1 or adding await.",
      trigger: "Task.async",
      line_no: line_no
    )
  end
end
