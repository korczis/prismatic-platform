defmodule PrismaticOsintSources.Mycelial.CzechLegalCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Mycelial.CzechLegalCoordinator

  describe "start_link/1" do
    test "starts the coordinator GenServer" do
      # Use a unique name for this test to avoid conflicts
      name = :"test_coordinator_#{:rand.uniform(100_000)}"

      assert {:ok, pid} =
               GenServer.start_link(CzechLegalCoordinator, [], name: name)

      assert Process.alive?(pid)

      # Cleanup
      GenServer.stop(pid)
    end
  end

  describe "get_similar_adapters/1" do
    setup do
      name = :"test_coordinator_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, coordinator: name}
    end

    test "returns similar adapters for justice ministry group", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :justice}, 5_000)

      # Justice should return other justice ministry adapters
      assert is_list(result)
      assert :commercial_register in result
      assert :court_cases in result
      assert :isir in result
      # Should not include itself
      refute :justice in result
    end

    test "returns similar adapters for government registry group", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :ares}, 5_000)

      assert is_list(result)
      assert :cnb in result
      assert :executors in result
      refute :ares in result
    end

    test "returns similar adapters for third party group", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :hlidac_statu}, 5_000)

      assert is_list(result)
      assert :rejstrik_firem in result
      refute :hlidac_statu in result
    end

    test "returns empty list for unknown adapter", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :unknown_adapter}, 5_000)
      assert result == []
    end
  end

  describe "get_domain_health/0" do
    setup do
      name = :"test_coordinator_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, coordinator: name}
    end

    test "returns health report structure", %{coordinator: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.domain == :czech_legal
      assert health.overall_health in [:healthy, :degraded, :unhealthy]
      assert is_float(health.health_score)
      assert health.health_score >= 0.0 and health.health_score <= 1.0
      assert is_map(health.adapters)
      assert is_map(health.drift_status)
      assert is_map(health.propagation_status)
      assert %DateTime{} = health.last_updated
    end

    test "includes all configured adapters in health report", %{coordinator: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      expected_adapters = [
        :ares,
        :isir,
        :justice,
        :commercial_register,
        :court_cases,
        :executors,
        :cnb,
        :hlidac_statu,
        :rejstrik_firem
      ]

      for adapter <- expected_adapters do
        assert Map.has_key?(health.adapters, adapter),
               "Missing adapter: #{adapter}"
      end
    end
  end

  describe "get_adapter_status/1" do
    setup do
      name = :"test_coordinator_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, coordinator: name}
    end

    test "returns adapter status for valid adapter", %{coordinator: name} do
      {:ok, status} = GenServer.call(name, {:get_adapter_status, :ares}, 5_000)

      assert is_map(status)
      assert Map.has_key?(status, :config)
      assert Map.has_key?(status, :health)
      assert Map.has_key?(status, :health_score)
      assert Map.has_key?(status, :last_check)
      assert Map.has_key?(status, :issues)
      assert Map.has_key?(status, :drift_status)
      assert Map.has_key?(status, :metrics)
    end

    test "returns error for unknown adapter", %{coordinator: name} do
      result = GenServer.call(name, {:get_adapter_status, :unknown_adapter}, 5_000)
      assert result == {:error, :not_found}
    end
  end

  describe "record_drift/3" do
    setup do
      name = :"test_coordinator_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, coordinator: name}
    end

    test "records drift event for adapter", %{coordinator: name} do
      # Record a drift
      :ok =
        GenServer.cast(
          name,
          {:record_drift, :justice, :html_structure_change, %{selector: ".new-class"}}
        )

      # Give it time to process
      Process.sleep(50)

      # Check the health report shows drift
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.drift_status.active_drifts >= 0
    end
  end

  describe "check_adapter_health regression (production CaseClauseError)" do
    # Regression: CzechLegalCoordinator crashed every 5min with CaseClauseError
    # because check_adapter_health/2 didn't handle {:ok, _} from health_check/0

    test "health check tolerates adapters returning {:ok, :ok}" do
      # The health check runs internally via :health_check timer.
      # We verify indirectly: start coordinator, wait for health check, confirm no crash.
      name = :"test_health_regression_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      # The coordinator schedules health checks on init. Wait for first check.
      Process.sleep(200)

      # If the fix works, the process is still alive after health check
      assert Process.alive?(pid), "Coordinator crashed during health check (regression)"

      # Verify health report is accessible (proves health check completed)
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)
      assert health.domain == :czech_legal
      assert is_map(health.adapters)

      GenServer.stop(pid)
    end
  end

  describe "propagate_fix/3" do
    setup do
      name = :"test_coordinator_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, coordinator: name}
    end

    test "propagates selector fix to similar adapters", %{coordinator: name} do
      fix_data = %{
        old_selector: ".nazev",
        new_selector: ".nazev-subjektu"
      }

      {:ok, result} =
        GenServer.call(name, {:propagate_fix, :justice, :selector_update, fix_data}, 10_000)

      assert is_integer(result.successful)
      assert is_integer(result.failed)
      assert is_list(result.results)

      # Should have tried to propagate to similar adapters
      assert result.successful + result.failed > 0
    end
  end

  describe "adapter source URLs (GitLab #2124)" do
    # infosoud.justice.cz answers 301 to infosoud.gov.cz/InfoSoud (captured
    # 2026-10-18); the health report named the dead host.
    test "the court-cases adapter names the host InfoSoud answers from" do
      name = :"test_coordinator_urls_#{System.unique_integer([:positive])}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      assert {:ok, %{config: config}} = GenServer.call(name, {:get_adapter_status, :court_cases})
      assert config.source_url == "https://infosoud.gov.cz/InfoSoud"
    end

    # CourtCases.health_check/0 got a 200 from the app shell the dead host
    # redirects to, so the domain health report graded an adapter that reads
    # nothing as :healthy with score 1.0.
    test "the court-cases adapter is reported unhealthy because its results are unread" do
      name = :"test_coordinator_health_#{System.unique_integer([:positive])}"
      {:ok, pid} = GenServer.start_link(CzechLegalCoordinator, [], name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      assert {:ok, %{config: config}} = GenServer.call(name, {:get_adapter_status, :court_cases})
      health = CzechLegalCoordinator.check_adapter_health(:court_cases, config)

      assert health.health == :unhealthy
      assert [issue] = health.issues
      assert issue =~ "results are not read"
      assert health.health_score < 1.0
    end

    # Positive control: the general path still runs for an entry without
    # `results_unread` (an unloadable module, so nothing is requested).
    test "an adapter without results_unread goes through the general check" do
      health = CzechLegalCoordinator.check_adapter_health(:x, %{module: :no_such_adapter})

      assert health.issues == ["module not loaded"]
    end
  end

  doctest CzechLegalCoordinator, only: [check_adapter_health: 2]
end
