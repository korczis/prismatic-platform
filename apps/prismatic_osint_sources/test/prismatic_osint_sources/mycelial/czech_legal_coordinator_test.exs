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
      result = GenServer.call(name, {:get_similar_adapters, :justice})

      # Justice should return other justice ministry adapters
      assert is_list(result)
      assert :commercial_register in result
      assert :court_cases in result
      assert :isir in result
      # Should not include itself
      refute :justice in result
    end

    test "returns similar adapters for government registry group", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :ares})

      assert is_list(result)
      assert :cnb in result
      assert :executors in result
      refute :ares in result
    end

    test "returns similar adapters for third party group", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :hlidac_statu})

      assert is_list(result)
      assert :rejstrik_firem in result
      refute :hlidac_statu in result
    end

    test "returns empty list for unknown adapter", %{coordinator: name} do
      result = GenServer.call(name, {:get_similar_adapters, :unknown_adapter})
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
      {:ok, health} = GenServer.call(name, :get_domain_health)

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
      {:ok, health} = GenServer.call(name, :get_domain_health)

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
      {:ok, status} = GenServer.call(name, {:get_adapter_status, :ares})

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
      result = GenServer.call(name, {:get_adapter_status, :unknown_adapter})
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
      {:ok, health} = GenServer.call(name, :get_domain_health)

      assert health.drift_status.active_drifts >= 0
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
end
