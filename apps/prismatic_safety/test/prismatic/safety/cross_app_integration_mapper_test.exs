defmodule Prismatic.Safety.CrossAppIntegrationMapperDelegateTest do
  # async: false - starts the globally named PrismaticSafety.CrossAppIntegrationMapper,
  # which other test modules also start and stop.
  use ExUnit.Case, async: false

  alias Prismatic.Safety.CrossAppIntegrationMapper, as: Delegate

  @mapper PrismaticSafety.CrossAppIntegrationMapper
  # Directory names the mapper turns into atoms only when they already exist; the
  # literals here make sure those atoms exist.
  @fixture_apps [:delegate_fixture_alpha, :delegate_fixture_beta]

  # The delegate is a namespace alias, not a process. QualityPredictionEngine and
  # mix integration.map used to call Process.whereis/1 on it, which is always nil, so
  # they reported the mapper as absent while it ran (#2029).

  setup do
    assert Process.whereis(@mapper) == nil, "precondition: no mapper may be running"

    dir = Path.join(System.tmp_dir!(), "delegate_apps_#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf(dir) end)
    [alpha, beta] = @fixture_apps

    for {app, deps} <- [{alpha, [beta]}, {beta, []}] do
      app_dir = Path.join(dir, Atom.to_string(app))
      File.mkdir_p!(app_dir)
      deps_source = Enum.map_join(deps, ", ", &"{:#{&1}, in_umbrella: true}")

      File.write!(Path.join(app_dir, "mix.exs"), """
      defmodule Fixture.MixProject do
        def project, do: [deps: [#{deps_source}]]
      end
      """)
    end

    %{dir: dir}
  end

  test "start_link/1 starts the implementation, registered under its own name only",
       %{dir: dir} do
    pid = start_supervised!(%{id: :delegate_mapper, start: {Delegate, :start_link, [opts(dir)]}})

    assert Process.whereis(@mapper) == pid
    assert Process.whereis(Delegate) == nil
  end

  test "the delegated calls answer from the running implementation", %{dir: dir} do
    start_supervised!({@mapper, opts(dir)})
    [alpha, beta] = @fixture_apps

    assert {:ok, %{apps_count: 2, complete_scan: true, unresolved_apps: []}} =
             Delegate.get_status()

    assert {:ok, [%{from: ^alpha, to: ^beta, type: :compile}]} =
             Delegate.get_app_dependencies(alpha)

    assert {:ok, [^alpha]} = Delegate.get_app_dependents(beta)
    assert {:ok, []} = Delegate.detect_circular_dependencies()

    assert {:ok, %{complete_scan: true, total_apps: 2, circular_dependency_count: 0}} =
             Delegate.generate_health_report()
  end

  defp opts(dir), do: [apps_path: dir, scan_interval: :timer.hours(24)]
end
