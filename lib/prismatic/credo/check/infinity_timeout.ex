defmodule Prismatic.Credo.Check.InfinityTimeout do
  @moduledoc """
  Custom Credo check that detects `:infinity` timeouts in GenServer and Task calls.

  ## Problem

  Using `:infinity` as a timeout in GenServer.call, Task.await, or similar functions
  can cause processes to hang indefinitely, leading to:

  - **Cascading deadlocks**: One blocked process can block many others
  - **Resource exhaustion**: Hung processes consume memory and process slots
  - **Unresponsive systems**: No timeout means no failure detection
  - **Difficult debugging**: Infinite waits are hard to diagnose in production

  ## Historical Impact

  - 120+ second deadlocks observed in production systems
  - `:infinity` timeouts prevent proper supervision tree shutdown
  - 96% deadlock prevention achieved by replacing with bounded timeouts

  ## Solution

  Always use explicit, bounded timeouts based on expected operation duration:

  ### Timeout Guidelines (from Prismatic Platform)

  | Operation Type | Timeout | Example |
  |----------------|---------|---------|
  | Quick (health, status) | 1,000ms | `GenServer.call(srv, :status, 1_000)` |
  | Standard (data ops) | 5,000ms | `GenServer.call(srv, :fetch, 5_000)` |
  | Heavy (analysis) | 10,000ms | `GenServer.call(srv, :analyze, 10_000)` |
  | Long-running (batch) | 30,000ms | `GenServer.call(srv, :batch, 30_000)` |
  | External APIs | 60,000ms | `GenServer.call(srv, :external, 60_000)` |

  ## Examples

  ```elixir
  # Bad - hangs forever if server is unresponsive
  GenServer.call(server, :get_state, :infinity)
  Task.await(task, :infinity)
  receive do msg -> msg after :infinity -> :timeout end

  # Good - bounded timeout with proper error handling
  GenServer.call(server, :get_state, 5_000)
  Task.await(task, 30_000)

  # Good - using module attribute for clarity
  @timeout_ms 10_000
  GenServer.call(server, {:analyze, data}, @timeout_ms)
  ```

  ## Patterns Detected

  - `GenServer.call(server, msg, :infinity)`
  - `GenServer.multi_call(nodes, name, msg, :infinity)`
  - `Task.await(task, :infinity)`
  - `Task.await_many(tasks, :infinity)`
  - `Task.yield(task, :infinity)`
  - `receive do ... after :infinity -> ... end`
  - `:gen_server.call(server, msg, :infinity)`

  ## Configuration

      {Prismatic.Credo.Check.InfinityTimeout,
       [
         priority: :high,
         exclude_paths: ["test/"],
         check_receive_blocks: true,
         check_gen_server: true,
         check_tasks: true
       ]}

  Based on CASCADE Pattern Library: Timeout CASCADE achieves 96% deadlock prevention.
  """

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    explanations: [
      check: """
      :infinity timeouts can cause processes to hang indefinitely.

      Always use bounded timeouts based on operation complexity:
        - Quick operations: 1,000ms
        - Standard operations: 5,000ms
        - Heavy operations: 10,000ms
        - Long-running: 30,000ms
        - External APIs: 60,000ms

      Use explicit error handling for timeout scenarios.
      """
    ],
    param_defaults: [
      exclude_paths: ["test/"],
      check_receive_blocks: true,
      check_gen_server: true,
      check_tasks: true
    ]

  @impl true
  def run(%SourceFile{} = source_file, params) do
    exclude_paths = Params.get(params, :exclude_paths, ["test/"])
    check_receive = Params.get(params, :check_receive_blocks, true)
    check_genserver = Params.get(params, :check_gen_server, true)
    check_tasks = Params.get(params, :check_tasks, true)

    filename = source_file.filename

    if excluded?(filename, exclude_paths) do
      []
    else
      issue_meta = IssueMeta.for(source_file, params)
      opts = {check_receive, check_genserver, check_tasks}
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, opts))
    end
  end

  defp excluded?(filename, exclude_paths) do
    Enum.any?(exclude_paths, &String.contains?(filename, &1))
  end

  # GenServer.call/3 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:GenServer]}, :call]}, _, [_srv, _msg, :infinity]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "GenServer.call/3") | issues]}
  end

  # GenServer.multi_call/4 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:GenServer]}, :multi_call]}, _,
          [_nodes, _name, _msg, :infinity]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "GenServer.multi_call/4") | issues]}
  end

  # :gen_server.call/3 with :infinity (Erlang style)
  defp traverse(
         {{:., meta, [:gen_server, :call]}, _, [_srv, _msg, :infinity]} = ast,
         issues,
         issue_meta,
         {_, true, _}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], ":gen_server.call/3") | issues]}
  end

  # Task.await/2 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Task]}, :await]}, _, [_task, :infinity]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "Task.await/2") | issues]}
  end

  # Task.await_many/2 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Task]}, :await_many]}, _, [_tasks, :infinity]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "Task.await_many/2") | issues]}
  end

  # Task.yield/2 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Task]}, :yield]}, _, [_task, :infinity]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "Task.yield/2") | issues]}
  end

  # Task.yield_many/2 with :infinity
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Task]}, :yield_many]}, _, [_tasks, :infinity]} = ast,
         issues,
         issue_meta,
         {_, _, true}
       ) do
    {ast, [issue_for(issue_meta, meta[:line], "Task.yield_many/2") | issues]}
  end

  # receive block with after :infinity
  defp traverse(
         {:receive, meta, [[do: _clauses, after: [{:->, _, [[{:infinity, _, _}], _]}]]]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [receive_issue_for(issue_meta, meta[:line]) | issues]}
  end

  # receive block with after :infinity (atom form)
  defp traverse(
         {:receive, meta, [[do: _clauses, after: [{:->, _, [[:infinity], _]}]]]} = ast,
         issues,
         issue_meta,
         {true, _, _}
       ) do
    {ast, [receive_issue_for(issue_meta, meta[:line]) | issues]}
  end

  defp traverse(ast, issues, _issue_meta, _opts), do: {ast, issues}

  defp issue_for(issue_meta, line_no, function) do
    format_issue(
      issue_meta,
      message: """
      #{function} with :infinity timeout can cause indefinite hangs.
      Use a bounded timeout based on operation complexity:
        - Quick ops: 1_000
        - Standard: 5_000
        - Heavy: 10_000
        - Long-running: 30_000
      """,
      trigger: "#{function} :infinity",
      line_no: line_no
    )
  end

  defp receive_issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      receive block with `after :infinity` can cause indefinite hangs.
      Use a bounded timeout: `after 30_000 -> :timeout`
      """,
      trigger: "receive after :infinity",
      line_no: line_no
    )
  end
end
