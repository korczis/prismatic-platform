defmodule PrismaticCrisisIntelligence.HealthMonitorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.HealthMonitor

  @monitored_components [
    :intelligence_stream,
    :feed_aggregator,
    :source_coordinator,
    :crisis_predictor,
    :threat_correlator,
    :context_analyzer,
    :scenario_generator,
    :scenario_matcher,
    :scenario_evolution,
    :response_orchestrator,
    :briefing_generator,
    :alert_dispatcher,
    :crisis_system_bridge,
    :power_graph_integration,
    :academy_integration,
    :metrics_collector
  ]

  defp unique_name do
    :"test_health_monitor_#{System.unique_integer([:positive])}"
  end

  defp start_monitor(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    # Use a very long check interval so background checks don't interfere with tests
    check_interval = Keyword.get(opts, :check_interval_ms, 600_000)
    {:ok, pid} = HealthMonitor.start_link(name: name, check_interval_ms: check_interval)
    {pid, name}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = HealthMonitor.start_link(name: name, check_interval_ms: 600_000)
      assert Process.alive?(pid)
    end

    test "starts with custom name and is discoverable" do
      name = unique_name()
      {:ok, pid} = HealthMonitor.start_link(name: name, check_interval_ms: 600_000)
      assert Process.whereis(name) == pid
    end

    test "starts with custom check_interval_ms" do
      name = unique_name()
      {:ok, _pid} = HealthMonitor.start_link(name: name, check_interval_ms: 5_000)
      {:ok, status} = HealthMonitor.get_status(name)
      assert status.check_interval_ms == 5_000
    end

    test "returns error when name is already registered" do
      name = unique_name()
      {:ok, _pid} = HealthMonitor.start_link(name: name, check_interval_ms: 600_000)

      assert {:error, {:already_started, _}} =
               HealthMonitor.start_link(name: name, check_interval_ms: 600_000)
    end
  end

  describe "get_health/1 structure" do
    test "returns health map with all required keys" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert Map.has_key?(health, :overall_status)
      assert Map.has_key?(health, :healthy)
      assert Map.has_key?(health, :total)
      assert Map.has_key?(health, :health_percentage)
      assert Map.has_key?(health, :components)
      assert Map.has_key?(health, :uptime_seconds)
    end

    test "initial state has all components as :unknown" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      Enum.each(health.components, fn {_component_name, component} ->
        assert component.status == :unknown
      end)
    end

    test "initial health_percentage is 0.0" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert health.health_percentage == 0.0
      assert health.healthy == 0
    end

    test "total equals 16 monitored components" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert health.total == 16
    end

    test "overall_status is :unknown when all components are unknown" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert health.overall_status == :unknown
    end

    test "uptime_seconds is non-negative" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert health.uptime_seconds >= 0
    end
  end

  describe "16 components monitored" do
    test "monitors exactly 16 components" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert map_size(health.components) == 16
    end

    test "all expected component names are present" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      Enum.each(@monitored_components, fn component_name ->
        assert Map.has_key?(health.components, component_name),
               "Expected component #{inspect(component_name)} to be monitored"
      end)
    end
  end

  describe "check_component/2" do
    test "returns health for a known component" do
      {_pid, name} = start_monitor()

      {:ok, component} = HealthMonitor.check_component(name, :feed_aggregator)

      assert component.name == :feed_aggregator
      assert component.status in [:healthy, :unknown, :degraded, :unhealthy]
      assert %DateTime{} = component.last_check
    end

    test "returns {:error, :unknown_component} for unknown component" do
      {_pid, name} = start_monitor()

      assert {:error, :unknown_component} =
               HealthMonitor.check_component(name, :nonexistent_component)
    end

    test "component without a running process gets non-healthy status" do
      {_pid, name} = start_monitor()

      # None of the crisis intelligence modules are actually running in test,
      # so checking any component should result in a non-healthy status
      {:ok, component} = HealthMonitor.check_component(name, :crisis_predictor)

      # First failure transitions from unknown -> unknown (1 failure)
      assert component.status == :unknown
      assert component.consecutive_failures == 1
    end

    test "consecutive failures increment on repeated checks" do
      {_pid, name} = start_monitor()

      # Check the same component multiple times (no process running)
      {:ok, c1} = HealthMonitor.check_component(name, :threat_correlator)
      assert c1.consecutive_failures == 1
      assert c1.status == :unknown

      {:ok, c2} = HealthMonitor.check_component(name, :threat_correlator)
      assert c2.consecutive_failures == 2
      assert c2.status == :degraded

      {:ok, c3} = HealthMonitor.check_component(name, :threat_correlator)
      assert c3.consecutive_failures == 3
      assert c3.status == :degraded

      {:ok, c4} = HealthMonitor.check_component(name, :threat_correlator)
      assert c4.consecutive_failures == 4
      assert c4.status == :degraded

      {:ok, c5} = HealthMonitor.check_component(name, :threat_correlator)
      assert c5.consecutive_failures == 5
      assert c5.status == :unhealthy
    end

    test "checking each known component succeeds" do
      {_pid, name} = start_monitor()

      Enum.each(@monitored_components, fn component_name ->
        assert {:ok, _component} = HealthMonitor.check_component(name, component_name)
      end)
    end
  end

  describe "get_status/1" do
    test "returns status map with correct structure" do
      {_pid, name} = start_monitor()

      {:ok, status} = HealthMonitor.get_status(name)

      assert Map.has_key?(status, :component_count)
      assert Map.has_key?(status, :check_interval_ms)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "component_count is 16" do
      {_pid, name} = start_monitor()

      {:ok, status} = HealthMonitor.get_status(name)

      assert status.component_count == 16
    end

    test "check_interval_ms reflects configured value" do
      {_pid, name} = start_monitor(check_interval_ms: 15_000)

      {:ok, status} = HealthMonitor.get_status(name)

      assert status.check_interval_ms == 15_000
    end

    test "uptime_seconds is non-negative" do
      {_pid, name} = start_monitor()

      {:ok, status} = HealthMonitor.get_status(name)

      assert status.uptime_seconds >= 0
    end
  end

  describe "health state transitions" do
    test "component transitions to :healthy when process is alive" do
      {_pid, name} = start_monitor()

      # Register a dummy process under the module name that metrics_collector maps to
      # PrismaticCrisisIntelligence.MetricsCollector
      dummy_name = PrismaticCrisisIntelligence.MetricsCollector

      # Only run this test if the name is not already taken
      if Process.whereis(dummy_name) == nil do
        dummy_pid =
          spawn(fn ->
            Process.register(self(), dummy_name)
            # Keep alive long enough for the check
            Process.sleep(10_000)
          end)

        # Wait for registration
        Process.sleep(10)

        {:ok, component} = HealthMonitor.check_component(name, :metrics_collector)

        assert component.status == :healthy
        assert component.consecutive_failures == 0

        # Cleanup
        Process.exit(dummy_pid, :kill)
      end
    end

    test "overall status is :degraded when any component is :unhealthy" do
      {_pid, name} = start_monitor()

      # Drive one component to :unhealthy (5 consecutive failures)
      for _i <- 1..5 do
        HealthMonitor.check_component(name, :scenario_evolution)
      end

      {:ok, health} = HealthMonitor.get_health(name)

      # At least one component is unhealthy, so overall should be :degraded
      assert health.overall_status == :degraded
    end

    test "overall status is :partial with mixed health states" do
      {_pid, name} = start_monitor()

      # Check one component once (goes to :unknown with 1 failure)
      # Check another twice (goes to :degraded with 2 failures)
      # This creates a mix of :unknown statuses with different failure counts
      # but they're all :unknown or :degraded, not :healthy, not all :unknown
      HealthMonitor.check_component(name, :feed_aggregator)
      HealthMonitor.check_component(name, :crisis_predictor)
      HealthMonitor.check_component(name, :crisis_predictor)

      {:ok, health} = HealthMonitor.get_health(name)

      # Some are :unknown (initial), some are :unknown (1 failure), one is :degraded
      # Not all :unknown (crisis_predictor is :degraded), not all :healthy, no :unhealthy
      assert health.overall_status == :partial
    end
  end

  describe "health percentage calculation" do
    test "0% when no components are healthy" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      assert health.health_percentage == 0.0
    end

    test "percentage reflects ratio of healthy components" do
      {_pid, name} = start_monitor()

      # We can't easily make components healthy in isolation without real processes,
      # but we can verify the formula: healthy_count / total * 100
      {:ok, health} = HealthMonitor.get_health(name)

      expected = Float.round(health.healthy / health.total * 100, 1)
      assert health.health_percentage == expected
    end
  end

  describe "component health structure" do
    test "each component has required fields" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      Enum.each(health.components, fn {_name, component} ->
        assert Map.has_key?(component, :name)
        assert Map.has_key?(component, :status)
        assert Map.has_key?(component, :last_check)
        assert Map.has_key?(component, :consecutive_failures)
        assert Map.has_key?(component, :details)
      end)
    end

    test "initial component has nil last_check and zero failures" do
      {_pid, name} = start_monitor()

      {:ok, health} = HealthMonitor.get_health(name)

      component = health.components[:intelligence_stream]
      assert component.last_check == nil
      assert component.consecutive_failures == 0
      assert component.details == %{}
    end

    test "after check, last_check is populated with DateTime" do
      {_pid, name} = start_monitor()

      {:ok, component} = HealthMonitor.check_component(name, :alert_dispatcher)

      assert %DateTime{} = component.last_check
    end
  end

  describe "edge cases" do
    test "checking component that has no running process" do
      {_pid, name} = start_monitor()

      # All crisis intelligence processes are not running in test environment
      {:ok, component} = HealthMonitor.check_component(name, :briefing_generator)

      refute component.status == :healthy
      assert component.consecutive_failures >= 1
    end

    test "multiple monitors can run independently" do
      {_pid, name1} = start_monitor()
      {_pid, name2} = start_monitor()

      # Check component on one monitor, verify other is unaffected
      HealthMonitor.check_component(name1, :feed_aggregator)

      {:ok, health1} = HealthMonitor.get_health(name1)
      {:ok, health2} = HealthMonitor.get_health(name2)

      # name1's feed_aggregator was checked (last_check is set)
      assert health1.components[:feed_aggregator].last_check != nil
      # name2's feed_aggregator was not checked
      assert health2.components[:feed_aggregator].last_check == nil
    end
  end
end
