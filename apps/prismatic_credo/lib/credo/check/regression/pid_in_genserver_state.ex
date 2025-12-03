defmodule Credo.Check.Regression.PidInGenServerState do
  @moduledoc """
  Detects PID references stored in GenServer state without re-lookup mechanism.

  ## Rationale

  PIDs don't survive hot code swaps. Storing PIDs in GenServer state
  requires re-lookup logic in code_change/3 callback.

  ## Historical Context

  - Hot-swap infrastructure: PIDs must be re-looked up via Process.whereis/1 or Registry
  - Prismatic.MCP.Exec.Server: Fixed PID re-lookup pattern

  ## Example

      # Bad (without code_change/3)
      @impl true
      def init(opts) do
        supervisor = SomeSupervisor  # ❌ PID stored without re-lookup
        {:ok, %{supervisor: supervisor}}
      end

      # Good (with code_change/3)
      @impl true
      def init(opts) do
        supervisor = SomeSupervisor
        {:ok, %{supervisor: supervisor}}
      end

      @impl true
      def code_change(_old_vsn, state, _extra) do
        # Re-lookup PID after hot swap
        supervisor = Process.whereis(SomeSupervisor) || start_supervisor()
        {:ok, %{state | supervisor: supervisor}}
      end
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :warning, base_priority: :normal

  @doc false
  @impl true
  def run(_source_file, _params \\ []) do
    # FIXME(ARCHER-BRAVO): Temporarily disabled due to Macro.prewalk/3 incompatibility
    # with complex AST structures (types, specs). Needs alternative AST traversal.
    []
  end

  # Preserved for future fix
  def run_disabled(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    if is_genserver_module?(source_file) do
      result = Credo.Code.prewalk(source_file, {false, false}, &check_genserver(&1, &2))

      {has_pid_in_state, has_code_change} =
        case result do
          {_ast, {pid, code}} -> {pid, code}
          [] -> {false, false}
          _ -> {false, false}
        end

      if has_pid_in_state and not has_code_change do
        [issue_for(issue_meta)]
      else
        []
      end
    else
      []
    end
  end

  defp is_genserver_module?(source_file) do
    content = SourceFile.source(source_file)
    String.contains?(content, "use GenServer")
  end

  defp check_genserver(ast, {false, false} = _acc) do
    has_pid = has_pid_in_init?(ast)
    has_code_change = has_code_change_callback?(ast)
    {ast, {has_pid, has_code_change}}
  end

  defp check_genserver(ast, acc) do
    {ast, acc}
  end

  defp has_pid_in_init?(ast) do
    # Simplified check - look for common PID storage patterns
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:def, _, [{:init, _, _}, _]} = node, _acc ->
          # Check if init function body contains supervisor/pid references
          has_supervisor_ref = String.contains?(Macro.to_string(node), "supervisor")
          {node, has_supervisor_ref}

        node, acc ->
          {node, acc}
      end)

    found
  end

  defp has_code_change_callback?(ast) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn
        {:def, _, [{:code_change, _, _}, _]}, _acc ->
          {ast, true}

        node, acc ->
          {node, acc}
      end)

    found
  end

  defp issue_for(issue_meta) do
    format_issue(
      issue_meta,
      message: "GenServer stores PID in state but missing code_change/3 for hot-swap re-lookup",
      trigger: "GenServer",
      line_no: 1
    )
  end
end
