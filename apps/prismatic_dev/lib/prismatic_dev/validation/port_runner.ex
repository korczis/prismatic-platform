defmodule Prismatic.Dev.Validation.PortRunner do
  @moduledoc """
  Subprocess execution with a hard deadline, via `Port.open/2`.

  `System.cmd/3` has no timeout, and killing a `Task` that wraps it leaves the
  OS process running. This runner opens a port with `:exit_status`, streams
  combined stdout+stderr, and on deadline expiry terminates the OS process
  group (TERM, then KILL) before returning `{:timeout, partial_output}` — the
  same guarantee the pre-commit hook implements in shell with its
  `cleanup_descendants` trap.
  """

  alias Prismatic.Dev.Validation.GitEnv

  @typedoc "Execution result."
  @type result ::
          {:ok, output :: String.t(), exit_code :: non_neg_integer()} | {:timeout, String.t()}

  @doc """
  Run `executable` with `args` in `cwd`, merging `env` over a git-scrubbed
  environment, with a `timeout_ms` deadline. A `nil` value unsets that
  variable in the child.

  Output is combined stdout+stderr, tail-capped at `max_output_bytes`
  (default 64 KiB) to keep evidence records bounded. The accumulator is
  flattened and trimmed whenever it exceeds twice the cap, so resident output
  never exceeds `2 * max_output_bytes` regardless of how much the command
  writes.
  """
  @spec run(
          String.t(),
          [String.t()],
          String.t(),
          %{optional(String.t()) => String.t() | nil},
          pos_integer(),
          keyword()
        ) ::
          result()
  def run(executable, args, cwd, env, timeout_ms, opts \\ []) do
    max_bytes = Keyword.get(opts, :max_output_bytes, 65_536)

    case System.find_executable(executable) do
      nil ->
        {:ok, "executable not found: #{executable}", 127}

      resolved ->
        port =
          Port.open({:spawn_executable, resolved}, [
            :binary,
            :exit_status,
            :stderr_to_stdout,
            :hide,
            args: args,
            cd: cwd,
            env: port_env(env)
          ])

        os_pid =
          case Port.info(port, :os_pid) do
            {:os_pid, pid} -> pid
            nil -> nil
          end

        deadline = System.monotonic_time(:millisecond) + timeout_ms
        collect(port, os_pid, deadline, [], max_bytes)
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp collect(port, os_pid, deadline, acc, max_bytes) do
    remaining = deadline - System.monotonic_time(:millisecond)

    if remaining <= 0 do
      terminate(port, os_pid)
      {:timeout, tail(acc, max_bytes)}
    else
      receive do
        {^port, {:data, chunk}} ->
          collect(port, os_pid, deadline, cap([acc, chunk], max_bytes), max_bytes)

        {^port, {:exit_status, code}} ->
          {:ok, tail(acc, max_bytes), code}
      after
        min(remaining, 1_000) ->
          collect(port, os_pid, deadline, acc, max_bytes)
      end
    end
  end

  defp terminate(port, os_pid) do
    if is_integer(os_pid) do
      # erl_child_setup starts every port child as the leader of its own
      # process group (verified: PGID == PID for a spawned `sh`, its parent is
      # erl_child_setup). A negative pid therefore addresses the whole tree the
      # command forked — `mix test` children included — not just the direct
      # child, which is what `kill <pid>` would reach.
      group = "-" <> Integer.to_string(os_pid)
      System.cmd("kill", ["-TERM", "--", group], stderr_to_stdout: true)
      Process.sleep(500)
      System.cmd("kill", ["-KILL", "--", group], stderr_to_stdout: true)
    end

    if Port.info(port) != nil, do: Port.close(port)
  catch
    # Port may already be closed by the exit racing the kill; that is the
    # desired terminal state, not an error.
    :error, :badarg -> :ok
  end

  defp port_env(env) do
    env
    |> GitEnv.merged()
    |> Enum.map(fn
      {key, nil} -> {String.to_charlist(key), false}
      {key, value} -> {String.to_charlist(key), String.to_charlist(value)}
    end)
  end

  defp cap(iodata, max_bytes) do
    binary = IO.iodata_to_binary(iodata)

    if byte_size(binary) > max_bytes * 2 do
      [tail_binary(binary, max_bytes)]
    else
      [binary]
    end
  end

  defp tail(acc, max_bytes), do: acc |> IO.iodata_to_binary() |> tail_binary(max_bytes)

  defp tail_binary(binary, max_bytes) when byte_size(binary) <= max_bytes, do: binary

  defp tail_binary(binary, max_bytes) do
    binary_part(binary, byte_size(binary) - max_bytes, max_bytes)
  end
end
