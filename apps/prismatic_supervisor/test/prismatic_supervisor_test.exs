defmodule PrismaticSupervisorTest do
  use ExUnit.Case, async: false

  alias PrismaticSupervisor.AppRegistry
  alias PrismaticSupervisor.DomainSupervisor
  alias PrismaticSupervisor.HealthMonitor

  setup do
    # Ensure GenServers are started for facade tests
    for mod <- [AppRegistry, DomainSupervisor, HealthMonitor] do
      case GenServer.whereis(mod) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1_000)
      end
    end

    # Clean up ETS table
    case :ets.info(:prismatic_supervisor_registry) do
      :undefined -> :ok
      _info -> :ets.delete_all_objects(:prismatic_supervisor_registry)
    end

    {:ok, registry_pid} = AppRegistry.start_link([])
    {:ok, domain_pid} = DomainSupervisor.start_link([])
    {:ok, health_pid} = HealthMonitor.start_link(enabled: false)

    on_exit(fn ->
      for {_mod, pid} <- [
            {AppRegistry, registry_pid},
            {DomainSupervisor, domain_pid},
            {HealthMonitor, health_pid}
          ] do
        if Process.alive?(pid) do
          GenServer.stop(pid, :normal, 1_000)
        end
      end

      case :ets.info(:prismatic_supervisor_registry) do
        :undefined -> :ok
        _info -> :ets.delete_all_objects(:prismatic_supervisor_registry)
      end
    end)

    %{
      registry_pid: registry_pid,
      domain_pid: domain_pid,
      health_pid: health_pid
    }
  end

  describe "status/0" do
    test "returns platform status map" do
      status = PrismaticSupervisor.status()
      assert is_map(status)
      assert Map.has_key?(status, :apps_registered)
      assert Map.has_key?(status, :domains)
      assert Map.has_key?(status, :health_summary)
      assert Map.has_key?(status, :started_at)
    end

    test "apps_registered reflects registry count" do
      status = PrismaticSupervisor.status()
      assert status.apps_registered == 0

      :ok = PrismaticSupervisor.register_app(:test_app, %{domain: :core})
      status2 = PrismaticSupervisor.status()
      assert status2.apps_registered == 1
    end

    test "domains lists all known domains" do
      status = PrismaticSupervisor.status()
      assert is_list(status.domains)
      assert length(status.domains) > 0
    end

    test "health_summary has expected keys" do
      status = PrismaticSupervisor.status()
      assert Map.has_key?(status.health_summary, :total)
      assert Map.has_key?(status.health_summary, :healthy)
    end

    test "started_at is a DateTime" do
      status = PrismaticSupervisor.status()
      assert %DateTime{} = status.started_at
    end
  end

  describe "health/0" do
    test "returns health grouped by status" do
      result = PrismaticSupervisor.health()
      assert Map.has_key?(result, :healthy)
      assert Map.has_key?(result, :unhealthy)
      assert Map.has_key?(result, :degraded)
      assert Map.has_key?(result, :unknown)
      assert Map.has_key?(result, :summary)
    end

    test "healthy apps are sorted" do
      result = PrismaticSupervisor.health()
      assert result.healthy == Enum.sort(result.healthy)
    end

    test "unhealthy apps are sorted" do
      result = PrismaticSupervisor.health()
      assert result.unhealthy == Enum.sort(result.unhealthy)
    end

    test "summary matches HealthMonitor.summary/0" do
      result = PrismaticSupervisor.health()
      direct_summary = HealthMonitor.summary()
      assert result.summary == direct_summary
    end
  end

  describe "list_domains/0" do
    test "returns list of {domain, status} tuples" do
      result = PrismaticSupervisor.list_domains()
      assert is_list(result)

      Enum.each(result, fn {domain, status} ->
        assert is_atom(domain)
        assert status in [:running, :stopped, :starting, :failed]
      end)
    end

    test "delegates to DomainSupervisor" do
      assert PrismaticSupervisor.list_domains() == DomainSupervisor.list_domains()
    end
  end

  describe "get_domain/1" do
    test "returns domain status for known domain" do
      {:ok, status} = PrismaticSupervisor.get_domain(:core)
      assert status.name == :core
    end

    test "returns {:error, :not_found} for unknown domain" do
      assert {:error, :not_found} = PrismaticSupervisor.get_domain(:nonexistent)
    end
  end

  describe "discover/0" do
    test "returns {:ok, apps}" do
      {:ok, apps} = PrismaticSupervisor.discover()
      assert is_list(apps)
      assert length(apps) > 0
    end

    test "apps have required fields" do
      {:ok, apps} = PrismaticSupervisor.discover()

      Enum.each(apps, fn app ->
        assert is_atom(app.name)
        assert is_atom(app.domain)
        assert is_binary(app.path)
        assert is_list(app.dependencies)
      end)
    end
  end

  describe "startup_order/0" do
    test "returns result from the real umbrella graph" do
      result = PrismaticSupervisor.startup_order()

      case result do
        {:ok, order} ->
          assert is_list(order)
          assert length(order) > 0
          Enum.each(order, fn app -> assert is_atom(app) end)

        {:error, {:cycle_detected, remaining}} ->
          # The real umbrella may have dependency cycles
          assert is_list(remaining)
          assert length(remaining) > 0
          Enum.each(remaining, fn app -> assert is_atom(app) end)
      end
    end
  end

  describe "detect_cycles/0" do
    test "returns valid cycle detection result" do
      result = PrismaticSupervisor.detect_cycles()

      case result do
        :no_cycles ->
          assert true

        {:cycles, cycles} ->
          # The real umbrella has known cycles (e.g., prismatic <-> prismatic_agents)
          assert is_list(cycles)
          assert length(cycles) > 0

          Enum.each(cycles, fn cycle ->
            assert is_list(cycle)
            Enum.each(cycle, fn node -> assert is_atom(node) end)
          end)
      end
    end
  end

  describe "register_app/2" do
    test "registers an app" do
      assert :ok = PrismaticSupervisor.register_app(:test_app, %{domain: :core})
      assert {:ok, meta} = PrismaticSupervisor.lookup_app(:test_app)
      assert meta.domain == :core
    end

    test "accepts default empty metadata" do
      assert :ok = PrismaticSupervisor.register_app(:test_app)
      assert {:ok, _meta} = PrismaticSupervisor.lookup_app(:test_app)
    end
  end

  describe "lookup_app/1" do
    test "returns {:ok, metadata} for registered app" do
      :ok = PrismaticSupervisor.register_app(:test_app, %{domain: :web})
      assert {:ok, meta} = PrismaticSupervisor.lookup_app(:test_app)
      assert meta.domain == :web
    end

    test "returns {:error, :not_found} for unregistered app" do
      assert {:error, :not_found} = PrismaticSupervisor.lookup_app(:nonexistent)
    end
  end

  describe "domain_summary/0" do
    test "returns list of {domain, count} tuples" do
      summary = PrismaticSupervisor.domain_summary()
      assert is_list(summary)

      Enum.each(summary, fn {domain, count} ->
        assert is_atom(domain)
        assert is_integer(count)
        assert count > 0
      end)
    end

    test "results are sorted by domain" do
      summary = PrismaticSupervisor.domain_summary()
      domains = Enum.map(summary, fn {d, _} -> d end)
      assert domains == Enum.sort(domains)
    end
  end
end
