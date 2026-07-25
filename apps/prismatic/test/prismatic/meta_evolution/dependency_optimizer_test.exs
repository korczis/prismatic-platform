defmodule Prismatic.MetaEvolution.DependencyOptimizerTest do
  @moduledoc """
  Regression + behavioural tests for the Dependency Optimizer GenServer.

  As of this writing, `Prismatic.MetaEvolution.DependencyOptimizer` is
  backed by deterministic "Simulate ..." stub implementations — there is no
  live Hex.pm / advisory-feed / lockfile integration yet (see the module's
  own `@moduledoc` and the `ZERO:BARE_RESCUE_OK` annotations on its
  `handle_call/3` clauses). These tests exercise the real public GenServer
  API against that stub data so a future swap to real dependency-analysis
  integrations is a conscious, visible change rather than a silent
  regression.

  They also cover the typed rescue clauses added to `handle_call/3`
  (`KeyError`, `CaseClauseError`, `BadMapError`) by feeding malformed
  input that trips those exact exception types, from *within* the
  `try` blocks so the GenServer itself keeps running.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MetaEvolution.DependencyOptimizer
  alias Prismatic.MetaEvolution.TechnicalDebtEliminator

  setup do
    # Defensive: if a previous test crashed without cleanup, the named
    # process(es) could still be registered.
    stop_if_running(DependencyOptimizer)
    stop_if_running(TechnicalDebtEliminator)

    {:ok, opt_pid} = DependencyOptimizer.start_link()

    # plan_dependency_updates/1 calls out to TechnicalDebtEliminator for
    # debt-context enrichment — it must be running or the GenServer.call
    # exits (not a rescuable exception) and takes the whole test down.
    {:ok, debt_pid} = TechnicalDebtEliminator.start_link()

    on_exit(fn ->
      if Process.alive?(opt_pid), do: GenServer.stop(opt_pid)
      if Process.alive?(debt_pid), do: GenServer.stop(debt_pid)
    end)

    %{opt_pid: opt_pid, debt_pid: debt_pid}
  end

  defp stop_if_running(name) do
    case Process.whereis(name) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end
  end

  describe "analyze_dependencies/0" do
    test "returns a well-formed dependency analysis from the stub pipeline" do
      assert {:ok, analysis} = DependencyOptimizer.analyze_dependencies()

      # count_total_dependencies/0 stub: 35 + :rand.uniform(20) => 36..55
      assert analysis.total_dependencies in 36..55
      assert is_integer(analysis.outdated_count)
      assert is_list(analysis.security_vulnerabilities)
      assert is_list(analysis.unused_dependencies)
      assert is_list(analysis.conflicting_dependencies)
      assert is_float(analysis.health_score)
      assert is_list(analysis.recommendations)

      # Stub vulnerability scanner always reports this fixture vuln.
      assert Enum.any?(analysis.security_vulnerabilities, fn v ->
               v.package == "vulnerable_parser" and v.severity == :high
             end)
    end
  end

  describe "plan_dependency_updates/1" do
    test "builds prioritized plans with security updates boosted to :critical" do
      analysis = %{
        total_dependencies: 40,
        outdated_count: 2,
        security_vulnerabilities: [
          %{
            package: "vulnerable_parser",
            version: "2.1.0",
            cve_id: "CVE-2024-1234",
            severity: :high,
            description: "Buffer overflow",
            affected_versions: "< 2.1.5",
            fixed_version: "2.1.5"
          }
        ],
        unused_dependencies: ["unused_debug"],
        conflicting_dependencies: []
      }

      assert {:ok, plans} = DependencyOptimizer.plan_dependency_updates(analysis)
      assert is_list(plans)

      security_plan = Enum.find(plans, &(&1.type == :security_update))
      assert security_plan.package == "vulnerable_parser"
      # :high severity is boosted to :critical priority by the planner.
      assert security_plan.priority == :critical

      # Plans are sorted with :critical first.
      assert hd(plans).priority == :critical
    end

    test "recovers via the KeyError rescue clause when analysis is malformed" do
      assert {:error, {:planning_failed, _msg}} =
               DependencyOptimizer.plan_dependency_updates(%{})

      # The GenServer must still be alive and usable after the rescue.
      assert {:ok, _analysis} = DependencyOptimizer.analyze_dependencies()
    end
  end

  describe "execute_dependency_updates/1" do
    test "executes a batch of improvements and aggregates the deltas" do
      improvements = [
        %{type: :security_update, package: "vulnerable_parser"},
        %{type: :minor_update, package: "old_json"},
        %{type: :remove_unused, package: "unused_debug"}
      ]

      assert {:ok, result} = DependencyOptimizer.execute_dependency_updates(improvements)

      assert result.updates_executed == 3
      assert result.updates_failed == 0
      assert result.vulnerabilities_fixed == 1
      assert result.dependencies_removed == 1
      assert_in_delta result.quality_delta, 0.15 + 0.05 + 0.03, 0.0001
      assert is_integer(result.duration_ms)
    end

    test "recovers via the CaseClauseError rescue clause on an unknown update type" do
      assert {:error, {:execution_failed, _msg}} =
               DependencyOptimizer.execute_dependency_updates([%{type: :bogus_type}])

      assert {:ok, _analysis} = DependencyOptimizer.analyze_dependencies()
    end
  end

  describe "execute_update/1" do
    test "executes a single security update" do
      improvement = %{type: :security_update, package: "vulnerable_parser"}

      assert {:ok, result} = DependencyOptimizer.execute_update(improvement)
      assert result.updates_executed == 1
      assert result.updates_failed == 0
      assert result.vulnerabilities_fixed == 1
      assert_in_delta result.quality_delta, 0.15, 0.0001
    end

    test "recovers via the CaseClauseError rescue clause on an unknown update type" do
      improvement = %{type: :totally_unknown, package: "pkg"}

      assert {:error, {:update_execution_failed, _msg}} =
               DependencyOptimizer.execute_update(improvement)

      assert {:ok, _analysis} = DependencyOptimizer.analyze_dependencies()
    end
  end

  describe "identify_security_vulnerabilities/0" do
    test "returns the stub vulnerability feed" do
      assert {:ok, vulnerabilities} = DependencyOptimizer.identify_security_vulnerabilities()

      assert [%{package: "vulnerable_parser", cve_id: "CVE-2024-1234", severity: :high}] =
               vulnerabilities
    end
  end

  describe "get_dependency_graph/0" do
    test "returns nodes, edges, cycles and depth" do
      assert {:ok, graph} = DependencyOptimizer.get_dependency_graph()

      assert is_list(graph.nodes)
      assert is_list(graph.edges)
      assert graph.cycles == []
      assert graph.depth == 3
      assert Enum.any?(graph.nodes, &(&1.name == "phoenix"))
    end
  end

  describe "analyze_dependency_conflicts/0" do
    test "returns the stub conflict list" do
      assert {:ok, conflicts} = DependencyOptimizer.analyze_dependency_conflicts()
      assert [%{package: "shared_util", resolution: resolution}] = conflicts
      assert resolution =~ "shared_util"
    end
  end

  describe "recommend_dependency_updates/0" do
    test "generates recommendations, triggering a fresh analysis when none is cached" do
      assert {:ok, recommendations} = DependencyOptimizer.recommend_dependency_updates()
      assert is_list(recommendations)
      assert Enum.any?(recommendations, &(&1.type == :security_update))
    end
  end

  describe "get_optimization_status/0" do
    test "reports idle status and zero metrics before any analysis" do
      status = DependencyOptimizer.get_optimization_status()

      assert status.status == :idle
      assert status.dependency_health_score == 0.0
      assert status.continuous_optimization == false
      assert status.completed_updates == 0
      assert status.failed_updates == 0
    end

    test "reflects the health score after analyze_dependencies/0 runs" do
      {:ok, analysis} = DependencyOptimizer.analyze_dependencies()

      status = DependencyOptimizer.get_optimization_status()

      assert status.dependency_health_score == analysis.health_score
      assert status.total_dependencies == analysis.total_dependencies
      assert status.metrics.analyses_performed >= 1
    end
  end

  describe "enable_continuous_optimization/1 and disable_continuous_optimization/0" do
    test "toggles continuous_optimization in the reported status" do
      assert :ok = DependencyOptimizer.enable_continuous_optimization(auto_minor: false)

      # Casts are async; poll the status until the state flip lands.
      assert wait_until(fn ->
               DependencyOptimizer.get_optimization_status().continuous_optimization == true
             end)

      status = DependencyOptimizer.get_optimization_status()
      assert status.config.update_strategy.auto_minor == false

      assert :ok = DependencyOptimizer.disable_continuous_optimization()

      assert wait_until(fn ->
               DependencyOptimizer.get_optimization_status().continuous_optimization == false
             end)
    end
  end

  defp wait_until(fun, attempts \\ 50)
  defp wait_until(_fun, 0), do: false

  defp wait_until(fun, attempts) do
    if fun.() do
      true
    else
      Process.sleep(10)
      wait_until(fun, attempts - 1)
    end
  end
end
