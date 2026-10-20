defmodule PrismaticWeb.DevTools.TestRunner do
  @moduledoc """
  Test runner for the Prismatic Platform with real-time results streaming.

  Features:
  - Real-time test execution with live progress updates
  - Test filtering by app, pattern, or tag
  - Coverage integration with existing Coverage tool
  - Test history and performance tracking
  - Watcher mode: re-runs the tests of the apps whose files changed
  - Bounded parallel execution across umbrella apps

  ## Runs are bounded (#2087)

  Each app's suite runs as a task under `PrismaticWeb.DevTools.TestRunnerTaskSupervisor`,
  at most `:max_concurrency` (default 3) at a time; the rest wait in a queue. `parallel:
  false` runs one app at a time. Every run, whatever triggered it, resets `total_apps` and
  `completed_apps`, and a trigger that arrives while a run is in flight starts no second
  batch: file changes seen meanwhile are queued for one follow-up run.

  The default runner executes `mix test` through `Prismatic.Autoevolve.GateCommand`, which
  bounds it with a deadline (`:run_timeout_ms`, default 15 minutes) and kills the whole OS
  process tree when the deadline passes or when the task running it dies.
  `stop_tests/0` terminates the in-flight tasks, so stopping a run also stops its `mix`
  processes instead of orphaning them.

  ## Watcher

  `start_watcher/1` subscribes to a real `FileSystem` worker on `apps/*/lib` and
  `apps/*/test` under the watch root. Only a `.ex`/`.exs` change triggers anything: the apps
  it belongs to are collected for `:watch_cooldown_ms` (default 2 s) and then only those
  apps run. The watch root is resolved to its real path, because macOS FSEvents reports
  `/private/var/...` for a directory watched as `/var/...`. The worker is monitored, not
  linked: if it stops, the watcher is cleared and `{:test_runner_watcher, %{running: false}}`
  is broadcast on `"test_runner_status"`. `stop_watcher/0` really stops it, and a second
  `start_watcher/1` reports `{:ok, :already_running}` instead of stacking another watcher.
  Before #2087 the "watcher" sent a dummy change every 5 s that re-ran `mix test` for every
  app, and could not be stopped.

  ## Configuration

  Read from `start_link/1` options first, then from
  `config :prismatic_web, PrismaticWeb.DevTools.TestRunner, ...`:

    * `:runner` - `(app, options, root -> {:ok, [test_result]} | {:error, term})`, or
      `:disabled` to refuse every run (default: `mix test` via `GateCommand`)
    * `:watcher_starter` - `(dirs -> {:ok, pid} | {:error, term} | :ignore)`, called in the
      runner process and expected to subscribe it, or `:disabled` (default: `FileSystem`)
    * `:mix_command` - executable the default runner starts for each app (default: `"mix"`,
      resolved on `PATH`); a seam so tests can run the default runner against a stub
    * `:root` - umbrella root (default: `Prismatic.MCP.PathGuard.project_root/0`)
    * `:max_concurrency`, `:watch_cooldown_ms`, `:run_timeout_ms`, `:task_supervisor`

  `config/test.exs` sets `runner: :disabled` and `watcher_starter: :disabled`, so no test
  can spawn `mix test` or watch the working tree by accident.
  """

  use GenServer

  alias Prismatic.Autoevolve.GateCommand
  alias Prismatic.MCP.PathGuard

  require Logger

  @tests_table :dev_tools_tests
  @results_table :dev_tools_test_results
  @history_table :dev_tools_test_history

  @default_task_supervisor PrismaticWeb.DevTools.TestRunnerTaskSupervisor
  @default_max_concurrency 3
  @default_watch_cooldown_ms 2_000
  @default_run_timeout_ms to_timeout(minute: 15)
  @default_mix_command "mix"
  @watched_subdirs ["lib", "test"]
  @source_extensions [".ex", ".exs"]

  @type test_status :: :pending | :running | :passed | :failed | :skipped
  @type test_result :: %{
          app: String.t(),
          test_file: String.t(),
          test_name: String.t(),
          status: test_status(),
          duration_ms: non_neg_integer(),
          failure_reason: String.t() | nil,
          timestamp: DateTime.t()
        }

  @type run_options :: %{
          optional(:apps) => [String.t()],
          optional(:pattern) => String.t() | nil,
          optional(:tags) => [String.t()],
          optional(:coverage) => boolean(),
          optional(:parallel) => boolean(),
          optional(:verbose) => boolean()
        }

  @type runner :: (String.t(), map(), Path.t() -> {:ok, [test_result()]} | {:error, term()})

  @type watcher_reply :: {:ok, :started | :already_running} | {:error, term()}

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec run_tests(run_options()) :: :ok
  def run_tests(options \\ %{}) do
    GenServer.cast(__MODULE__, {:run_tests, options})
  end

  @spec run_app_tests(String.t(), map()) :: :ok
  def run_app_tests(app_name, options \\ %{}) do
    options = Map.put(options, :apps, [app_name])
    run_tests(options)
  end

  @spec stop_tests() :: :ok
  def stop_tests do
    GenServer.cast(__MODULE__, :stop_tests)
  end

  @spec get_test_status() :: %{status: atom(), progress: float(), current_app: String.t() | nil}
  def get_test_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @spec get_test_results() :: [test_result()]
  def get_test_results do
    case :ets.whereis(@results_table) do
      :undefined ->
        []

      _ref ->
        @results_table
        |> :ets.tab2list()
        |> Enum.map(fn {_key, result} -> result end)
        |> Enum.sort_by(& &1.timestamp, :desc)
    end
  end

  @spec get_app_results(String.t()) :: [test_result()]
  def get_app_results(app_name) do
    case :ets.whereis(@results_table) do
      :undefined ->
        []

      _ref ->
        @results_table
        |> :ets.match({{:"$1", :"$2"}, :"$3"})
        |> Enum.filter(fn [app, _test, _result] -> app == app_name end)
        |> Enum.map(fn [_app, _test, result] -> result end)
        |> Enum.sort_by(& &1.timestamp, :desc)
    end
  end

  @spec get_test_history(non_neg_integer()) :: [%{timestamp: DateTime.t(), summary: map()}]
  def get_test_history(limit \\ 20) do
    case :ets.whereis(@history_table) do
      :undefined ->
        []

      _ref ->
        @history_table
        |> :ets.tab2list()
        |> Enum.sort_by(fn {timestamp, _summary} -> timestamp end, :desc)
        |> Enum.take(limit)
        |> Enum.map(fn {timestamp, summary} ->
          %{timestamp: DateTime.from_unix!(timestamp), summary: summary}
        end)
    end
  end

  @spec get_test_stats() :: %{
          total: non_neg_integer(),
          passed: non_neg_integer(),
          failed: non_neg_integer(),
          skipped: non_neg_integer(),
          avg_duration: float()
        }
  def get_test_stats do
    results = get_test_results()

    total = length(results)
    passed = Enum.count(results, &(&1.status == :passed))
    failed = Enum.count(results, &(&1.status == :failed))
    skipped = Enum.count(results, &(&1.status == :skipped))

    avg_duration =
      if total > 0 do
        total_duration = Enum.sum(Enum.map(results, & &1.duration_ms))
        total_duration / total
      else
        0.0
      end

    %{
      total: total,
      passed: passed,
      failed: failed,
      skipped: skipped,
      avg_duration: avg_duration
    }
  end

  @doc """
  Lists the umbrella apps under the configured root that have a `test/` directory.
  """
  @spec list_apps() :: [String.t()]
  def list_apps, do: list_apps(configured_root([]))

  @doc """
  Lists the apps under `root/apps` that have a `test/` directory; `[]` when there is none.
  """
  @spec list_apps(Path.t()) :: [String.t()]
  def list_apps(root) do
    apps_dir = Path.join(root, "apps")

    case File.ls(apps_dir) do
      {:ok, entries} ->
        entries
        |> Enum.filter(&File.dir?(Path.join([apps_dir, &1, "test"])))
        |> Enum.sort()

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Starts the file watcher. Returns `{:ok, :already_running}` when one is running, and
  `{:error, reason}` when no watcher could be started; no fake watcher is ever installed.
  """
  @spec start_watcher(run_options()) :: watcher_reply()
  def start_watcher(options \\ %{}) do
    GenServer.call(__MODULE__, {:start_watcher, options}, 15_000)
  end

  @doc """
  Stops the file watcher, if one is running, and drops any queued file changes.
  """
  @spec stop_watcher() :: :ok
  def stop_watcher do
    GenServer.call(__MODULE__, :stop_watcher, 15_000)
  end

  @doc """
  Reports whether a file watcher is running and which root it watches.
  """
  @spec watcher_status() :: %{running: boolean(), root: Path.t() | nil}
  def watcher_status do
    GenServer.call(__MODULE__, :watcher_status, 15_000)
  end

  @doc """
  Maps a changed file to the umbrella app it belongs to.

  Only `.ex`/`.exs` files under `apps/<app>/lib` or `apps/<app>/test` count. `root` is
  compared both as given and resolved through `realpath/1`, so an FSEvents path under
  `/private/var` matches a root configured as `/var`.
  """
  @spec app_for_path(Path.t(), Path.t()) :: {:ok, String.t()} | :error
  def app_for_path(path, root) do
    with true <- Path.extname(path) in @source_extensions,
         {:ok, relative} <- relative_to_any(path, Enum.uniq([root, realpath(root)])),
         ["apps", app, subdir | _rest] when subdir in @watched_subdirs <- Path.split(relative) do
      {:ok, app}
    else
      _other -> :error
    end
  end

  @doc """
  Resolves every symbolic link in `path`, like realpath(3). A component that does not exist
  is kept as written.
  """
  @spec realpath(Path.t()) :: Path.t()
  def realpath(path), do: path |> Path.expand() |> Path.split() |> resolve_links("/", 0)

  # GenServer callbacks

  @impl true
  def init(opts) do
    # Why trap exits: on a supervisor shutdown terminate/2 must run, so in-flight test tasks
    # (supervised elsewhere, not linked) and the watcher are stopped with this process.
    Process.flag(:trap_exit, true)
    init_tables()

    state = %{
      opts: opts,
      status: :idle,
      progress: 0.0,
      current_app: nil,
      current_test: nil,
      total_apps: 0,
      completed_apps: 0,
      queue: [],
      running: %{},
      run_options: %{},
      run_root: nil,
      watcher_pid: nil,
      watcher_ref: nil,
      watch_root: nil,
      watch_options: %{},
      pending_apps: MapSet.new(),
      debounce_ref: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      progress: state.progress,
      current_app: state.current_app,
      current_test: state.current_test
    }

    {:reply, status, state}
  end

  def handle_call({:start_watcher, _options}, _from, %{watcher_pid: pid} = state) when is_pid(pid) do
    {:reply, {:ok, :already_running}, state}
  end

  def handle_call({:start_watcher, options}, _from, state) do
    case do_start_watcher(state) do
      {:ok, pid, root} ->
        new_state = %{
          state
          | watcher_pid: pid,
            watcher_ref: Process.monitor(pid),
            watch_root: root,
            watch_options: options
        }

        broadcast_watcher(true)
        {:reply, {:ok, :started}, new_state}

      {:error, reason} ->
        Logger.warning("[TestRunner] File watcher not started: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:stop_watcher, _from, state) do
    {:reply, :ok, stop_watcher_process(state)}
  end

  def handle_call(:watcher_status, _from, state) do
    {:reply, %{running: is_pid(state.watcher_pid), root: state.watch_root}, state}
  end

  @impl true
  def handle_cast({:run_tests, options}, %{status: :idle} = state) do
    root = configured_root(state.opts)

    apps =
      case Map.get(options, :apps) do
        nil -> list_apps(root)
        requested -> safe_app_names(requested)
      end

    {:noreply, start_run(apps, options, root, state)}
  end

  def handle_cast({:run_tests, _options}, state) do
    Logger.info("[TestRunner] Run request ignored: a run is already in progress")
    {:noreply, state}
  end

  def handle_cast(:stop_tests, state) do
    {:noreply, state |> terminate_running() |> drop_pending_changes() |> reset_run()}
  end

  @impl true
  def handle_info({ref, outcome}, %{running: running} = state) when is_reference(ref) and is_map_key(running, ref) do
    Process.demonitor(ref, [:flush])
    {%{app: app}, running} = Map.pop(running, ref)
    {:noreply, complete_app(app, outcome, %{state | running: running})}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{running: running} = state) when is_map_key(running, ref) do
    {%{app: app}, running} = Map.pop(running, ref)
    outcome = {:error, {:runner_crashed, reason}}
    {:noreply, complete_app(app, outcome, %{state | running: running})}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{watcher_ref: ref} = state) do
    Logger.warning("[TestRunner] File watcher stopped: #{inspect(reason)}")
    broadcast_watcher(false)
    {:noreply, clear_watcher(state)}
  end

  def handle_info({:file_event, pid, :stop}, %{watcher_pid: pid} = state) do
    {:noreply, stop_watcher_process(state)}
  end

  def handle_info({:file_event, pid, {path, _events}}, %{watcher_pid: pid} = state) do
    case app_for_path(to_string(path), state.watch_root) do
      {:ok, app} -> {:noreply, queue_change(app, state)}
      :error -> {:noreply, state}
    end
  end

  def handle_info(:watch_debounce, state) do
    {:noreply, dispatch_pending(%{state | debounce_ref: nil})}
  end

  # Why a catch-all: trap_exit delivers {:EXIT, ...} messages, and a stale file event or a
  # late task reply after stop_tests/0 must not crash the runner.
  def handle_info(msg, state) do
    Logger.debug(fn -> "[TestRunner] Ignoring message: #{inspect(msg)}" end)
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    state = terminate_running(state)

    # No broadcast here: during shutdown the PubSub may already be gone.
    if is_pid(state.watcher_pid), do: kill_watcher(state)
    :ok
  end

  # Private functions — runs

  defp start_run([], _options, _root, state) do
    Logger.info("[TestRunner] No apps to test")
    state
  end

  defp start_run(apps, options, root, state) do
    case setting(state.opts, :runner, :default) do
      :disabled ->
        Logger.warning("[TestRunner] Run refused: the runner is disabled in this environment")
        state

      _runner ->
        Logger.info("[TestRunner] Starting test execution for #{length(apps)} apps")
        # Why only these apps: a watcher run covers the changed apps only, and wiping every
        # row would make the dashboard describe one app as the whole suite.
        Enum.each(apps, &:ets.match_delete(@results_table, {{&1, :_}, :_}))
        broadcast_status(:running, 0.0, nil, nil)

        fill_slots(%{
          state
          | status: :running,
            progress: 0.0,
            total_apps: length(apps),
            completed_apps: 0,
            queue: apps,
            running: %{},
            run_options: options,
            run_root: root
        })
    end
  end

  defp fill_slots(%{queue: [app | rest]} = state) do
    if map_size(state.running) < slot_limit(state) do
      fill_slots(%{state | queue: rest, running: spawn_app_run(app, state)})
    else
      state
    end
  end

  defp fill_slots(state), do: state

  defp slot_limit(state) do
    if Map.get(state.run_options, :parallel, true) do
      max(setting(state.opts, :max_concurrency, @default_max_concurrency), 1)
    else
      1
    end
  end

  defp spawn_app_run(app, state) do
    runner = resolve_runner(setting(state.opts, :runner, :default), state.opts)
    options = state.run_options
    root = state.run_root

    task =
      Task.Supervisor.async_nolink(task_supervisor(state), fn -> runner.(app, options, root) end)

    Map.put(state.running, task.ref, %{app: app, pid: task.pid})
  end

  defp complete_app(app, outcome, state) do
    results = outcome_results(app, outcome)
    store_test_results(app, results)
    broadcast_test_results(app, results)

    completed = state.completed_apps + 1
    progress = if state.total_apps > 0, do: completed / state.total_apps * 100.0, else: 100.0
    state = %{state | completed_apps: completed, progress: progress}

    if state.queue == [] and map_size(state.running) == 0 do
      finish_run(state)
    else
      broadcast_status(:running, progress, nil, nil)
      fill_slots(state)
    end
  end

  defp finish_run(state) do
    Logger.info("[TestRunner] All tests completed")
    store_test_history()
    broadcast_status(:completed, 100.0, nil, nil)

    state = %{state | status: :idle, progress: 100.0, current_app: nil}

    # Changes seen during the run get one follow-up run of their apps.
    if MapSet.size(state.pending_apps) > 0, do: arm_debounce(state), else: state
  end

  defp outcome_results(_app, {:ok, results}) when is_list(results), do: results

  defp outcome_results(app, {:error, reason}) do
    Logger.error("[TestRunner] Tests failed for #{app}: #{inspect(reason)}")
    [failure_result(app, "test_execution", inspect(reason))]
  end

  defp outcome_results(app, other) do
    [failure_result(app, "test_execution", "unexpected runner result: #{inspect(other)}")]
  end

  defp failure_result(app, test_name, reason) do
    %{
      app: app,
      test_file: "unknown",
      test_name: test_name,
      status: :failed,
      duration_ms: 0,
      failure_reason: reason,
      timestamp: DateTime.utc_now()
    }
  end

  defp terminate_running(state) do
    supervisor = task_supervisor(state)

    Enum.each(state.running, fn {ref, %{pid: pid}} ->
      Process.demonitor(ref, [:flush])
      # Killing the task makes GateCommand's watcher kill the task's `mix test` process tree.
      _ = Task.Supervisor.terminate_child(supervisor, pid)
    end)

    %{state | running: %{}, queue: []}
  end

  defp reset_run(state), do: %{state | status: :idle, progress: 0.0, current_app: nil}

  defp resolve_runner(:default, opts) do
    timeout_ms = setting(opts, :run_timeout_ms, @default_run_timeout_ms)
    command = setting(opts, :mix_command, @default_mix_command)
    fn app, options, root -> run_mix_test(app, options, root, timeout_ms, command) end
  end

  defp resolve_runner(runner, _opts) when is_function(runner, 3), do: runner

  @doc false
  @spec run_mix_test(String.t(), map(), Path.t(), pos_integer(), String.t()) ::
          {:ok, [test_result()]} | {:error, term()}
  def run_mix_test(app, options, root, timeout_ms, command \\ @default_mix_command) do
    case GateCommand.run([command | mix_test_args(options)],
           cd: Path.join([root, "apps", app]),
           timeout_ms: timeout_ms
         ) do
      {:ok, output, exit_code} -> {:ok, results_from_output(app, output, exit_code)}
      {:timeout, _output} -> {:error, {:timeout, timeout_ms}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc false
  # Why a suite row for a passing run: ExUnit's CLI formatter prints neither " PASSED" nor
  # " FAILED", so a passing app parsed to [] and was stored as nothing, the same as an app
  # that ran nothing. Exit status 0 is the verdict; the row records it.
  @spec results_from_output(String.t(), String.t(), non_neg_integer()) :: [test_result()]
  def results_from_output(app, output, 0) do
    case parse_test_output(app, output) do
      [] ->
        [
          %{
            app: app,
            test_file: "unknown",
            test_name: "test_suite",
            status: :passed,
            duration_ms: 0,
            failure_reason: nil,
            timestamp: DateTime.utc_now()
          }
        ]

      results ->
        results
    end
  end

  # Why always exactly one failed row: a non-zero exit is the verdict, whatever the output
  # says. A compile error, a missing dependency or a crash before ExUnit loads prints no test
  # line at all, and such an app must not be stored as nothing, like an app that ran nothing.
  def results_from_output(app, output, exit_code) do
    reason = "mix test exited with status #{exit_code}: " <> String.slice(output, 0, 500)
    [failure_result(app, "test_suite", reason)]
  end

  @doc false
  @spec mix_test_args(map()) :: [String.t()]
  def mix_test_args(options) do
    ["test"] ++
      if(Map.get(options, :coverage, false), do: ["--cover"], else: []) ++
      if(pattern = Map.get(options, :pattern), do: ["--only", pattern], else: []) ++
      if Map.get(options, :verbose, false), do: ["--trace"], else: []
  end

  # Private functions — watcher

  defp do_start_watcher(state) do
    root = configured_root(state.opts)
    real_root = realpath(root)
    dirs = watch_dirs(real_root)

    case {setting(state.opts, :watcher_starter, :default), dirs} do
      {:disabled, _dirs} ->
        {:error, :watcher_disabled}

      {_starter, []} ->
        {:error, {:no_watch_dirs, real_root}}

      {starter, dirs} ->
        case resolve_watcher_starter(starter).(dirs) do
          {:ok, pid} when is_pid(pid) -> {:ok, pid, real_root}
          :ignore -> {:error, {:watcher_unavailable, :ignore}}
          {:error, reason} -> {:error, {:watcher_unavailable, reason}}
          other -> {:error, {:watcher_unavailable, other}}
        end
    end
  end

  defp watch_dirs(root) do
    for app <- list_apps(root),
        subdir <- @watched_subdirs,
        dir = Path.join([root, "apps", app, subdir]),
        File.dir?(dir),
        do: dir
  end

  defp resolve_watcher_starter(:default), do: &start_file_system/1
  defp resolve_watcher_starter(starter) when is_function(starter, 1), do: starter

  @doc false
  @spec start_file_system([Path.t()]) :: {:ok, pid()} | {:error, term()} | :ignore
  def start_file_system(dirs) do
    case FileSystem.start_link(dirs: dirs) do
      {:ok, pid} ->
        # Why unlink: the caller monitors the worker, so a backend crash clears the watcher
        # instead of killing the runner and all its state.
        Process.unlink(pid)
        :ok = FileSystem.subscribe(pid)
        {:ok, pid}

      other ->
        other
    end
  end

  defp queue_change(app, state) do
    arm_debounce(%{state | pending_apps: MapSet.put(state.pending_apps, app)})
  end

  defp arm_debounce(%{debounce_ref: ref} = state) when is_reference(ref), do: state

  defp arm_debounce(state) do
    cooldown = setting(state.opts, :watch_cooldown_ms, @default_watch_cooldown_ms)
    %{state | debounce_ref: Process.send_after(self(), :watch_debounce, cooldown)}
  end

  # Runs the queued apps once the runner is idle. While a run is in flight the apps stay
  # queued; finish_run/1 re-arms the debounce for them.
  defp dispatch_pending(%{status: :idle} = state) do
    case MapSet.to_list(state.pending_apps) do
      [] ->
        state

      apps ->
        Logger.info("[TestRunner] File change detected, re-running tests for #{inspect(apps)}")
        state = %{state | pending_apps: MapSet.new()}
        start_run(Enum.sort(apps), state.watch_options, configured_root(state.opts), state)
    end
  end

  defp dispatch_pending(state), do: state

  defp stop_watcher_process(%{watcher_pid: nil} = state), do: clear_watcher(state)

  defp stop_watcher_process(state) do
    kill_watcher(state)
    broadcast_watcher(false)
    clear_watcher(state)
  end

  # Why :kill: the worker is not linked and a FileSystem worker may trap exits, so a
  # softer signal could leave it running. Its backend port closes with it.
  defp kill_watcher(state) do
    Process.demonitor(state.watcher_ref, [:flush])
    Process.unlink(state.watcher_pid)
    # ZERO:PROCESS_EXIT_OK - an unlinked, monitored worker this process started and owns;
    # GenServer.stop/1 would block on a busy or non-GenServer (injected) watcher.
    Process.exit(state.watcher_pid, :kill)
  end

  # Why: an app name becomes the `cd:` of a `mix test` child (root/apps/<app>), so a name
  # such as "../../x" would run mix in an arbitrary directory. OTP app names are
  # lowercase letters, digits and underscores; anything else is dropped.
  defp safe_app_names(apps) do
    {safe, rejected} = Enum.split_with(apps, &(is_binary(&1) and &1 =~ ~r/\A[a-z][a-z0-9_]*\z/))

    if rejected != [] do
      Logger.warning("[TestRunner] Ignoring invalid app names: #{inspect(rejected)}")
    end

    safe
  end

  # Why: changes queued before a stop must not start a run once the debounce fires; that
  # would read as the stop being ignored. The watcher itself keeps running.
  defp drop_pending_changes(state) do
    cancel_debounce(state.debounce_ref)
    %{state | pending_apps: MapSet.new(), debounce_ref: nil}
  end

  # Cancels the debounce timer and drops a tick that already fired, so a stale tick cannot
  # end a later, freshly armed cooldown early.
  defp cancel_debounce(nil), do: :ok

  defp cancel_debounce(ref) do
    Process.cancel_timer(ref)

    receive do
      :watch_debounce -> :ok
    after
      0 -> :ok
    end
  end

  defp clear_watcher(state) do
    cancel_debounce(state.debounce_ref)

    %{
      state
      | watcher_pid: nil,
        watcher_ref: nil,
        watch_root: nil,
        pending_apps: MapSet.new(),
        debounce_ref: nil
    }
  end

  # Private functions — configuration and paths

  defp setting(opts, key, default) do
    case Keyword.fetch(opts, key) do
      {:ok, value} ->
        value

      :error ->
        :prismatic_web |> Application.get_env(__MODULE__, []) |> Keyword.get(key, default)
    end
  end

  defp configured_root(opts) do
    case setting(opts, :root, nil) do
      nil -> PathGuard.project_root()
      root -> Path.expand(root)
    end
  end

  defp task_supervisor(state), do: setting(state.opts, :task_supervisor, @default_task_supervisor)

  defp relative_to_any(path, roots) do
    Enum.find_value(roots, :error, fn root ->
      if String.starts_with?(path, root <> "/"), do: {:ok, Path.relative_to(path, root)}
    end)
  end

  @max_link_depth 32

  defp resolve_links([], acc, _depth), do: acc

  defp resolve_links([component | rest], acc, depth) do
    candidate = Path.join(acc, component)

    case :file.read_link(String.to_charlist(candidate)) do
      {:ok, target} when depth < @max_link_depth ->
        resolved = target |> to_string() |> Path.expand(acc)
        resolve_links(rest, realpath_at(resolved, depth + 1), depth + 1)

      _not_a_link ->
        resolve_links(rest, candidate, depth)
    end
  end

  defp realpath_at(path, depth), do: path |> Path.split() |> resolve_links("/", depth)

  # Private functions — results and broadcasting

  defp init_tables do
    for table <- [@tests_table, @results_table, @history_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:named_table, :public, :bag, {:read_concurrency, true}])

        _ref ->
          table
      end
    end
  end

  defp parse_test_output(app, output) do
    lines = String.split(output, "\n")

    # Simple parsing - look for test results
    lines
    |> Enum.reduce([], fn line, acc ->
      cond do
        String.contains?(line, "test ") and String.contains?(line, " PASSED") ->
          [parse_passed_test(app, line) | acc]

        String.contains?(line, "test ") and String.contains?(line, " FAILED") ->
          [parse_failed_test(app, line) | acc]

        String.contains?(line, " tests, ") ->
          # Summary line - extract overall stats
          acc

        true ->
          acc
      end
    end)
    |> Enum.reverse()
  end

  defp parse_passed_test(app, line) do
    %{
      app: app,
      test_file: extract_test_file(line),
      test_name: extract_test_name(line),
      status: :passed,
      duration_ms: extract_duration(line),
      failure_reason: nil,
      timestamp: DateTime.utc_now()
    }
  end

  defp parse_failed_test(app, line) do
    %{
      app: app,
      test_file: extract_test_file(line),
      test_name: extract_test_name(line),
      status: :failed,
      duration_ms: extract_duration(line),
      failure_reason: extract_failure_reason(line),
      timestamp: DateTime.utc_now()
    }
  end

  defp extract_test_file(line) do
    case Regex.run(~r{test/.*\.exs}, line) do
      [file] -> file
      nil -> "unknown"
    end
  end

  defp extract_test_name(line) do
    case Regex.run(~r/test (.+) \(/, line) do
      [_, name] -> name
      nil -> "unknown"
    end
  end

  defp extract_duration(line) do
    case Regex.run(~r/\((\d+\.?\d*)ms\)/, line) do
      [_, duration] ->
        case Float.parse(duration) do
          {ms, _} -> round(ms)
          :error -> 0
        end

      nil ->
        0
    end
  end

  defp extract_failure_reason(line) do
    # Simple extraction - could be enhanced
    String.slice(line, 0, 200)
  end

  defp store_test_results(app, results) do
    Enum.each(results, fn result ->
      key = {app, "#{result.test_file}:#{result.test_name}"}
      :ets.insert(@results_table, {key, result})
    end)
  end

  defp store_test_history do
    stats = get_test_stats()
    timestamp = System.os_time(:second)
    :ets.insert(@history_table, {timestamp, stats})

    # Keep only last 100 entries
    if :ets.info(@history_table, :size) > 100 do
      oldest_entries =
        @history_table
        |> :ets.tab2list()
        |> Enum.sort_by(fn {ts, _} -> ts end)
        |> Enum.take(50)

      Enum.each(oldest_entries, fn {ts, _} ->
        :ets.delete(@history_table, ts)
      end)
    end
  end

  defp broadcast_status(status, progress, current_app, current_test) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "test_runner_status", {
      :test_runner_status,
      %{status: status, progress: progress, current_app: current_app, current_test: current_test}
    })
  end

  defp broadcast_watcher(running) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "test_runner_status",
      {:test_runner_watcher, %{running: running}}
    )
  end

  defp broadcast_test_results(app, results) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "test_runner_results", {
      :test_results,
      %{app: app, results: results, timestamp: DateTime.utc_now()}
    })
  end
end
