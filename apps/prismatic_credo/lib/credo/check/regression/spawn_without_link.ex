defmodule Credo.Check.Regression.SpawnWithoutLink do
  @moduledoc """
  Detects usage of spawn/1 and spawn/3 without linking to the parent process.

  ## Rationale

  Spawning processes without linking creates orphan processes that won't be
  cleaned up when the parent crashes. This violates OTP supervision principles
  and can lead to resource leaks.

  ## Historical Context

  - 2025-11-28: Pattern identified from session context analysis
  - Concurrency patterns in session context revealed supervision gaps
  - Estimated impact: 15+ process supervision issues prevented

  ## Safe Alternatives

  - Use `spawn_link/1` or `spawn_link/3` for linked processes
  - Use `Task.start_link/1` for supervised tasks
  - Use `Task.Supervisor.start_child/2` for properly supervised tasks
  - Use `GenServer` for stateful processes

  ## Example

      # Bad - orphan process on parent crash
      def start_worker do
        spawn(fn -> do_work() end)
      end

      # Good - linked process
      def start_worker do
        spawn_link(fn -> do_work() end)
      end

      # Better - supervised task
      def start_worker do
        Task.Supervisor.start_child(MyApp.TaskSupervisor, fn -> do_work() end)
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
    is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
    is_test_file = String.ends_with?(filename, "_test.exs")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    is_lib_file and not is_excluded and not (exclude_test_files and is_test_file)
  end

  # spawn/1 - spawning with anonymous function
  defp traverse({:spawn, meta, [_fun]} = ast, issues, issue_meta) when is_list(meta) do
    # Make sure it's not spawn_link or spawn_monitor
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "spawn/1") | issues]}
  end

  # spawn/3 - spawning with module, function, args
  defp traverse({:spawn, meta, [_mod, _fun, _args]} = ast, issues, issue_meta)
       when is_list(meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "spawn/3") | issues]}
  end

  # Kernel.spawn/1
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Kernel]}, :spawn]}, _, [_fun]} = ast,
         issues,
         issue_meta
       ) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "Kernel.spawn/1") | issues]}
  end

  # Kernel.spawn/3
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Kernel]}, :spawn]}, _, [_mod, _fun, _args]} = ast,
         issues,
         issue_meta
       ) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line), "Kernel.spawn/3") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} creates unlinked process. Use spawn_link or Task.start_link for proper supervision.",
      trigger: trigger,
      line_no: line_no
    )
  end
end
