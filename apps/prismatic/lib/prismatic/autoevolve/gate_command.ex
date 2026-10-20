defmodule Prismatic.Autoevolve.GateCommand do
  @moduledoc """
  Runs one external command with a real deadline and kills its whole OS process tree when
  the deadline passes or when the calling process dies.

  `System.cmd/3` has no `:timeout` option (passing one raises `ArgumentError` before any port
  opens), and killing the BEAM process that waits on a port only closes the port's stdin: the
  OS process keeps running. Quality gates (`mix compile --force`, `mix test --cover`) run for
  minutes, so both gaps matter. This module closes them:

  1. The command runs under `Port.open({:spawn_executable, path}, ...)` with `:exit_status`,
     and output is collected against a monotonic deadline.
  2. On timeout, `kill_tree/2` signals the port's OS process **and every descendant** found in
     a `ps` snapshot: `TERM` first, then `KILL` for any survivor after a grace period. A
     `sh -c 'sleep 30; :'` child therefore dies with its shell instead of being re-parented
     to init.
  3. A watcher process monitors the caller. If the caller dies before the command finishes
     (an ExUnit timeout, `GenServer.stop/1`, a supervisor kill), the watcher kills the tree.
     The watcher monitors rather than links, so a watcher failure can never take the caller
     down with it.
  4. Every child gets `PRISMATIC_QUALITY_GATE_CHILD=1` in its environment. Gate runners
     refuse to start when they see it (`nested?/0`), so a gate that runs `mix test` can never
     recurse into a test that runs the gates again (the 2026-10-06 mcp.stdio self-spawn class,
     #2069).

  ## Limits

  The descendant snapshot is taken once per signal round. A process forked after the
  snapshot and before the signal is missed, and a PID recycled inside the grace period could
  in principle be signalled. Both windows are short (the grace period defaults to 2 s). The
  `ps` and `kill` utilities themselves are short-lived and terminate on their own.
  """

  require Logger

  @nested_env "PRISMATIC_QUALITY_GATE_CHILD"
  @default_grace_ms 2_000
  @default_max_output_bytes 1_048_576
  @poll_interval_ms 50

  @type result ::
          {:ok, output :: String.t(), exit_status :: non_neg_integer()}
          | {:timeout, partial_output :: String.t()}
          | {:error, reason :: term()}

  @type option ::
          {:timeout_ms, pos_integer()}
          | {:cd, Path.t()}
          | {:env, [{String.t(), String.t()}]}
          | {:grace_ms, non_neg_integer()}
          | {:max_output_bytes, pos_integer()}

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
  Runs `argv` and waits at most `:timeout_ms` (default 60 s) for it to exit.

  Only the last `:max_output_bytes` (default 1 MiB) of output are kept: a gate's verdict is
  in its tail (test summary, coverage total), and a runaway command must not grow the
  caller's heap without bound.

  Returns `{:ok, output, exit_status}` when the command exits, `{:timeout, partial_output}`
  when the deadline passes (the process tree has been killed by then), or `{:error, reason}`
  when the command could not be started.
  """
  @spec run([String.t()], [option()]) :: result()
  def run(argv, opts \\ [])

  def run([command | args], opts) when is_binary(command) do
    timeout_ms = Keyword.get(opts, :timeout_ms, 60_000)
    grace_ms = Keyword.get(opts, :grace_ms, @default_grace_ms)
    max_bytes = Keyword.get(opts, :max_output_bytes, @default_max_output_bytes)

    with {:ok, executable} <- find_executable(command),
         {:ok, port} <- open_port(executable, args, opts) do
      os_pid = port_os_pid(port)
      watcher = start_watcher(self(), os_pid, grace_ms)
      deadline = System.monotonic_time(:millisecond) + timeout_ms
      result = collect(port, deadline, {[], 0}, max_bytes)

      if match?({:timeout, _}, result) do
        Logger.warning("Gate command timed out; killing its process tree",
          command: command,
          os_pid: os_pid,
          timeout_ms: timeout_ms
        )

        kill_tree(os_pid, grace_ms: grace_ms)
        close_port(port)
      end

      stop_watcher(watcher)
      drain_port_exit(port)
      result
    end
  end

  def run(argv, _opts), do: {:error, {:invalid_argv, argv}}

  @doc """
  Signals `os_pid` and every descendant with `TERM`, then `KILL`s whatever is still alive
  after `:grace_ms`. Returns `:ok` whether or not the processes existed.
  """
  @spec kill_tree(pos_integer(), [option()]) :: :ok
  def kill_tree(os_pid, opts \\ [])

  def kill_tree(os_pid, opts) when is_integer(os_pid) and os_pid > 0 do
    grace_ms = Keyword.get(opts, :grace_ms, @default_grace_ms)
    pids = [os_pid | descendants(os_pid)]

    signal(pids, "TERM")
    wait_until_dead(pids, System.monotonic_time(:millisecond) + grace_ms)

    case Enum.filter(pids, &alive?/1) do
      [] -> :ok
      survivors -> signal(survivors ++ descendants_of_all(survivors), "KILL")
    end
  end

  def kill_tree(_os_pid, _opts), do: :ok

  @doc """
  Returns `true` when an OS process with `os_pid` exists and is not a zombie.
  """
  @spec alive?(integer()) :: boolean()
  def alive?(os_pid) when is_integer(os_pid) and os_pid > 0 do
    case run_utility("ps", ["-o", "stat=", "-p", Integer.to_string(os_pid)]) do
      {:ok, stat, 0} -> not zombie_or_empty?(String.trim(stat))
      _ -> false
    end
  end

  def alive?(_os_pid), do: false

  @doc """
  Returns the PIDs of every descendant of `os_pid`, from one `ps` snapshot.
  """
  @spec descendants(pos_integer()) :: [pos_integer()]
  def descendants(os_pid) when is_integer(os_pid) do
    case run_utility("ps", ["-A", "-o", "pid=", "-o", "ppid="]) do
      {:ok, output, 0} -> output |> parse_process_table() |> collect_descendants([os_pid], [])
      _ -> []
    end
  end

  # -- running ------------------------------------------------------------------------------

  defp find_executable(command) do
    case System.find_executable(command) do
      nil -> {:error, {:executable_not_found, command}}
      path -> {:ok, path}
    end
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

  defp port_os_pid(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, os_pid} -> os_pid
      nil -> nil
    end
  end

  defp collect(port, deadline, acc, max_bytes) do
    remaining = max(deadline - System.monotonic_time(:millisecond), 0)

    receive do
      {^port, {:data, data}} -> collect(port, deadline, append(acc, data, max_bytes), max_bytes)
      {^port, {:exit_status, status}} -> {:ok, tail(acc, max_bytes), status}
    after
      remaining -> {:timeout, tail(acc, max_bytes)}
    end
  end

  # Why trim at twice the cap and not at the cap: trimming copies the kept bytes, and doing
  # it on every chunk past the cap would copy max_bytes per chunk. At 2x the copies amortise
  # to O(total output).
  defp append({iodata, size}, data, max_bytes) do
    acc = {[iodata | data], size + byte_size(data)}

    case acc do
      {_iodata, new_size} when new_size > 2 * max_bytes -> {tail(acc, max_bytes), max_bytes}
      _within_bound -> acc
    end
  end

  defp tail({iodata, size}, max_bytes) when size > max_bytes do
    binary = IO.iodata_to_binary(iodata)
    binary_part(binary, size - max_bytes, max_bytes)
  end

  defp tail({iodata, _size}, _max_bytes), do: IO.iodata_to_binary(iodata)

  defp close_port(port) do
    receive do
      {^port, {:exit_status, _status}} -> :ok
    after
      0 -> safe_close(port)
    end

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

  # A caller that traps exits receives {:EXIT, port, _} when the port closes; leave none behind
  # for its handle_info/2 to trip over.
  defp drain_port_exit(port) do
    if Process.info(self(), :trap_exit) == {:trap_exit, true} do
      receive do
        {:EXIT, ^port, _reason} -> :ok
      after
        100 -> :ok
      end
    end

    :ok
  end

  # -- watcher ------------------------------------------------------------------------------

  defp start_watcher(_owner, nil, _grace_ms), do: nil

  defp start_watcher(owner, os_pid, grace_ms) do
    spawn(fn ->
      ref = Process.monitor(owner)

      receive do
        :done ->
          Process.demonitor(ref, [:flush])

        {:DOWN, ^ref, :process, ^owner, _reason} ->
          kill_tree(os_pid, grace_ms: grace_ms)
      end
    end)
  end

  defp stop_watcher(nil), do: :ok
  defp stop_watcher(watcher), do: send(watcher, :done)

  # -- signalling ---------------------------------------------------------------------------

  defp signal([], _signal), do: :ok

  defp signal(pids, signal) do
    args = ["-" <> signal | pids |> Enum.uniq() |> Enum.map(&Integer.to_string/1)]
    _ = run_utility("kill", args)
    :ok
  end

  defp wait_until_dead(pids, deadline) do
    cond do
      not Enum.any?(pids, &alive?/1) ->
        :ok

      System.monotonic_time(:millisecond) >= deadline ->
        :ok

      true ->
        receive do
        after
          @poll_interval_ms -> wait_until_dead(pids, deadline)
        end
    end
  end

  defp descendants_of_all(pids), do: Enum.flat_map(pids, &descendants/1)

  defp run_utility(name, args) do
    case System.find_executable(name) do
      nil ->
        {:error, {:executable_not_found, name}}

      path ->
        {output, status} = System.cmd(path, args, stderr_to_stdout: true)
        {:ok, output, status}
    end
  end

  defp zombie_or_empty?(""), do: true
  defp zombie_or_empty?(stat), do: String.starts_with?(stat, "Z")

  defp parse_process_table(output) do
    output
    |> String.split("\n", trim: true)
    |> Enum.flat_map(fn line ->
      case String.split(line, ~r/\s+/, trim: true) do
        [pid, ppid] -> parse_pair(pid, ppid)
        _ -> []
      end
    end)
  end

  defp parse_pair(pid, ppid) do
    case {Integer.parse(pid), Integer.parse(ppid)} do
      {{pid, ""}, {ppid, ""}} -> [{pid, ppid}]
      _ -> []
    end
  end

  defp collect_descendants(_table, [], found), do: Enum.reverse(found)

  defp collect_descendants(table, [parent | rest], found) do
    children = for {pid, ^parent} <- table, pid not in found, do: pid
    collect_descendants(table, rest ++ children, Enum.reverse(children) ++ found)
  end
end
