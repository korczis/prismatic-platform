defmodule AppIde.Claude.ProcessManager do
  @moduledoc """
  OS process lifecycle management for Claude Code CLI invocations.

  Spawns `claude` CLI processes using Erlang ports with strict isolation:

  - One process per job (no shared state)
  - Configurable timeouts with forced kill on expiry
  - stdout/stderr capture and forwarding via callback
  - Clean shutdown with SIGTERM then SIGKILL escalation
  - Process group tracking for session-level cleanup

  ## Safety Model

  - Processes run within the validated workspace directory
  - The `--print` flag ensures non-interactive execution
  - Tool allowlists constrain what the CLI can do
  - `--dangerously-skip-permissions` is NEVER used
  - `--permission-mode plan` is used for suggest_diff to prevent writes

  ## Subscription Preservation

  This module invokes `claude` CLI directly (not the API), which uses
  the local Claude Pro/Max subscription. No API keys or tokens are needed.
  The `ANTHROPIC_API_KEY` environment variable is explicitly excluded from
  the process environment to prevent accidental API billing.
  """

  use GenServer

  require Logger

  alias AppIde.Claude.JobTypes

  @type process_id :: String.t()
  @type process_state :: :starting | :running | :completed | :failed | :killed
  @type process_entry :: %{
          id: process_id(),
          job_id: String.t(),
          session_id: String.t(),
          port: port() | nil,
          os_pid: non_neg_integer() | nil,
          state: process_state(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          exit_code: integer() | nil,
          timer_ref: reference() | nil
        }

  @table_name :app_ide_claude_processes
  @kill_escalation_ms 5_000

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Spawns a new Claude Code CLI process for the given job spec.

  The `on_output` callback receives `{:stdout, binary}` or `{:stderr, binary}`
  chunks as they arrive. The `on_complete` callback receives
  `{:ok, exit_code}` or `{:error, reason}` when the process terminates.

  Returns `{:ok, process_id}` on successful spawn.
  """
  @spec spawn_process(String.t(), String.t(), JobTypes.job_spec(), keyword()) ::
          {:ok, process_id()} | {:error, term()}
  def spawn_process(job_id, session_id, job_spec, callbacks \\ []) do
    GenServer.call(__MODULE__, {:spawn, job_id, session_id, job_spec, callbacks}, 15_000)
  end

  @doc """
  Sends a termination signal to a running Claude Code process.

  First sends SIGTERM, then escalates to SIGKILL after a grace period
  if the process has not exited.
  """
  @spec kill_process(process_id()) :: :ok | {:error, :not_found}
  def kill_process(process_id) do
    GenServer.call(__MODULE__, {:kill, process_id}, 15_000)
  end

  @doc """
  Kills all processes belonging to a session.

  Used during session cleanup to ensure no orphaned processes remain.
  """
  @spec kill_session_processes(String.t()) :: :ok
  def kill_session_processes(session_id) do
    GenServer.call(__MODULE__, {:kill_session, session_id}, 15_000)
  end

  @doc """
  Returns the current state of a managed process.
  """
  @spec get_process(process_id()) :: {:ok, process_entry()} | {:error, :not_found}
  def get_process(process_id) do
    case :ets.lookup(@table_name, process_id) do
      [{^process_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all processes for a given session.
  """
  @spec list_session_processes(String.t()) :: [process_entry()]
  def list_session_processes(session_id) do
    :ets.tab2list(@table_name)
    |> Enum.filter(fn {_id, entry} -> entry.session_id == session_id end)
    |> Enum.map(fn {_id, entry} -> entry end)
    |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
  end

  @doc """
  Returns the count of currently running processes.
  """
  @spec running_count() :: non_neg_integer()
  def running_count do
    :ets.tab2list(@table_name)
    |> Enum.count(fn {_id, entry} -> entry.state in [:starting, :running] end)
  end

  # Server callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [
            :public,
            :named_table,
            :set,
            {:read_concurrency, true}
          ])

        ref ->
          ref
      end

    Logger.info("[AppIde.Claude.ProcessManager] Initialized with ETS table #{inspect(table)}")
    {:ok, %{callbacks: %{}}}
  end

  @impl true
  def handle_call({:spawn, job_id, session_id, job_spec, callbacks}, _from, state) do
    case do_spawn(job_id, session_id, job_spec) do
      {:ok, process_id, port, os_pid, timer_ref} ->
        entry = %{
          id: process_id,
          job_id: job_id,
          session_id: session_id,
          port: port,
          os_pid: os_pid,
          state: :running,
          started_at: DateTime.utc_now(),
          completed_at: nil,
          exit_code: nil,
          timer_ref: timer_ref
        }

        :ets.insert(@table_name, {process_id, entry})

        callback_map = %{
          on_output: Keyword.get(callbacks, :on_output, fn _data -> :ok end),
          on_complete: Keyword.get(callbacks, :on_complete, fn _result -> :ok end)
        }

        state = put_in(state, [:callbacks, process_id], callback_map)

        :telemetry.execute(
          [:app_ide, :claude, :process, :spawned],
          %{count: 1},
          %{process_id: process_id, job_id: job_id, session_id: session_id, type: job_spec.type}
        )

        {:reply, {:ok, process_id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:kill, process_id}, _from, state) do
    case :ets.lookup(@table_name, process_id) do
      [{^process_id, entry}] when entry.state in [:starting, :running] ->
        do_terminate(entry)
        {:reply, :ok, state}

      [{^process_id, _entry}] ->
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:kill_session, session_id}, _from, state) do
    :ets.tab2list(@table_name)
    |> Enum.filter(fn {_id, entry} ->
      entry.session_id == session_id and entry.state in [:starting, :running]
    end)
    |> Enum.each(fn {_id, entry} -> do_terminate(entry) end)

    {:reply, :ok, state}
  end

  @impl true
  def handle_info({port, {:data, data}}, state) when is_port(port) do
    case find_process_by_port(port) do
      {:ok, process_id} ->
        invoke_callback(state, process_id, :on_output, {:stdout, data})
        {:noreply, state}

      :not_found ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({port, {:exit_status, exit_code}}, state) when is_port(port) do
    case find_process_by_port(port) do
      {:ok, process_id} ->
        state = handle_process_exit(state, process_id, exit_code)
        {:noreply, state}

      :not_found ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:timeout, process_id}, state) do
    case :ets.lookup(@table_name, process_id) do
      [{^process_id, entry}] when entry.state in [:starting, :running] ->
        Logger.warning(
          "[AppIde.Claude.ProcessManager] Process #{process_id} timed out, terminating"
        )

        do_terminate(entry)
        state = handle_process_exit(state, process_id, :timeout)
        {:noreply, state}

      _ ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:force_kill, os_pid}, state) do
    force_kill_os_process(os_pid)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Process spawning

  defp do_spawn(job_id, _session_id, job_spec) do
    cli_path = resolve_cli_path()

    case cli_path do
      {:error, reason} ->
        Logger.error(
          "[AppIde.Claude.ProcessManager] Cannot spawn process: #{inspect(reason)}. " <>
            "Ensure 'claude' CLI is installed and in PATH, or set :claude_cli_path in :app_ide config."
        )

        {:error, reason}

      path ->
        args = build_cli_args(job_spec)
        env = build_safe_env()

        process_id = generate_process_id(job_id)

        try do
          port =
            Port.open({:spawn_executable, path}, [
              :binary,
              :exit_status,
              :stderr_to_stdout,
              {:args, args},
              {:cd, job_spec.workspace},
              {:env, env}
            ])

          os_pid = extract_os_pid(port)
          timer_ref = schedule_timeout(process_id, job_spec.timeout_ms)

          {:ok, process_id, port, os_pid, timer_ref}
        rescue
          error ->
            Logger.error(
              "[AppIde.Claude.ProcessManager] Failed to open port for #{path}: #{Exception.message(error)}"
            )

            {:error, {:port_open_failed, Exception.message(error)}}
        end
    end
  end

  defp build_cli_args(job_spec) do
    args = [
      "--print",
      "--output-format",
      "stream-json"
    ]

    # Only add --allowedTools if the list is non-empty
    args =
      case job_spec.allowed_tools do
        tools when is_list(tools) and tools != [] ->
          args ++ ["--allowedTools", Enum.join(tools, ",")]

        _ ->
          args
      end

    args =
      if job_spec.type == :suggest_diff do
        args ++ ["--permission-mode", "plan"]
      else
        args
      end

    args =
      if job_spec.model do
        args ++ ["--model", job_spec.model]
      else
        args
      end

    args ++ [job_spec.prompt]
  end

  defp build_safe_env do
    # Explicitly exclude API key to force subscription usage.
    # Convert to charlist tuples as required by Port.open.
    base_env =
      System.get_env()
      |> Map.drop(["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL"])

    Enum.map(base_env, fn {k, v} ->
      {String.to_charlist(k), String.to_charlist(v)}
    end)
  end

  defp resolve_cli_path do
    configured = Application.get_env(:app_ide, :claude_cli_path)

    cond do
      is_binary(configured) && configured != "" && File.exists?(configured) ->
        configured

      is_binary(configured) && configured != "" ->
        # Configured path does not exist -- this is an explicit error, do not fall back
        {:error, :claude_cli_not_found}

      true ->
        case System.find_executable("claude") do
          nil -> {:error, :claude_cli_not_found}
          path -> path
        end
    end
  end

  defp extract_os_pid(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, pid} -> pid
      _ -> 0
    end
  end

  # Process termination

  defp do_terminate(entry) do
    if entry.port && Port.info(entry.port) != nil do
      try do
        Port.close(entry.port)
      rescue
        _ -> :ok
      end
    end

    if entry.os_pid && entry.os_pid > 0 do
      send_signal(entry.os_pid, :sigterm)
      Process.send_after(self(), {:force_kill, entry.os_pid}, @kill_escalation_ms)
    end

    if entry.timer_ref do
      Process.cancel_timer(entry.timer_ref)
    end
  end

  defp force_kill_os_process(os_pid) when is_integer(os_pid) and os_pid > 0 do
    send_signal(os_pid, :sigkill)
  end

  defp force_kill_os_process(_), do: :ok

  defp send_signal(os_pid, :sigterm) do
    System.cmd("kill", ["-TERM", to_string(os_pid)], stderr_to_stdout: true)
  rescue
    _ -> :ok
  end

  defp send_signal(os_pid, :sigkill) do
    System.cmd("kill", ["-KILL", to_string(os_pid)], stderr_to_stdout: true)
  rescue
    _ -> :ok
  end

  # Process exit handling

  defp handle_process_exit(state, process_id, exit_code) do
    case :ets.lookup(@table_name, process_id) do
      [{^process_id, entry}] ->
        final_state = if exit_code == 0, do: :completed, else: :failed

        updated = %{
          entry
          | state: final_state,
            completed_at: DateTime.utc_now(),
            exit_code: exit_code_to_integer(exit_code)
        }

        :ets.insert(@table_name, {process_id, updated})

        if entry.timer_ref, do: Process.cancel_timer(entry.timer_ref)

        result =
          case exit_code do
            0 -> {:ok, 0}
            :timeout -> {:error, :timeout}
            code -> {:error, {:exit_code, code}}
          end

        invoke_callback(state, process_id, :on_complete, result)

        :telemetry.execute(
          [:app_ide, :claude, :process, :completed],
          %{count: 1, exit_code: exit_code_to_integer(exit_code)},
          %{process_id: process_id, job_id: entry.job_id, state: final_state}
        )

        state

      [] ->
        state
    end
  end

  defp exit_code_to_integer(:timeout), do: -1
  defp exit_code_to_integer(code) when is_integer(code), do: code
  defp exit_code_to_integer(_), do: -2

  # Callback invocation

  defp invoke_callback(state, process_id, callback_key, data) do
    case get_in(state, [:callbacks, process_id, callback_key]) do
      nil -> :ok
      fun when is_function(fun, 1) -> fun.(data)
      _ -> :ok
    end
  rescue
    exception ->
      Logger.error(
        "[AppIde.Claude.ProcessManager] Callback error for #{process_id}: #{Exception.message(exception)}"
      )

      :ok
  end

  # Utility functions

  defp find_process_by_port(port) do
    result =
      :ets.tab2list(@table_name)
      |> Enum.find(fn {_id, entry} -> entry.port == port end)

    case result do
      {process_id, _entry} -> {:ok, process_id}
      nil -> :not_found
    end
  end

  defp generate_process_id(job_id) do
    suffix = Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
    "proc_#{job_id}_#{suffix}"
  end

  defp schedule_timeout(process_id, timeout_ms) do
    Process.send_after(self(), {:timeout, process_id}, timeout_ms)
  end
end
