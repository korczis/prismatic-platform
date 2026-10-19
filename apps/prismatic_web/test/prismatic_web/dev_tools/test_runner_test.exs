defmodule PrismaticWeb.DevTools.TestRunnerTest do
  @moduledoc """
  Tests for `PrismaticWeb.DevTools.TestRunner`, including the #2087 regressions:

    * the watcher was a dummy that sent `{:file_changed, "dummy"}` every 5 s and re-ran
      `mix test` for every app;
    * `stop_watcher/0` sent `Process.exit(pid, :normal)` to a non-trapping process, so the
      watcher survived and each restart stacked another one;
    * every trigger spawned one unbounded `mix test` per app, and a watcher-triggered run
      never set `total_apps`, so the first completion flipped the runner back to `:idle`
      while the other runs went on and the next trigger overlapped them.

  `TestRunner` is a singleton child of `PrismaticWeb.Supervisor` in the test env, so these
  tests restart that child (`Supervisor.terminate_child/2` + `restart_child/2`, as in
  `test_runner_tool_test.exs`) instead of starting a second instance. `config/test.exs`
  disables the real runner and watcher; tests inject fakes through the same application
  env and restore it afterwards. Nothing here spawns `mix`.

  async: false - the runner is a global name with global ETS tables and application env.
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.TestRunner

  @moduletag timeout: 60_000

  @tests_table :dev_tools_tests
  @results_table :dev_tools_test_results
  @history_table :dev_tools_test_history

  setup do
    saved_env = Application.get_env(:prismatic_web, TestRunner, [])

    on_exit(fn ->
      Application.put_env(:prismatic_web, TestRunner, saved_env)
      # Leave a fresh singleton for the next module: terminate/2 stops runs and watchers.
      restart_runner!()
    end)

    %{test_runner: restart_runner!(), saved_env: saved_env}
  end

  # ---------------------------------------------------------------------------
  # Read API
  # ---------------------------------------------------------------------------

  describe "GenServer lifecycle" do
    test "starts and initializes its tables", %{test_runner: pid} do
      assert Process.alive?(pid)
      assert :ets.whereis(@tests_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
      assert :ets.whereis(@history_table) != :undefined
    end

    test "starts idle" do
      status = TestRunner.get_test_status()

      assert status.status == :idle
      assert status.progress == 0.0
      assert status.current_app == nil
      assert status.current_test == nil
    end
  end

  describe "get_test_results/0 and get_app_results/1" do
    test "are empty initially" do
      assert TestRunner.get_test_results() == []
      assert TestRunner.get_app_results("nonexistent_app") == []
    end

    test "return stored results, newest first, filtered by app" do
      now = DateTime.utc_now()
      insert_result("app1", "old", :passed, 100, DateTime.add(now, -3600))
      insert_result("app2", "new", :failed, 200, DateTime.add(now, 3600))
      insert_result("app1", "mid", :passed, 150, now)

      timestamps = Enum.map(TestRunner.get_test_results(), & &1.timestamp)
      assert length(timestamps) == 3
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})

      assert Enum.map(TestRunner.get_app_results("app1"), & &1.test_name) == ["mid", "old"]
      assert Enum.map(TestRunner.get_app_results("app2"), & &1.test_name) == ["new"]
    end
  end

  describe "get_test_stats/0" do
    test "is all zero without results" do
      assert TestRunner.get_test_stats() == %{
               total: 0,
               passed: 0,
               failed: 0,
               skipped: 0,
               avg_duration: 0.0
             }
    end

    test "counts statuses and averages durations" do
      insert_result("app1", "t1", :passed, 100)
      insert_result("app1", "t2", :failed, 200)
      insert_result("app1", "t3", :passed, 300)
      insert_result("app1", "t4", :skipped, 0)

      stats = TestRunner.get_test_stats()

      assert stats.total == 4
      assert stats.passed == 2
      assert stats.failed == 1
      assert stats.skipped == 1
      assert stats.avg_duration == 150.0
    end
  end

  describe "get_test_history/1" do
    test "returns entries newest first and honours the limit" do
      now = System.os_time(:second)

      for i <- 1..30 do
        :ets.insert(@history_table, {now - i * 100, %{total: i}})
      end

      history = TestRunner.get_test_history()
      assert length(history) == 20
      assert %DateTime{} = hd(history).timestamp
      assert hd(history).summary == %{total: 1}

      assert length(TestRunner.get_test_history(5)) == 5
      assert length(TestRunner.get_test_history(50)) == 30
    end
  end

  describe "list_apps/1" do
    test "lists apps that have a test directory, sorted, and [] for a missing root" do
      root = fixture_root(["zeta", "alpha"])
      File.mkdir_p!(Path.join([root, "apps", "no_tests", "lib"]))

      assert TestRunner.list_apps(root) == ["alpha", "zeta"]
      assert TestRunner.list_apps(Path.join(root, "missing")) == []
    end
  end

  # ---------------------------------------------------------------------------
  # Runs are bounded (#2087)
  # ---------------------------------------------------------------------------

  describe "run_tests/1" do
    test "is refused while the runner is disabled (the test default)" do
      assert :ok = TestRunner.run_tests(%{apps: ["foo"]})

      assert TestRunner.get_test_status().status == :idle
      assert :sys.get_state(TestRunner).running == %{}
    end

    # Regression (#2087 review): an app name is the `cd:` of the `mix test` child.
    test "drops app names that are not OTP app names, such as a path" do
      configure(runner: blocking_runner())

      TestRunner.run_tests(%{apps: ["../../outside", "ok_app"]})

      assert [{"ok_app", task}] = receive_runs(1)
      refute_receive {:ran, _app, _task}, 200
      assert :sys.get_state(TestRunner).total_apps == 1

      send(task, {:release, "ok_app"})
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
    end

    # Regression (#2087 review): every run wiped all stored results, so a watcher run of one
    # changed app made the dashboard describe that app as the whole suite.
    test "a run replaces only the results of the apps it ran" do
      configure(runner: fn app, _options, _root -> {:ok, TestRunner.results_from_output(app, "", 0)} end)

      TestRunner.run_tests(%{apps: ["alpha"]})
      assert eventually(fn -> TestRunner.get_app_results("alpha") != [] end)
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)

      TestRunner.run_tests(%{apps: ["beta"]})
      assert eventually(fn -> TestRunner.get_app_results("beta") != [] end)
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)

      assert TestRunner.get_app_results("alpha") != []
    end

    test "keeps at most :max_concurrency app runs in flight" do
      configure(runner: blocking_runner(), max_concurrency: 2)
      apps = for i <- 1..8, do: "app#{i}"

      TestRunner.run_tests(%{apps: apps})

      first = receive_runs(2)
      refute_receive {:ran, _app, _task}, 200
      assert :sys.get_state(TestRunner).total_apps == 8

      # Each release frees one slot for exactly one queued app.
      remaining =
        Enum.reduce(1..6, first, fn _round, [{app, task} | in_flight] ->
          send(task, {:release, app})
          in_flight ++ receive_runs(1)
        end)

      Enum.each(remaining, fn {app, task} -> send(task, {:release, app}) end)

      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      assert TestRunner.get_test_stats().total == 8
    end

    test "parallel: false runs one app at a time" do
      configure(runner: blocking_runner(), max_concurrency: 4)

      TestRunner.run_tests(%{apps: ["a", "b"], parallel: false})

      [{"a", task}] = receive_runs(1)
      refute_receive {:ran, _app, _task}, 200
      send(task, {:release, "a"})
      assert [{"b", _task}] = receive_runs(1)
    end

    test "a second request while a run is in flight is ignored" do
      configure(runner: blocking_runner())

      TestRunner.run_tests(%{apps: ["first"]})
      [{"first", task}] = receive_runs(1)

      TestRunner.run_tests(%{apps: ["second"]})
      refute_receive {:ran, "second", _task}, 200
      assert :sys.get_state(TestRunner).total_apps == 1

      send(task, {:release, "first"})
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
    end

    test "a crashing runner is recorded as a failure and the run still completes" do
      configure(runner: fn _app, _options, _root -> raise ArgumentError, "runner boom" end)

      TestRunner.run_tests(%{apps: ["crashy"]})

      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      assert [%{app: "crashy", status: :failed} = result] = TestRunner.get_app_results("crashy")
      assert result.failure_reason =~ "runner_crashed"
    end
  end

  describe "stop_tests/0" do
    test "terminates the in-flight runs" do
      configure(runner: blocking_runner())

      TestRunner.run_tests(%{apps: ["slow"]})
      [{"slow", task}] = receive_runs(1)
      ref = Process.monitor(task)

      assert :ok = TestRunner.stop_tests()

      assert_receive {:DOWN, ^ref, :process, ^task, _reason}, 5_000
      assert TestRunner.get_test_status().status == :idle
      assert :sys.get_state(TestRunner).running == %{}
    end

    test "kills the OS process tree of an in-flight command" do
      marker = "29.#{System.unique_integer([:positive])}3"
      test_pid = self()

      # The default runner goes through GateCommand the same way.
      runner = fn app, _options, _root ->
        send(test_pid, {:ran, app, self()})
        Prismatic.Autoevolve.GateCommand.run(["sh", "-c", "sleep #{marker}; :"])
        {:ok, []}
      end

      configure(runner: runner)
      TestRunner.run_tests(%{apps: ["os_bound"]})
      [{"os_bound", _task}] = receive_runs(1)

      # Positive control: the grandchild really runs before the stop.
      assert eventually(fn -> sleep_running?(marker) end)

      TestRunner.stop_tests()

      assert eventually(fn -> not sleep_running?(marker) end),
             "`sleep #{marker}` outlived stop_tests/0"
    end
  end

  # ---------------------------------------------------------------------------
  # Watcher (#2087)
  # ---------------------------------------------------------------------------

  describe "start_watcher/1 and stop_watcher/0" do
    test "the watcher is the started worker, not a timer loop" do
      root = fixture_root(["foo"])
      configure(root: root, watcher_starter: fake_watcher_starter())

      assert {:ok, :started} = TestRunner.start_watcher()
      assert_receive {:watching, dirs, watcher}

      # Structural: the only watcher is the worker the starter returned, watching real dirs.
      assert :sys.get_state(TestRunner).watcher_pid == watcher
      assert Enum.sort(dirs) == Enum.sort(watch_dirs(root, ["foo"]))
      assert TestRunner.watcher_status().running
    end

    test "stop_watcher/0 really stops the watcher process" do
      configure(root: fixture_root(["foo"]), watcher_starter: fake_watcher_starter())

      {:ok, :started} = TestRunner.start_watcher()
      assert_receive {:watching, _dirs, watcher}
      ref = Process.monitor(watcher)

      assert :ok = TestRunner.stop_watcher()

      assert_receive {:DOWN, ^ref, :process, ^watcher, _reason}, 1_000
      refute TestRunner.watcher_status().running
    end

    test "a second start_watcher/1 starts no second watcher" do
      configure(root: fixture_root(["foo"]), watcher_starter: fake_watcher_starter())

      assert {:ok, :started} = TestRunner.start_watcher()
      assert {:ok, :already_running} = TestRunner.start_watcher()

      assert_received {:watching, _dirs, _watcher}
      refute_received {:watching, _dirs, _watcher}
    end

    test "fails instead of faking a watcher" do
      configure(root: fixture_root(["foo"]))
      assert {:error, :watcher_disabled} = TestRunner.start_watcher()

      configure(root: fixture_root(["foo"]), watcher_starter: fn _dirs -> :ignore end)
      assert {:error, {:watcher_unavailable, :ignore}} = TestRunner.start_watcher()

      empty = Path.join(System.tmp_dir!(), "test-runner-empty-#{System.unique_integer()}")
      File.mkdir_p!(empty)
      on_exit(fn -> File.rm_rf!(empty) end)
      configure(root: empty, watcher_starter: fake_watcher_starter())
      assert {:error, {:no_watch_dirs, _root}} = TestRunner.start_watcher()

      refute TestRunner.watcher_status().running
    end

    test "a watcher that dies is cleared and reported" do
      configure(root: fixture_root(["foo"]), watcher_starter: fake_watcher_starter())
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_runner_status")

      {:ok, :started} = TestRunner.start_watcher()
      assert_receive {:watching, _dirs, watcher}
      assert_receive {:test_runner_watcher, %{running: true}}

      Process.exit(watcher, :kill)

      assert_receive {:test_runner_watcher, %{running: false}}, 1_000
      refute TestRunner.watcher_status().running
      assert Process.alive?(Process.whereis(TestRunner))
    end
  end

  describe "file events" do
    test "a source change runs only its app, once per cooldown" do
      root = fixture_root(["foo", "bar"])
      watcher = start_fake_watcher!(root, runner: blocking_runner(), watch_cooldown_ms: 50)
      real_root = TestRunner.realpath(root)

      file_event(watcher, Path.join(real_root, "apps/foo/lib/foo.ex"))
      file_event(watcher, Path.join(real_root, "apps/foo/test/foo_test.exs"))
      # Ignored: not a source file, and not under lib/ or test/.
      file_event(watcher, Path.join(real_root, "apps/bar/lib/notes.md"))
      file_event(watcher, Path.join(real_root, "apps/bar/priv/data.ex"))

      assert [{"foo", task}] = receive_runs(1)
      refute_receive {:ran, _app, _task}, 200

      send(task, {:release, "foo"})
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      refute_receive {:ran, _app, _task}, 200
    end

    test "a change during a run starts no second batch; it runs after the first drains" do
      root = fixture_root(["foo", "bar"])
      watcher = start_fake_watcher!(root, runner: blocking_runner(), watch_cooldown_ms: 50)
      real_root = TestRunner.realpath(root)

      file_event(watcher, Path.join(real_root, "apps/foo/lib/foo.ex"))
      [{"foo", foo_task}] = receive_runs(1)

      # Before #2087 a watcher-triggered run left total_apps at 0, so the first completion
      # flipped the runner to :idle while other runs were still going.
      state = :sys.get_state(TestRunner)
      assert state.status == :running
      assert state.total_apps == 1

      file_event(watcher, Path.join(real_root, "apps/bar/lib/bar.ex"))
      refute_receive {:ran, "bar", _task}, 300
      assert TestRunner.get_test_status().status == :running

      send(foo_task, {:release, "foo"})
      assert [{"bar", bar_task}] = receive_runs(1)
      assert :sys.get_state(TestRunner).total_apps == 1

      send(bar_task, {:release, "bar"})
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
    end

    test "stop_tests drops changes still waiting for their cooldown" do
      root = fixture_root(["foo"])
      watcher = start_fake_watcher!(root, runner: blocking_runner(), watch_cooldown_ms: 200)

      file_event(watcher, Path.join(TestRunner.realpath(root), "apps/foo/lib/foo.ex"))
      assert eventually(fn -> MapSet.size(:sys.get_state(TestRunner).pending_apps) == 1 end)

      assert :ok = TestRunner.stop_tests()

      refute_receive {:ran, "foo", _task}, 500
      assert :sys.get_state(TestRunner).pending_apps == MapSet.new()
    end

    test "events from a stale watcher are ignored" do
      root = fixture_root(["foo"])
      _watcher = start_fake_watcher!(root, runner: blocking_runner(), watch_cooldown_ms: 50)
      stale = spawn(fn -> :ok end)

      file_event(stale, Path.join(TestRunner.realpath(root), "apps/foo/lib/foo.ex"))

      refute_receive {:ran, _app, _task}, 300
    end
  end

  # Regression (#2087 review): a passing `mix test` parsed to [] because ExUnit prints no
  # " PASSED" lines, so a passing app was stored as nothing, like an app that ran nothing.
  describe "results_from_output/3" do
    test "a passing run without per-test lines records one passed suite row" do
      output = Enum.join(["Running ExUnit with seed: 1", "....", "4 tests, 0 failures"], "\n")

      assert [%{app: "foo", test_name: "test_suite", status: :passed, failure_reason: nil}] =
               TestRunner.results_from_output("foo", output, 0)
    end

    test "a failing run records one failed suite row" do
      assert [%{app: "foo", status: :failed}] =
               TestRunner.results_from_output("foo", "1 test, 1 failure\n", 2)
    end

    # Regression (#2087 review): a non-zero exit must be a failure even when no test line was
    # printed, or a suite that never ran would read as an app with nothing to report.
    test "a non-zero exit without any test line records one failed suite row" do
      output = "** (Mix) Could not compile dependency :foo_dep\n"

      assert [%{app: "foo", test_name: "test_suite", status: :failed, failure_reason: reason}] =
               TestRunner.results_from_output("foo", output, 1)

      assert reason =~ "status 1"
      assert reason =~ "Could not compile dependency :foo_dep"

      assert [%{status: :failed, failure_reason: "mix test exited with status 137: "}] =
               TestRunner.results_from_output("foo", "", 137)
    end
  end

  describe "app_for_path/2 and realpath/1" do
    test "maps lib/ and test/ source files to their app, through a symlinked root" do
      root = fixture_root(["foo"])
      link = root <> "-link"
      File.ln_s!(root, link)
      on_exit(fn -> File.rm(link) end)

      real = TestRunner.realpath(root)

      assert TestRunner.realpath(link) == real
      assert TestRunner.app_for_path(Path.join(real, "apps/foo/lib/a.ex"), link) == {:ok, "foo"}

      assert TestRunner.app_for_path(Path.join(link, "apps/foo/test/a_test.exs"), link) ==
               {:ok, "foo"}

      assert TestRunner.app_for_path(Path.join(real, "apps/foo/lib/a.md"), link) == :error
      assert TestRunner.app_for_path(Path.join(real, "apps/foo/priv/a.ex"), link) == :error
      assert TestRunner.app_for_path("/elsewhere/apps/foo/lib/a.ex", link) == :error
    end
  end

  # ---------------------------------------------------------------------------
  # Production paths (#2087 review): the default runner and the real FileSystem watcher
  # ---------------------------------------------------------------------------

  describe "mix_test_args/1" do
    test "builds the exact argv for every option combination" do
      cases = [
        {%{}, ["test"]},
        {%{coverage: true}, ["test", "--cover"]},
        {%{pattern: "integration"}, ["test", "--only", "integration"]},
        {%{verbose: true}, ["test", "--trace"]},
        {%{coverage: true, pattern: "slow", verbose: true}, ["test", "--cover", "--only", "slow", "--trace"]},
        # Falsy values and unrelated keys add nothing.
        {%{coverage: false, pattern: nil, verbose: false, apps: ["x"], parallel: false}, ["test"]}
      ]

      for {options, argv} <- cases do
        assert TestRunner.mix_test_args(options) == argv, "options: #{inspect(options)}"
      end
    end
  end

  describe "run_mix_test/5 (the default runner's command)" do
    setup do
      root = fixture_root(["foo"])
      %{root: root, record: Path.join(root, "record.txt")}
    end

    test "runs in root/apps/<app> with the built argv and maps exit 0 to a passed row",
         %{root: root, record: record} do
      stub = stub_command(root, ~s(pwd > "#{record}"\nprintf '%s\\n' "$@" >> "#{record}"))

      options = %{coverage: true, pattern: "slow"}

      assert {:ok, [%{app: "foo", test_name: "test_suite", status: :passed}]} =
               TestRunner.run_mix_test("foo", options, root, 10_000, stub)

      [cwd | argv] = record |> File.read!() |> String.split("\n", trim: true)
      assert TestRunner.realpath(cwd) == TestRunner.realpath(Path.join([root, "apps", "foo"]))
      assert argv == ["test", "--cover", "--only", "slow"]
    end

    test "a non-zero exit is a failed row carrying the output", %{root: root} do
      stub = stub_command(root, "echo 'boom: 1 failure'\nexit 2")

      assert {:ok, [%{status: :failed, failure_reason: reason}]} =
               TestRunner.run_mix_test("foo", %{}, root, 10_000, stub)

      assert reason =~ "boom: 1 failure"
    end

    test "a GateCommand timeout maps to {:error, {:timeout, ms}} and kills the command",
         %{root: root} do
      marker = "27.#{System.unique_integer([:positive])}1"
      stub = stub_command(root, "sleep #{marker}")

      assert {:error, {:timeout, 300}} = TestRunner.run_mix_test("foo", %{}, root, 300, stub)
      assert eventually(fn -> not sleep_running?(marker) end)
    end

    test "an app directory that does not exist fails the run instead of falling back to root",
         %{root: root} do
      stub = stub_command(root, "exit 0")

      assert {:ok, [%{status: :failed}]} =
               TestRunner.run_mix_test("ghost", %{}, root, 1_000, stub)
    end

    test "a GateCommand error maps to {:error, reason}", %{root: root} do
      missing = Path.join(root, "no-such-mix")

      assert {:error, {:executable_not_found, ^missing}} =
               TestRunner.run_mix_test("foo", %{}, root, 1_000, missing)
    end
  end

  describe "the default runner, through the server" do
    test "uses :mix_command, runs in the app directory and records the outcome" do
      root = fixture_root(["foo"])
      record = Path.join(root, "record.txt")
      stub = stub_command(root, ~s(pwd > "#{record}"\nexit 0))
      configure(runner: :default, mix_command: stub, root: root)

      TestRunner.run_tests(%{apps: ["foo"]})

      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      assert [%{status: :passed}] = TestRunner.get_app_results("foo")

      assert TestRunner.realpath(String.trim(File.read!(record))) ==
               TestRunner.realpath(Path.join([root, "apps", "foo"]))
    end

    test "a timed-out command is recorded as a failed app and the run completes" do
      root = fixture_root(["foo"])
      stub = stub_command(root, "sleep 28.#{System.unique_integer([:positive])}2")
      configure(runner: :default, mix_command: stub, root: root, run_timeout_ms: 300)

      TestRunner.run_tests(%{apps: ["foo"]})

      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      assert [%{status: :failed, failure_reason: reason}] = TestRunner.get_app_results("foo")
      assert reason =~ "timeout"
    end

    test "an unstartable command is recorded as a failed app" do
      root = fixture_root(["foo"])
      configure(runner: :default, mix_command: Path.join(root, "nope"), root: root)

      TestRunner.run_tests(%{apps: ["foo"]})

      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)
      assert [%{status: :failed, failure_reason: reason}] = TestRunner.get_app_results("foo")
      assert reason =~ "executable_not_found"
    end

    test "stop_tests/0 kills the OS process of the default runner" do
      marker = "26.#{System.unique_integer([:positive])}3"
      root = fixture_root(["foo"])
      configure(runner: :default, mix_command: stub_command(root, "sleep #{marker}"), root: root)

      TestRunner.run_tests(%{apps: ["foo"]})
      assert eventually(fn -> sleep_running?(marker) end), "stub never started"

      TestRunner.stop_tests()

      assert eventually(fn -> not sleep_running?(marker) end),
             "`sleep #{marker}` outlived stop_tests/0"
    end

    # terminate/2: a supervisor shutdown must stop the in-flight `mix` processes too.
    test "stopping the runner kills the OS process of an in-flight default run" do
      marker = "25.#{System.unique_integer([:positive])}4"
      root = fixture_root(["foo"])
      configure(runner: :default, mix_command: stub_command(root, "sleep #{marker}"), root: root)

      TestRunner.run_tests(%{apps: ["foo"]})
      assert eventually(fn -> sleep_running?(marker) end), "stub never started"

      :ok = Supervisor.terminate_child(PrismaticWeb.Supervisor, TestRunner)

      assert eventually(fn -> not sleep_running?(marker) end),
             "`sleep #{marker}` outlived the runner"
    end
  end

  # The real worker needs an OS backend: FSEvents (macOS) or inotifywait (Linux). Without
  # one, FileSystem.start_link/1 returns :ignore and there is nothing to exercise.
  @fs_backend_missing if(match?({:unix, :darwin}, :os.type()) or System.find_executable("inotifywait"),
                        do: false,
                        else: "no FileSystem backend (FSEvents or inotifywait) on this host"
                      )

  describe "start_file_system/1 (the real FileSystem worker)" do
    @describetag skip: @fs_backend_missing

    test "subscribes the caller, delivers a change and leaves the worker unlinked" do
      root = fixture_root(["foo"])
      dir = Path.join(TestRunner.realpath(root), "apps/foo/lib")

      assert {:ok, worker} = TestRunner.start_file_system([dir])
      on_exit(fn -> Process.exit(worker, :kill) end)

      # Unlinked: a worker crash must not take the caller down.
      {:links, links} = Process.info(self(), :links)
      refute worker in links

      # Give the backend a moment to arm, then touch a file until the event arrives.
      file = Path.join(dir, "touched.ex")
      assert wait_for_file_event(worker, file), "no file event for #{file}"

      ref = Process.monitor(worker)
      Process.exit(worker, :kill)
      assert_receive {:DOWN, ^ref, :process, ^worker, :killed}
      assert Process.alive?(self())
    end

    test "the watcher on the default starter runs a changed app and stop_watcher kills the worker" do
      root = fixture_root(["foo"])
      real_root = TestRunner.realpath(root)

      configure(
        root: root,
        runner: blocking_runner(),
        watcher_starter: :default,
        watch_cooldown_ms: 50
      )

      assert {:ok, :started} = TestRunner.start_watcher()
      worker = :sys.get_state(TestRunner).watcher_pid
      assert is_pid(worker)
      ref = Process.monitor(worker)

      file = Path.join(real_root, "apps/foo/lib/foo.ex")

      assert eventually(
               fn ->
                 File.write!(file, "# #{System.unique_integer()}\n")

                 receive do
                   {:ran, "foo", task} ->
                     send(self(), {:ran_seen, task})
                     true
                 after
                   100 -> false
                 end
               end,
               10_000
             ),
             "a real file change never started a run"

      assert_received {:ran_seen, task}
      send(task, {:release, "foo"})
      assert eventually(fn -> TestRunner.get_test_status().status == :idle end)

      assert :ok = TestRunner.stop_watcher()
      assert_receive {:DOWN, ^ref, :process, ^worker, _reason}, 1_000
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp restart_runner! do
    for table <- [@tests_table, @results_table, @history_table] do
      if :ets.whereis(table) != :undefined, do: :ets.delete(table)
    end

    if Process.whereis(TestRunner) do
      :ok = Supervisor.terminate_child(PrismaticWeb.Supervisor, TestRunner)
    end

    {:ok, pid} = Supervisor.restart_child(PrismaticWeb.Supervisor, TestRunner)
    pid
  end

  defp configure(overrides) do
    base = [runner: :disabled, watcher_starter: :disabled]
    Application.put_env(:prismatic_web, TestRunner, Keyword.merge(base, overrides))
  end

  # A runner that reports each app to the test and blocks until released, so the test
  # controls exactly how many runs are in flight.
  defp blocking_runner do
    test_pid = self()

    fn app, _options, _root ->
      send(test_pid, {:ran, app, self()})

      receive do
        {:release, ^app} -> {:ok, [result(app, "released", :passed, 1)]}
      end
    end
  end

  defp fake_watcher_starter do
    test_pid = self()

    fn dirs ->
      watcher = spawn(fn -> Process.sleep(:infinity) end)
      send(test_pid, {:watching, dirs, watcher})
      {:ok, watcher}
    end
  end

  defp start_fake_watcher!(root, overrides) do
    configure([root: root, watcher_starter: fake_watcher_starter()] ++ overrides)
    {:ok, :started} = TestRunner.start_watcher(%{})
    assert_receive {:watching, _dirs, watcher}
    watcher
  end

  defp file_event(watcher, path) do
    send(TestRunner, {:file_event, watcher, {path, [:modified]}})
  end

  defp receive_runs(count) do
    for _ <- 1..count do
      assert_receive {:ran, app, task}, 2_000
      {app, task}
    end
  end

  defp fixture_root(apps) do
    root = Path.join(System.tmp_dir!(), "test-runner-root-#{System.unique_integer([:positive])}")

    for app <- apps, subdir <- ["lib", "test"] do
      File.mkdir_p!(Path.join([root, "apps", app, subdir]))
    end

    on_exit(fn -> File.rm_rf!(root) end)
    root
  end

  # Writes an executable shell script and returns its path. GateCommand resolves an absolute
  # path as-is, so it stands in for `mix` without touching PATH.
  defp stub_command(root, body) do
    path = Path.join(root, "stub-#{System.unique_integer([:positive])}.sh")
    File.write!(path, "#!/bin/sh\n" <> body <> "\n")
    File.chmod!(path, 0o755)
    path
  end

  # Touches `file` repeatedly until the worker reports a change to it.
  defp wait_for_file_event(worker, file, attempts \\ 50)
  defp wait_for_file_event(_worker, _file, 0), do: false

  defp wait_for_file_event(worker, file, attempts) do
    File.write!(file, "# #{System.unique_integer()}\n")

    receive do
      {:file_event, ^worker, {path, _events}} ->
        if Path.basename(to_string(path)) == Path.basename(file),
          do: true,
          else: wait_for_file_event(worker, file, attempts - 1)
    after
      200 -> wait_for_file_event(worker, file, attempts - 1)
    end
  end

  defp watch_dirs(root, apps) do
    real = TestRunner.realpath(root)
    for app <- apps, subdir <- ["lib", "test"], do: Path.join([real, "apps", app, subdir])
  end

  defp insert_result(app, test_name, status, duration_ms, timestamp \\ nil) do
    row = result(app, test_name, status, duration_ms, timestamp)
    :ets.insert(@results_table, {{app, test_name}, row})
  end

  defp result(app, test_name, status, duration_ms, timestamp \\ nil) do
    %{
      app: app,
      test_file: "test/#{app}_test.exs",
      test_name: test_name,
      status: status,
      duration_ms: duration_ms,
      failure_reason: if(status == :failed, do: "assertion error"),
      timestamp: timestamp || DateTime.utc_now()
    }
  end

  defp sleep_running?(marker) do
    {output, 0} = System.cmd("ps", ["-A", "-o", "stat=", "-o", "args="])

    output
    |> String.split("\n", trim: true)
    |> Enum.any?(fn line ->
      line
      |> String.trim_leading()
      |> String.split(~r/\s+/, parts: 2)
      |> case do
        [stat, "sleep " <> ^marker] -> not String.starts_with?(stat, "Z")
        _ -> false
      end
    end)
  end

  defp eventually(fun, timeout_ms \\ 5_000) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms
    do_eventually(fun, deadline)
  end

  defp do_eventually(fun, deadline) do
    cond do
      fun.() ->
        true

      System.monotonic_time(:millisecond) >= deadline ->
        false

      true ->
        Process.sleep(25)
        do_eventually(fun, deadline)
    end
  end
end
