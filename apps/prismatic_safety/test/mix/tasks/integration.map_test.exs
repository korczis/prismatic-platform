defmodule Mix.Tasks.Integration.MapTest do
  # async: false - starts and stops the globally named CrossAppIntegrationMapper and
  # swaps the global Mix shell.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Integration.Map, as: IntegrationMap

  @mapper PrismaticSafety.CrossAppIntegrationMapper
  # Directory names the mapper turns into atoms with String.to_existing_atom/1; the
  # literals here make sure those atoms exist.
  @fixture_apps [:integration_map_fixture_alpha, :integration_map_fixture_beta]

  # The task used to look the mapper up under the Prismatic.Safety.* namespace
  # delegate, which is never a registered name, and no application supervises the
  # mapper, so every run printed "not running" and exited with status 1 (#2029).

  setup do
    assert Process.whereis(@mapper) == nil, "precondition: no mapper may be running"

    dir = Path.join(System.tmp_dir!(), "integration_map_#{System.unique_integer([:positive])}")

    for app <- @fixture_apps do
      app_dir = Path.join(dir, Atom.to_string(app))
      File.mkdir_p!(app_dir)
      File.write!(Path.join(app_dir, "mix.exs"), "defmodule Fixture.MixProject do\nend\n")
    end

    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)

    on_exit(fn ->
      Mix.shell(previous_shell)
      stop_mapper()
      File.rm_rf(dir)
    end)

    %{dir: dir}
  end

  test "ensure_mapper/1 starts the mapper under the implementation's registered name",
       %{dir: dir} do
    assert {:ok, pid} = IntegrationMap.ensure_mapper(dir)
    assert Process.whereis(@mapper) == pid

    # A second call finds the running process instead of starting another.
    assert {:ok, ^pid} = IntegrationMap.ensure_mapper(dir)
  end

  test "a dependency name that is no atom is skipped instead of crashing the scan",
       %{dir: dir} do
    # Built at runtime, so no atom of this name exists in the VM. The scan regex also
    # matches commented-out deps, as in apps/prismatic_lean/mix.exs; before the fix
    # String.to_existing_atom/1 raised and killed the (linked) mapper mid-scan.
    ghost = "integration_map_ghost_dep_#{System.unique_integer([:positive])}"
    [alpha, beta] = @fixture_apps

    File.write!(Path.join([dir, Atom.to_string(alpha), "mix.exs"]), """
    defmodule Fixture.MixProject do
      def project, do: [deps: [{:#{beta}, in_umbrella: true}]]
      # {:#{ghost}, in_umbrella: true},
    end
    """)

    Process.flag(:trap_exit, true)
    assert {:ok, pid} = IntegrationMap.ensure_mapper(dir)

    assert {:ok, %{apps_count: 2, scan_count: 1}} = @mapper.get_status()
    assert {:ok, deps} = @mapper.get_app_dependencies(alpha)
    assert Enum.map(deps, & &1.to) == [beta]
    refute_received {:EXIT, ^pid, _}
  end

  test "mix integration.map --json reports the scanned apps instead of exiting",
       %{dir: dir} do
    IntegrationMap.run(["--json", "--apps-path", dir])

    assert_received {:mix_shell, :info, [json]}
    assert %{"apps_count" => 2, "scan_count" => 1} = Jason.decode!(json)
  end

  test "runtime dependencies are read from apps_path, not from the current directory",
       %{dir: dir} do
    # Discovery and the mix.exs parse used apps_path, but the runtime and data scans
    # read a cwd-relative "apps/<app>/lib", so a scan of another tree mixed two trees
    # or silently found no runtime edges.
    [alpha, beta] = @fixture_apps
    lib = Path.join([dir, Atom.to_string(alpha), "lib"])
    File.mkdir_p!(lib)

    File.write!(Path.join(lib, "alpha.ex"), """
    defmodule IntegrationMapFixtureAlpha do
      def ping, do: GenServer.call(IntegrationMapFixtureBeta.Server, :ping)
    end
    """)

    assert {:ok, _pid} = IntegrationMap.ensure_mapper(dir)
    assert {:ok, deps} = @mapper.get_app_dependencies(alpha)
    assert [%{to: ^beta, metadata: %{source: :genserver_call}}] = deps
  end

  test "an app directory this VM cannot name is reported, and the task refuses",
       %{dir: dir} do
    # Built at runtime, so no atom of this name exists. A VM started inside one
    # umbrella app has no atoms for most of its siblings; discovery used to raise
    # ArgumentError on the first one and kill the linked mapper.
    unloaded = "integration_map_unloaded_app_#{System.unique_integer([:positive])}"
    File.mkdir_p!(Path.join(dir, unloaded))
    File.write!(Path.join([dir, unloaded, "mix.exs"]), "defmodule Fixture.MixProject do\nend\n")

    Process.flag(:trap_exit, true)
    assert {:ok, pid} = IntegrationMap.ensure_mapper(dir)

    assert {:ok, %{apps_count: 2, unresolved_apps: [^unloaded], complete_scan: false}} =
             @mapper.get_status()

    refute_received {:EXIT, ^pid, _}

    assert catch_exit(IntegrationMap.run(["--health", "--apps-path", dir])) == {:shutdown, 1}
    assert_received {:mix_shell, :error, [summary]}
    assert summary =~ "did not complete a scan"
    assert_received {:mix_shell, :error, [detail]}
    assert detail =~ unloaded
  end

  test "an unreadable apps path is an error, not a HEALTHY report of zero apps" do
    missing = Path.join(System.tmp_dir!(), "integration_map_missing_#{System.unique_integer()}")

    assert catch_exit(IntegrationMap.run(["--health", "--apps-path", missing])) ==
             {:shutdown, 1}

    assert_received {:mix_shell, :error, [summary]}
    assert summary =~ "did not complete a scan of #{missing}: 0 app(s) scanned"
    assert_received {:mix_shell, :error, [detail]}
    assert detail =~ "could not be read"
    refute_received {:mix_shell, :info, _}
  end

  # The task links the mapper to the calling process. on_exit runs after that process
  # has exited, so the mapper may still be running or may already be going down with
  # it; either way the name must be free before the next test's precondition.
  defp stop_mapper do
    case Process.whereis(@mapper) do
      nil ->
        :ok

      pid ->
        ref = Process.monitor(pid)

        try do
          GenServer.stop(pid, :normal, 5_000)
        catch
          :exit, {:noproc, _} -> :ok
        end

        assert_receive {:DOWN, ^ref, :process, ^pid, _reason}, 5_000
    end
  end
end
