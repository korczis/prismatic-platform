defmodule Prismatic.Autoevolve.GateCommand do
  @moduledoc """
  Runs one external command with a real deadline and kills its whole OS process tree when
  the deadline passes or when the calling process dies.

  `System.cmd/3` has no `:timeout` option (passing one raises `ArgumentError` before any port
  opens), and killing the BEAM process that waits on a port only closes the port's stdin: the
  OS process keeps running. Quality gates (`mix compile --force`, `mix test --cover`) run for
  minutes, so both gaps matter. This module closes them:

  1. A watcher process owns the port: `Port.open({:spawn_executable, path}, ...)` with
     `:exit_status`. It collects the output against a monotonic deadline and sends the result
     to the caller. The caller owns no port, so a caller that traps exits never receives a
     port `:EXIT`.
  2. On timeout the watcher signals the port's OS process **and every descendant** found in
     one `ps` snapshot with `TERM`, then waits for the port's `{:exit_status, _}` message.
     That message is the monitor on the child: there is no `ps` polling loop. After it
     arrives, or after `:grace_ms` without it, one more snapshot finds whatever is still
     alive (a process that ignored `TERM`, or a descendant that left the output pipe), and
     those get `KILL`. A `sh -c 'sleep 30; :'` child therefore dies with its shell instead of
     being re-parented to init.
  3. The watcher monitors the caller. If the caller dies before the command finishes (an
     ExUnit timeout, `GenServer.stop/1`, a supervisor kill), the watcher kills the tree in
     the same way. The watcher is not linked to the caller, so a watcher failure can never
     take the caller down; the caller then gets `{:error, {:watcher_down, reason}}`.
  4. Every child gets `PRISMATIC_QUALITY_GATE_CHILD=1` in its environment. Gate runners
     refuse to start when they see it (`nested?/0`), so a gate that runs `mix test` can never
     recurse into a test that runs the gates again (the 2026-10-06 mcp.stdio self-spawn class,
     #2069).

  ## Output

  Only the last `:max_output_bytes` (default 1 MiB) are kept: a gate's verdict is in its tail
  (test summary, coverage total), and a runaway command must not grow memory without bound.
  When bytes were dropped, the output starts with one notice line, for example
  `[gate output truncated, kept the last 1048576 of 5242880 bytes]`, and `truncated?/1`
  returns `true` for it. The notice holds no colon and no word a gate parser counts
  (`warning:`, `failed`, a `.ex` suffix), so line-counting parsers see one neutral line. A
  count read from truncated output is a lower bound.

  ## Limits

  The descendant snapshot is taken once before `TERM` and once after. A process forked
  between the first snapshot and the signal is missed unless it is still alive at the second
  one, and a PID recycled inside the grace period could in principle be signalled. Both
  windows are short (the grace period defaults to 2 s). The `ps` and `kill` utilities
  themselves are short-lived and terminate on their own. If the watcher itself crashes, its
  port closes and the command's tree is not killed.
  """

  require Logger

  @nested_env "PRISMATIC_QUALITY_GATE_CHILD"
  @default_timeout_ms 60_000
  @default_grace_ms 2_000
  @default_max_output_bytes 1_048_576
  @truncation_prefix "[gate output truncated, kept the last "

  @type result ::
          {:ok, output :: String.t(), exit_status :: non_neg_integer()}
          | {:timeout, partial_output :: String.t()}
          | {:error, reason :: term()}

  @typedoc "One `ps` row: `{pid, parent_pid, state}`."
  @type process_row :: {pos_integer(), non_neg_integer(), String.t()}

  @type option ::
          {:timeout_ms, pos_integer()}
          | {:cd, Path.t()}
          | {:env, [{String.t(), String.t()}]}
          | {:grace_ms, non_neg_integer()}
          | {:max_output_bytes, pos_integer()}
          | {:process_table, (-> {:ok, [process_row()]} | {:error, term()})}

  @doc """
  Name of the environment variable that marks a process as a gate child.
  """
  @spec nested_env() :: String.t()
  def nested_env, do: @nested_env

  @doc """
  Returns `true` when the current OS process was started by `run/2`.
  """
  @spec nested?() :: boolean()
  def nested?, do: System.get_env(@nested_env) == "1"

  @doc """
  Returns `true` when `output`, as returned by `run/2`, starts with the truncation notice.

  The check reads the output's first bytes only, so a command whose own output begins with
  the notice text also reads as truncated.
  """
  @spec truncated?(String.t()) :: boolean()
  def truncated?(output) when is_binary(output),
    do: String.starts_with?(output, @truncation_prefix)

  @doc """
  Runs `argv` and waits at most `:timeout_ms` (default 60 s) for it to exit.

  Options: `:cd`, `:env`, `:timeout_ms`, `:grace_ms` (default 2 s between `TERM` and `KILL`),
  `:max_output_bytes` (default 1 MiB, see "Output" in the moduledoc), and `:process_table`,
  the function that reads one `ps` snapshot (default `process_table/0`; a seam for tests).

  Returns `{:ok, output, exit_status}` when the command exits, `{:timeout, partial_output}`
  when the deadline passes (the process tree has been killed by then), or `{:error, reason}`
  when the command could not be started or its watcher died.
  """
  @spec run([String.t()], [option()]) :: result()
  def run(argv, opts \\ [])

  def run([command | args], opts) when is_binary(command) do
    settings = %{
      command: command,
      timeout_ms: Keyword.get(opts, :timeout_ms, @default_timeout_ms),
      grace_ms: Keyword.get(opts, :grace_ms, @default_grace_ms),
      max_bytes: Keyword.get(opts, :max_output_bytes, @default_max_output_bytes),
      process_table: Keyword.get(opts, :process_table, &process_table/0)
    }

    case find_executable(command) do
      {:ok, executable} -> run_watched(executable, args, opts, settings)
      {:error, _reason} = error -> error
    end
  end

  def run(argv, _opts), do: {:error, {:invalid_argv, argv}}

  @doc """
  Reads one `ps` snapshot of every process as `{pid, parent_pid, state}` rows.
  """
  @spec process_table() :: {:ok, [process_row()]} | {:error, term()}
  def process_table do
    case run_utility("ps", ["-A", "-o", "pid=", "-o", "ppid=", "-o", "stat="]) do
      {:ok, output, 0} -> {:ok, parse_process_table(output)}
      {:ok, output, status} -> {:error, {:ps_failed, status, output}}
      {:error, _reason} = error -> error
    end
  end

  @doc """
  Returns `true` when an OS process with `os_pid` exists and is not a zombie, from one `ps`
  snapshot.
  """
  @spec alive?(integer()) :: boolean()
  def alive?(os_pid) when is_integer(os_pid) and os_pid > 0 do
    case process_table() do
      {:ok, table} -> live_in(table, [os_pid]) != []
      {:error, _reason} -> false
    end
  end

  def alive?(_os_pid), do: false

  @doc """
  Returns the PIDs of every descendant of `os_pid`, from one `ps` snapshot.
  """
  @spec descendants(pos_integer()) :: [pos_integer()]
  def descendants(os_pid) when is_integer(os_pid) do
    case process_table() do
      {:ok, table} -> descendants_in(table, [os_pid])
      {:error, _reason} -> []
    end
  end

  # -- caller side --------------------------------------------------------------------------

  defp find_executable(command) do
    case System.find_executable(command) do
      nil -> {:error, {:executable_not_found, command}}
      path -> {:ok, path}
    end
  end

  defp run_watched(executable, args, opts, settings) do
    caller = self()
    reply_ref = make_ref()

    {watcher, monitor_ref} =
      spawn_monitor(fn -> watch(caller, reply_ref, executable, args, opts, settings) end)

    await_result(watcher, monitor_ref, reply_ref)
  end

  # Why no `after`: the watcher bounds the run itself (deadline, then grace for TERM and a
  # final KILL), so its reply or its :DOWN always arrives.
  defp await_result(watcher, monitor_ref, reply_ref) do
    receive do
      {^reply_ref, result} ->
        Process.demonitor(monitor_ref, [:flush])
        result

      {:DOWN, ^monitor_ref, :process, ^watcher, reason} ->
        {:error, {:watcher_down, reason}}
    end
  end

  # -- watcher side -------------------------------------------------------------------------

  defp watch(caller, reply_ref, executable, args, opts, settings) do
    caller_ref = Process.monitor(caller)

    result =
      case open_port(executable, args, opts) do
        {:ok, port} -> supervise(port, caller_ref, settings)
        {:error, _reason} = error -> error
      end

    send(caller, {reply_ref, result})
  end

  defp open_port(executable, args, opts) do
    env =
      opts
      |> Keyword.get(:env, [])
      |> Enum.map(fn {key, value} -> {to_charlist(key), to_charlist(value)} end)

    port_opts =
      [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        :hide,
        args: args,
        env: [{to_charlist(@nested_env), ~c"1"} | env]
      ] ++ cd_option(Keyword.get(opts, :cd))

    {:ok, Port.open({:spawn_executable, executable}, port_opts)}
  rescue
    error in [ArgumentError, ErlangError] -> {:error, {:spawn_failed, Exception.message(error)}}
  end

  defp cd_option(nil), do: []
  defp cd_option(dir), do: [cd: to_charlist(dir)]

  defp supervise(port, caller_ref, settings) do
    os_pid = port_os_pid(port)
    deadline = now_ms() + settings.timeout_ms

    case collect(port, caller_ref, deadline, {[], 0, 0}, settings.max_bytes) do
      {:exited, buffer, status} ->
        {:ok, render(buffer, settings.max_bytes), status}

      {:deadline, buffer} ->
        Logger.warning("Gate command timed out; killing its process tree",
          command: settings.command,
          os_pid: os_pid,
          timeout_ms: settings.timeout_ms
        )

        stop_tree(port, os_pid, settings)
        {:timeout, render(buffer, settings.max_bytes)}

      # Nobody reads this reply; the caller is gone. The tree is what matters.
      {:caller_down, _buffer} ->
        stop_tree(port, os_pid, settings)
        {:error, :caller_down}
    end
  end

  defp port_os_pid(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, os_pid} -> os_pid
      nil -> nil
    end
  end

  defp collect(port, caller_ref, deadline, buffer, max_bytes) do
    remaining = max(deadline - now_ms(), 0)

    receive do
      {^port, {:data, data}} ->
        collect(port, caller_ref, deadline, append(buffer, data, max_bytes), max_bytes)

      {^port, {:exit_status, status}} ->
        {:exited, buffer, status}

      {:DOWN, ^caller_ref, :process, _caller, _reason} ->
        {:caller_down, buffer}
    after
      remaining -> {:deadline, buffer}
    end
  end

  # -- output buffer ------------------------------------------------------------------------
  #
  # {iodata, kept_bytes, total_bytes}. Why trim at twice the cap and not at the cap: trimming
  # copies the kept bytes, and doing it on every chunk past the cap would copy max_bytes per
  # chunk. At 2x the copies amortise to O(total output).

  defp append({iodata, size, total}, data, max_bytes) do
    new_size = size + byte_size(data)
    new_iodata = [iodata | data]
    new_total = total + byte_size(data)

    if new_size > 2 * max_bytes do
      {tail(new_iodata, new_size, max_bytes), max_bytes, new_total}
    else
      {new_iodata, new_size, new_total}
    end
  end

  defp tail(iodata, size, max_bytes) when size > max_bytes do
    binary = IO.iodata_to_binary(iodata)
    binary_part(binary, size - max_bytes, max_bytes)
  end

  defp tail(iodata, _size, _max_bytes), do: IO.iodata_to_binary(iodata)

  defp render({iodata, size, total}, max_bytes) do
    kept = tail(iodata, size, max_bytes)

    if total > byte_size(kept) do
      @truncation_prefix <> "#{byte_size(kept)} of #{total} bytes]\n" <> kept
    else
      kept
    end
  end

  # -- killing the tree ---------------------------------------------------------------------

  defp stop_tree(port, nil, _settings), do: close_port(port)

  defp stop_tree(port, os_pid, settings) do
    tree =
      case settings.process_table.() do
        {:ok, table} -> [os_pid | descendants_in(table, [os_pid])]
        {:error, _reason} -> [os_pid]
      end

    signal(tree, "TERM")
    exited? = await_exit_status(port, now_ms() + settings.grace_ms)

    # One snapshot, not a polling loop: what is still alive now ignored TERM or left the
    # output pipe. An unreadable table after a missing exit status KILLs the whole tree.
    survivors =
      case settings.process_table.() do
        {:ok, table} ->
          live = live_in(table, tree)
          live ++ descendants_in(table, live)

        {:error, _reason} ->
          if exited?, do: [], else: tree
      end

    signal(survivors, "KILL")
    close_port(port)
  end

  # Why the exit status and not `ps`: erts sends {:exit_status, _} once the child has exited
  # and its output pipe has closed, so it is the monitor on the OS process. Output that
  # arrives meanwhile is discarded; the partial output was taken at the deadline.
  defp await_exit_status(port, deadline) do
    remaining = max(deadline - now_ms(), 0)

    receive do
      {^port, {:data, _data}} -> await_exit_status(port, deadline)
      {^port, {:exit_status, _status}} -> true
    after
      remaining -> false
    end
  end

  defp close_port(port) do
    safe_close(port)
    flush_port(port)
  end

  defp safe_close(port) do
    Port.close(port)
    :ok
  rescue
    # Port.close/1 raises ArgumentError when the port has already closed.
    ArgumentError -> :ok
  end

  defp flush_port(port) do
    receive do
      {^port, _message} -> flush_port(port)
    after
      0 -> :ok
    end
  end

  defp signal([], _signal), do: :ok

  defp signal(pids, signal) do
    args = ["-" <> signal | pids |> Enum.uniq() |> Enum.map(&Integer.to_string/1)]
    _ = run_utility("kill", args)
    :ok
  end

  defp now_ms, do: System.monotonic_time(:millisecond)

  defp run_utility(name, args) do
    case System.find_executable(name) do
      nil ->
        {:error, {:executable_not_found, name}}

      path ->
        {output, status} = System.cmd(path, args, stderr_to_stdout: true)
        {:ok, output, status}
    end
  end

  # -- process table ------------------------------------------------------------------------

  defp parse_process_table(output) do
    output
    |> String.split("\n", trim: true)
    |> Enum.flat_map(fn line ->
      case String.split(line, ~r/\s+/, trim: true) do
        [pid, ppid, stat | _rest] -> parse_row(pid, ppid, stat)
        _ -> []
      end
    end)
  end

  defp parse_row(pid, ppid, stat) do
    case {Integer.parse(pid), Integer.parse(ppid)} do
      {{pid, ""}, {ppid, ""}} -> [{pid, ppid, stat}]
      _ -> []
    end
  end

  defp live_in(table, pids) do
    for {pid, _ppid, stat} <- table, pid in pids, not String.starts_with?(stat, "Z"), do: pid
  end

  defp descendants_in(table, roots), do: collect_descendants(table, roots, [])

  defp collect_descendants(_table, [], found), do: Enum.reverse(found)

  defp collect_descendants(table, [parent | rest], found) do
    children = for {pid, ^parent, _stat} <- table, pid not in found, do: pid
    collect_descendants(table, rest ++ children, Enum.reverse(children) ++ found)
  end
end
