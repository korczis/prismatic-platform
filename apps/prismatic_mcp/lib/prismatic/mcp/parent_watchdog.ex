defmodule Prismatic.MCP.ParentWatchdog do
  @moduledoc """
  Polls the OS parent pid (PPID) of the current `mix mcp.stdio` process and
  halts the BEAM the moment the parent disappears.

  Why: Claude Code spawns `mix mcp.stdio` per session via `.mcp.json`. The
  primary anti-orphan mechanism is stdin EOF — when Claude Code dies its
  end of the pipe closes, our `IO.read/2` returns `:eof`, and we exit
  cleanly. In practice on macOS this fails for two reasons:

    1. PTY double-close race: if Claude Code is SIGKILLed (not graceful
       SIGTERM) the kernel can leave our stdin half-open long enough for
       the BEAM to look idle but never see EOF.
    2. Daemonized children: any `Port.open/2` or `System.cmd/3` call that
       inherited stdin can hold the pipe open even after the original
       parent died.

  This watchdog is the unconditional safety net: it does not trust stdin.
  Every `@poll_interval_ms` it asks the kernel "is my parent still alive?"
  using `kill -0 <ppid>`. If the answer is "no" (or PPID has been reparented
  to 1/launchd, which is the same signal on Unix), we `System.halt(0)`
  immediately.

  Activation: only called from `Mix.Tasks.Mcp.Stdio.run/1` AFTER
  `app.start` and before `StdioTransport.run/0`. The watchdog runs as a
  detached process linked to nothing — it MUST survive supervisor crashes
  because the whole point is to outlive the BEAM in pathological cases.

  Disabling for tests: set `MCP_DISABLE_PARENT_WATCHDOG=1`.
  """

  require Logger

  @poll_interval_ms 1_500

  @doc """
  Starts the watchdog as a detached process. Returns `{:ok, pid}` on the
  happy path, `:disabled` when the env var is set, and `{:error, reason}`
  if PPID cannot be determined.

  The returned process is unlinked from its caller so a crash in stdio
  transport cannot also take down the watchdog. We rely on `System.halt/1`
  inside the watchdog to terminate the whole BEAM atomically.
  """
  @spec start() :: {:ok, pid()} | :disabled | {:error, term()}
  def start do
    if System.get_env("MCP_DISABLE_PARENT_WATCHDOG") == "1" do
      :disabled
    else
      case current_ppid() do
        {:ok, 1} ->
          Logger.warning(
            "[ParentWatchdog] PPID=1 at boot — already orphaned, halting before harm"
          )

          System.halt(0)

        {:ok, ppid} ->
          pid = spawn(fn -> loop(ppid) end)
          Process.unlink(pid)
          Logger.info("[ParentWatchdog] watching PPID=#{ppid} pid=#{inspect(pid)}")
          {:ok, pid}

        {:error, reason} = err ->
          Logger.error("[ParentWatchdog] could not determine PPID: #{inspect(reason)}")
          err
      end
    end

    # ZERO:RESCUE_OK - watchdog start must report errors, not crash boot
  rescue
    e ->
      Logger.error("[ParentWatchdog] start failed: #{Exception.message(e)}")
      {:error, e}
  end

  @doc """
  Returns the current PPID of this BEAM, or `{:error, reason}` on failure.
  Public so tests can stub via the same path the watchdog uses.
  """
  @spec current_ppid() :: {:ok, pos_integer()} | {:error, term()}
  def current_ppid do
    self_pid = :os.getpid() |> List.to_integer()
    read_ppid(self_pid)
  end

  @doc false
  @spec read_ppid(pos_integer()) :: {:ok, pos_integer()} | {:error, term()}
  def read_ppid(pid) when is_integer(pid) and pid > 0 do
    case System.cmd("ps", ["-o", "ppid=", "-p", to_string(pid)], stderr_to_stdout: true) do
      {output, 0} ->
        case output |> String.trim() |> Integer.parse() do
          {ppid, _} when ppid > 0 -> {:ok, ppid}
          _ -> {:error, {:bad_ppid_output, output}}
        end

      {output, code} ->
        {:error, {:ps_failed, code, output}}
    end
  end

  @doc false
  @spec alive?(pos_integer()) :: boolean()
  def alive?(ppid) when is_integer(ppid) and ppid > 0 do
    case System.cmd("kill", ["-0", to_string(ppid)], stderr_to_stdout: true) do
      {_, 0} -> true
      {_, _} -> false
    end
  end

  defp loop(initial_ppid) do
    Process.sleep(@poll_interval_ms)

    cond do
      not alive?(initial_ppid) ->
        Logger.warning(
          "[ParentWatchdog] parent PPID=#{initial_ppid} gone — halting BEAM (orphan prevention)"
        )

        System.halt(0)

      reparented?(initial_ppid) ->
        Logger.warning(
          "[ParentWatchdog] reparented away from PPID=#{initial_ppid} — halting BEAM"
        )

        System.halt(0)

      true ->
        loop(initial_ppid)
    end
  end

  defp reparented?(initial_ppid) do
    case current_ppid() do
      {:ok, current} -> current != initial_ppid
      {:error, _} -> false
    end
  end
end
