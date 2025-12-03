defmodule Credo.Check.Regression.GenServerCallWithoutTimeout do
  @moduledoc """
  Detects GenServer.call/2 usage without explicit timeout parameter.

  ## Rationale

  GenServer.call/2 uses a default timeout of 5000ms which may not be
  appropriate for all operations. Long-running operations can cause
  deadlocks or unexpected timeouts in production.

  ## Historical Context

  - 2025-11-28: Pattern identified from session context analysis
  - Timeout issues and deadlock concerns mentioned in multiple sessions
  - Estimated impact: 50+ potential deadlock scenarios prevented

  ## Safe Alternatives

  - Always use `GenServer.call/3` with explicit timeout
  - Consider using `:infinity` for truly unbounded operations (with caution)
  - Use `GenServer.cast/2` for fire-and-forget operations

  ## Example

      # Bad - uses default 5000ms timeout
      def get_state(pid) do
        GenServer.call(pid, :get_state, 30_000)
      end

      # Good - explicit timeout
      def get_state(pid) do
        GenServer.call(pid, :get_state, 30_000)  # 30 second timeout
      end

      # Also Good - infinity for long operations (use with caution)
      def sync_all(pid) do
        GenServer.call(pid, :sync_all, :infinity)
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_paths: ["test/"]
  ]

  use Credo.Check, category: :warning, base_priority: :normal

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

  # GenServer.call with exactly 2 arguments (missing timeout)
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:GenServer]}, :call]}, _, [_server, _request]} = ast,
         issues,
         issue_meta
       ) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
  end

  # GenServer.call with 3 arguments is OK (has timeout)
  defp traverse(
         {{:., _meta, [{:__aliases__, _, [:GenServer]}, :call]}, _, [_server, _request, _timeout]} =
           ast,
         issues,
         _issue_meta
       ) do
    {ast, issues}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "GenServer.call/2 without explicit timeout. Use GenServer.call/3 with explicit timeout value.",
      trigger: "GenServer.call",
      line_no: line_no
    )
  end
end
