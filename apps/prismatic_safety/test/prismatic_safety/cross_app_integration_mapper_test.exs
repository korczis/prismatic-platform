defmodule Prismatic.Safety.CrossAppIntegrationMapperTest do
  @moduledoc """
  Comprehensive test suite for the Cross-App Integration Mapper.

  Tests all major functionality including:
  - Dependency graph analysis
  - Circular dependency detection
  - Coupling hotspot identification
  - Impact analysis
  - Health report generation
  - GraphQL export

  DOCTRINE: NO MERCY, NO DOUBTS - Complete test coverage without compromise.
  """

  # async: false - setup_all stops any running mapper and starts the globally named one
  # with its named ETS tables; QualityPredictionEngineTest depends on that name being
  # free or started by itself.
  use ExUnit.Case, async: false

  # The implementation, not the Prismatic.Safety.* namespace delegate: the process
  # registers under this name, so Process.whereis/1 on the delegate is always nil and
  # the stale-process stop below never fired.
  alias PrismaticSafety.CrossAppIntegrationMapper

  @moduletag :cross_app_integration_mapper

  # Get the absolute path to the apps directory (umbrella project root/apps)
  # __DIR__ is apps/prismatic_safety/test/prismatic_safety
  # We need to go up 4 levels to get to project root, then down to apps
  @apps_path Path.expand("../../../../apps", __DIR__)

  # Test state setup
  setup_all do
    # Stop any existing mapper
    case Process.whereis(CrossAppIntegrationMapper) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5000)
    end

    # Clean up any stale ETS tables
    for table <- [
          :cross_app_dependency_graph,
          :cross_app_data_flow,
          :cross_app_integration_metrics
        ] do
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end

    # discover_apps/1 turns each apps/* directory name into an atom with
    # String.to_existing_atom/1. A VM started at the umbrella root has those atoms from
    # reading every child mix.exs; a run from apps/prismatic_safety does not, and the
    # initial scan crashed on the first unknown name (:prismatic_dev), invalidating
    # every test in this module. Intern the umbrella's own app names here.
    @apps_path
    |> File.ls!()
    |> Enum.filter(&File.exists?(Path.join([@apps_path, &1, "mix.exs"])))
    |> Enum.each(&String.to_atom/1)

    # Start the mapper with absolute path to apps
    {:ok, pid} =
      CrossAppIntegrationMapper.start_link(
        scan_interval: :timer.hours(24),
        apps_path: @apps_path
      )

    # Wait for initial scan to complete
    Process.sleep(1000)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
    end)

    %{pid: pid}
  end

  setup context do
    # Ensure the mapper is still alive for each test
    unless Process.alive?(context.pid) do
      flunk("CrossAppIntegrationMapper died unexpectedly")
    end

    :ok
  end

  describe "namespace delegate (#2029)" do
    test "the process registers under the implementation's name, not the delegate's",
         %{pid: pid} do
      assert Process.whereis(PrismaticSafety.CrossAppIntegrationMapper) == pid
      assert Process.whereis(Prismatic.Safety.CrossAppIntegrationMapper) == nil

      # The delegate still forwards every call to the registered process.
      assert {:ok, %{apps_count: count}} = Prismatic.Safety.CrossAppIntegrationMapper.get_status()
      assert is_integer(count)
    end
  end

  describe "start_link/1" do
    test "starts the GenServer successfully", %{pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "creates required ETS tables", _context do
      assert :ets.whereis(:cross_app_dependency_graph) != :undefined
      assert :ets.whereis(:cross_app_data_flow) != :undefined
      assert :ets.whereis(:cross_app_integration_metrics) != :undefined
    end
  end

  describe "get_status/0" do
    test "returns current mapper status", _context do
      {:ok, status} = CrossAppIntegrationMapper.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :apps_count)
      assert Map.has_key?(status, :last_scan)
      assert Map.has_key?(status, :scan_count)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :ets_tables)

      assert is_integer(status.apps_count)
      assert status.apps_count >= 0

      assert is_integer(status.scan_count)
      assert status.scan_count >= 1

      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end
  end

  describe "get_integration_map/0" do
    test "returns complete integration map", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      assert is_map(map)
      assert Map.has_key?(map, :apps)
      assert Map.has_key?(map, :dependencies)
      assert Map.has_key?(map, :data_flows)
      assert Map.has_key?(map, :metrics)

      # Apps should be a list of atoms
      assert is_list(map.apps)

      # Dependencies should be a list of maps
      assert is_list(map.dependencies)

      # Metrics should be a map with known keys
      assert is_map(map.metrics)
    end

    test "integration map contains expected metrics fields", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()
      metrics = map.metrics

      if map_size(metrics) > 0 do
        assert Map.has_key?(metrics, :total_apps)
        assert Map.has_key?(metrics, :total_dependencies)
        assert Map.has_key?(metrics, :average_coupling)
      end
    end
  end

  describe "detect_circular_dependencies/0" do
    test "returns list of dependency cycles", _context do
      {:ok, cycles} = CrossAppIntegrationMapper.detect_circular_dependencies()

      assert is_list(cycles)

      # Each cycle should be a list of atoms
      for cycle <- cycles do
        assert is_list(cycle)

        for app <- cycle do
          assert is_atom(app)
        end
      end
    end

    test "cycles contain at least 2 elements", _context do
      {:ok, cycles} = CrossAppIntegrationMapper.detect_circular_dependencies()

      for cycle <- cycles do
        # A cycle must have at least 2 elements (A -> B -> A)
        assert length(cycle) >= 2
      end
    end
  end

  describe "get_coupling_hotspots/0" do
    test "returns list of coupling hotspots", _context do
      {:ok, hotspots} = CrossAppIntegrationMapper.get_coupling_hotspots()

      assert is_list(hotspots)

      for hotspot <- hotspots do
        assert is_map(hotspot)
        assert Map.has_key?(hotspot, :app)
        assert Map.has_key?(hotspot, :coupling_score)
        assert Map.has_key?(hotspot, :outgoing_dependencies)
        assert Map.has_key?(hotspot, :incoming_dependencies)
        assert Map.has_key?(hotspot, :total_connections)
        assert Map.has_key?(hotspot, :status)

        # Validate types
        assert is_atom(hotspot.app)
        assert is_float(hotspot.coupling_score)
        assert is_integer(hotspot.outgoing_dependencies)
        assert is_integer(hotspot.incoming_dependencies)
        assert hotspot.status in [:healthy, :warning, :critical]
      end
    end

    test "hotspots are sorted by coupling score descending", _context do
      {:ok, hotspots} = CrossAppIntegrationMapper.get_coupling_hotspots()

      if length(hotspots) >= 2 do
        scores = Enum.map(hotspots, & &1.coupling_score)
        assert scores == Enum.sort(scores, :desc)
      end
    end
  end

  describe "analyze_impact/1" do
    test "returns impact analysis for valid app", _context do
      # Use a known app that should exist
      {:ok, impact} = CrossAppIntegrationMapper.analyze_impact(:prismatic_core)

      assert is_map(impact)
      assert Map.has_key?(impact, :target)
      assert Map.has_key?(impact, :direct_dependents)
      assert Map.has_key?(impact, :transitive_dependents)
      assert Map.has_key?(impact, :total_affected)
      assert Map.has_key?(impact, :impact_percentage)
      assert Map.has_key?(impact, :risk_level)

      assert impact.target == :prismatic_core
      assert is_list(impact.direct_dependents)
      assert is_list(impact.transitive_dependents)
      assert is_integer(impact.total_affected)
      assert is_float(impact.impact_percentage)
      assert impact.risk_level in [:low, :medium, :high, :critical]
    end

    test "returns impact analysis for non-core app", _context do
      {:ok, impact} = CrossAppIntegrationMapper.analyze_impact(:prismatic_safety)

      assert is_map(impact)
      assert impact.target == :prismatic_safety
    end
  end

  describe "generate_health_report/0" do
    test "returns comprehensive health report", _context do
      {:ok, report} = CrossAppIntegrationMapper.generate_health_report()

      assert is_map(report)
      assert Map.has_key?(report, :overall_health)
      assert Map.has_key?(report, :circular_dependencies)
      assert Map.has_key?(report, :circular_dependency_count)
      assert Map.has_key?(report, :coupling_hotspots)
      assert Map.has_key?(report, :coupling_hotspot_count)
      assert Map.has_key?(report, :orphan_apps)
      assert Map.has_key?(report, :orphan_app_count)
      assert Map.has_key?(report, :integration_failures)
      assert Map.has_key?(report, :recommendations)
      assert Map.has_key?(report, :generated_at)

      # Validate types
      assert report.overall_health in [:healthy, :warning, :critical]
      assert is_list(report.circular_dependencies)
      assert is_integer(report.circular_dependency_count)
      assert is_list(report.coupling_hotspots)
      assert is_integer(report.coupling_hotspot_count)
      assert is_list(report.orphan_apps)
      assert is_float(report.integration_failures)
      assert is_list(report.recommendations)
      assert %DateTime{} = report.generated_at
    end

    test "recommendations are non-empty strings", _context do
      {:ok, report} = CrossAppIntegrationMapper.generate_health_report()

      for rec <- report.recommendations do
        assert is_binary(rec)
        assert String.trim(rec) != ""
      end
    end
  end

  describe "get_app_dependencies/1" do
    test "returns dependencies for existing app", _context do
      {:ok, deps} = CrossAppIntegrationMapper.get_app_dependencies(:prismatic_safety)

      assert is_list(deps)

      for dep <- deps do
        assert is_map(dep)
        assert Map.has_key?(dep, :from)
        assert Map.has_key?(dep, :to)
        assert Map.has_key?(dep, :type)
        assert Map.has_key?(dep, :weight)

        assert dep.from == :prismatic_safety
        assert is_atom(dep.to)
        assert dep.type in [:compile, :runtime, :data, :implicit]
        assert is_float(dep.weight)
      end
    end

    test "returns empty list for unknown app", _context do
      {:ok, deps} = CrossAppIntegrationMapper.get_app_dependencies(:nonexistent_app_xyz)

      assert is_list(deps)
      assert Enum.empty?(deps)
    end
  end

  describe "get_app_dependents/1" do
    test "returns dependents for core app", _context do
      {:ok, dependents} = CrossAppIntegrationMapper.get_app_dependents(:prismatic_core)

      assert is_list(dependents)

      # prismatic_core should have dependents
      for dep <- dependents do
        assert is_atom(dep)
      end
    end

    test "returns empty list for leaf app", _context do
      {:ok, dependents} = CrossAppIntegrationMapper.get_app_dependents(:prismatic_safety)

      # May or may not have dependents, but should be valid list
      assert is_list(dependents)
    end
  end

  describe "rescan/0" do
    test "triggers a manual rescan", _context do
      # Get initial status
      {:ok, initial_status} = CrossAppIntegrationMapper.get_status()
      initial_count = initial_status.scan_count

      # Trigger rescan
      assert :ok = CrossAppIntegrationMapper.rescan()

      # Wait for scan to complete
      Process.sleep(1000)

      # Check scan count increased
      {:ok, new_status} = CrossAppIntegrationMapper.get_status()
      assert new_status.scan_count > initial_count
    end
  end

  describe "export_for_graphql/0" do
    test "returns GraphQL-compatible format", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

      assert is_map(export)
      assert Map.has_key?(export, :nodes)
      assert Map.has_key?(export, :edges)
      assert Map.has_key?(export, :metrics)
      assert Map.has_key?(export, :healthStatus)
      assert Map.has_key?(export, :generatedAt)
    end

    test "nodes have required fields", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

      for node <- export.nodes do
        assert is_map(node)
        assert Map.has_key?(node, :id)
        assert Map.has_key?(node, :name)
        assert Map.has_key?(node, :outDegree)
        assert Map.has_key?(node, :inDegree)
        assert Map.has_key?(node, :couplingScore)
        assert Map.has_key?(node, :isHotspot)
        assert Map.has_key?(node, :inCycle)

        assert is_binary(node.id)
        assert is_binary(node.name)
        assert is_integer(node.outDegree)
        assert is_integer(node.inDegree)
        assert is_float(node.couplingScore)
        assert is_boolean(node.isHotspot)
        assert is_boolean(node.inCycle)
      end
    end

    test "edges have required fields", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

      for edge <- export.edges do
        assert is_map(edge)
        assert Map.has_key?(edge, :source)
        assert Map.has_key?(edge, :target)
        assert Map.has_key?(edge, :type)
        assert Map.has_key?(edge, :weight)

        assert is_binary(edge.source)
        assert is_binary(edge.target)
        assert is_binary(edge.type)
        assert is_float(edge.weight)
      end
    end

    test "metrics have required fields", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()
      metrics = export.metrics

      assert is_map(metrics)
      assert Map.has_key?(metrics, :totalNodes)
      assert Map.has_key?(metrics, :totalEdges)
      assert Map.has_key?(metrics, :circularDependencies)
      assert Map.has_key?(metrics, :couplingHotspots)
      assert Map.has_key?(metrics, :averageCoupling)
      assert Map.has_key?(metrics, :dependencyDensity)

      assert is_integer(metrics.totalNodes)
      assert is_integer(metrics.totalEdges)
      assert is_integer(metrics.circularDependencies)
      assert is_integer(metrics.couplingHotspots)
    end

    test "healthStatus is valid enum", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

      assert export.healthStatus in ["HEALTHY", "WARNING", "CRITICAL"]
    end

    test "generatedAt is ISO8601 timestamp", _context do
      {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

      assert is_binary(export.generatedAt)
      # Should be parseable as ISO8601
      assert {:ok, _, _} = DateTime.from_iso8601(export.generatedAt)
    end
  end

  describe "dependency type classification" do
    test "compile dependencies are detected from mix.exs", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      compile_deps = Enum.filter(map.dependencies, &(&1.type == :compile))

      # Should have some compile dependencies in the umbrella (if apps were found)
      if map.apps != [] do
        assert compile_deps != [],
               "Expected compile dependencies but found none. Apps: #{length(map.apps)}"

        # Verify structure
        for dep <- compile_deps do
          assert dep.weight == 1.0
          assert is_map(dep.metadata)
          assert dep.metadata.source == :mix_exs
        end
      else
        # If no apps found, this is an environment issue, not a test failure
        assert compile_deps == []
      end
    end
  end

  describe "metrics calculation" do
    test "dependency density is normalized", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      if map_size(map.metrics) > 0 do
        density = map.metrics.dependency_density

        # Density should be between 0 and 1
        assert is_float(density)
        assert density >= 0.0
        assert density <= 1.0
      end
    end

    test "average coupling is normalized", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      if map_size(map.metrics) > 0 do
        coupling = map.metrics.average_coupling

        # Average coupling should be a reasonable value
        assert is_float(coupling)
        assert coupling >= 0.0
      end
    end
  end

  describe "data flows" do
    test "data flows are extracted from data dependencies", _context do
      {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

      # Data flows should be a list
      assert is_list(map.data_flows)

      for flow <- map.data_flows do
        assert is_map(flow)
        assert Map.has_key?(flow, :source)
        assert Map.has_key?(flow, :target)
        assert Map.has_key?(flow, :flow_count)
        assert Map.has_key?(flow, :flow_types)

        assert is_atom(flow.source)
        assert is_atom(flow.target)
        assert is_integer(flow.flow_count)
        assert is_list(flow.flow_types)
      end
    end
  end

  describe "edge cases" do
    test "handles apps with no dependencies gracefully", _context do
      # Test with an app that might have no dependencies
      {:ok, deps} = CrossAppIntegrationMapper.get_app_dependencies(:prismatic_credo)

      # Should return empty list, not error
      assert is_list(deps)
    end

    test "handles impact analysis for orphan apps", _context do
      {:ok, report} = CrossAppIntegrationMapper.generate_health_report()

      for orphan <- report.orphan_apps do
        {:ok, impact} = CrossAppIntegrationMapper.analyze_impact(orphan)

        # Orphan apps should have 0 impact
        assert impact.total_affected == 0
        assert impact.risk_level == :low
      end
    end
  end
end
