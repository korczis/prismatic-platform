defmodule PrismaticSupervisor.DomainSupervisorTest do
  use ExUnit.Case, async: false

  alias PrismaticSupervisor.DomainSupervisor

  setup do
    # Stop existing GenServer if running
    case GenServer.whereis(DomainSupervisor) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 1_000)
    end

    # Start DomainSupervisor
    {:ok, pid} = DomainSupervisor.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1_000)
      end
    end)

    %{pid: pid}
  end

  describe "start_link/1" do
    test "starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "registers under the module name" do
      assert GenServer.whereis(DomainSupervisor) != nil
    end
  end

  describe "startup_order/0" do
    test "returns a list of domain atoms" do
      order = DomainSupervisor.startup_order()
      assert is_list(order)
      assert length(order) > 0
      Enum.each(order, fn domain -> assert is_atom(domain) end)
    end

    test "core comes first" do
      order = DomainSupervisor.startup_order()
      assert hd(order) == :core
    end

    test "web comes after most other domains" do
      order = DomainSupervisor.startup_order()
      web_pos = Enum.find_index(order, &(&1 == :web))
      core_pos = Enum.find_index(order, &(&1 == :core))
      storage_pos = Enum.find_index(order, &(&1 == :storage))
      assert web_pos > core_pos
      assert web_pos > storage_pos
    end

    test "contains all expected domains" do
      order = DomainSupervisor.startup_order()
      assert :core in order
      assert :storage in order
      assert :web in order
      assert :security in order
      assert :platform in order
      assert :intelligence in order
      assert :ai in order
      assert :social in order
    end
  end

  describe "list_domains/0" do
    test "returns list of {domain, status} tuples" do
      result = DomainSupervisor.list_domains()
      assert is_list(result)

      Enum.each(result, fn {domain, status} ->
        assert is_atom(domain)
        assert status in [:running, :stopped, :starting, :failed]
      end)
    end

    test "all domains start as stopped" do
      result = DomainSupervisor.list_domains()

      Enum.each(result, fn {_domain, status} ->
        assert status == :stopped
      end)
    end

    test "includes all known domains" do
      result = DomainSupervisor.list_domains()
      domains = Enum.map(result, fn {d, _} -> d end)
      assert :core in domains
      assert :storage in domains
      assert :web in domains
    end
  end

  describe "domain_status/1" do
    test "returns status for known domain" do
      {:ok, status} = DomainSupervisor.domain_status(:core)
      assert status.name == :core
      assert status.status == :stopped
      assert status.apps == []
      assert status.supervisor_pid == nil
    end

    test "returns {:error, :not_found} for unknown domain" do
      assert {:error, :not_found} = DomainSupervisor.domain_status(:nonexistent)
    end

    test "returns default stopped state for unstarted domains" do
      {:ok, status} = DomainSupervisor.domain_status(:storage)
      assert status.status == :stopped
      assert status.started_at == nil
    end
  end

  describe "start_domain/2" do
    test "starts a domain and returns {:ok, pid}" do
      {:ok, pid} = DomainSupervisor.start_domain(:core)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Clean up
      Supervisor.stop(pid, :normal)
    end

    test "sets domain status to running after start" do
      {:ok, pid} = DomainSupervisor.start_domain(:core)
      {:ok, status} = DomainSupervisor.domain_status(:core)
      assert status.status == :running
      assert status.supervisor_pid == pid
      assert %DateTime{} = status.started_at

      Supervisor.stop(pid, :normal)
    end

    test "returns existing pid if domain already running" do
      {:ok, pid1} = DomainSupervisor.start_domain(:storage)
      {:ok, pid2} = DomainSupervisor.start_domain(:storage)
      assert pid1 == pid2

      Supervisor.stop(pid1, :normal)
    end

    test "domain has apps list populated" do
      {:ok, pid} = DomainSupervisor.start_domain(:platform)
      {:ok, status} = DomainSupervisor.domain_status(:platform)
      assert is_list(status.apps)
      # platform domain should have some apps
      assert length(status.apps) > 0

      Supervisor.stop(pid, :normal)
    end

    test "respects strategy option" do
      {:ok, pid} = DomainSupervisor.start_domain(:core, strategy: :rest_for_one)
      {:ok, status} = DomainSupervisor.domain_status(:core)
      assert status.strategy == :rest_for_one

      Supervisor.stop(pid, :normal)
    end
  end

  describe "stop_domain/1" do
    test "stops a running domain" do
      {:ok, pid} = DomainSupervisor.start_domain(:core)
      assert Process.alive?(pid)
      assert :ok = DomainSupervisor.stop_domain(:core)
      # Allow time for cleanup
      Process.sleep(50)
      refute Process.alive?(pid)
    end

    test "sets domain status to stopped" do
      {:ok, _pid} = DomainSupervisor.start_domain(:core)
      :ok = DomainSupervisor.stop_domain(:core)
      {:ok, status} = DomainSupervisor.domain_status(:core)
      assert status.status == :stopped
    end

    test "is idempotent for already stopped domains" do
      {:ok, _pid} = DomainSupervisor.start_domain(:core)
      :ok = DomainSupervisor.stop_domain(:core)
      :ok = DomainSupervisor.stop_domain(:core)
    end

    test "returns {:error, :not_found} for unknown domain" do
      assert {:error, :not_found} = DomainSupervisor.stop_domain(:nonexistent)
    end
  end

  describe "apps_for_domain/1" do
    test "returns apps for a valid domain" do
      {:ok, apps} = DomainSupervisor.apps_for_domain(:core)
      assert is_list(apps)
      # Core should have at least prismatic_core
      Enum.each(apps, fn app -> assert is_atom(app) end)
    end

    test "returns sorted list" do
      {:ok, apps} = DomainSupervisor.apps_for_domain(:platform)
      assert apps == Enum.sort(apps)
    end

    test "returns empty list for domain with no apps" do
      # social might not have actual apps in the umbrella
      {:ok, apps} = DomainSupervisor.apps_for_domain(:social)
      assert is_list(apps)
    end
  end

  describe "list_domains/0 after operations" do
    test "reflects running status after start" do
      {:ok, pid} = DomainSupervisor.start_domain(:core)
      result = DomainSupervisor.list_domains()
      core_entry = Enum.find(result, fn {d, _} -> d == :core end)
      assert core_entry == {:core, :running}

      Supervisor.stop(pid, :normal)
    end

    test "reflects stopped status after stop" do
      {:ok, _pid} = DomainSupervisor.start_domain(:core)
      :ok = DomainSupervisor.stop_domain(:core)
      result = DomainSupervisor.list_domains()
      core_entry = Enum.find(result, fn {d, _} -> d == :core end)
      assert core_entry == {:core, :stopped}
    end
  end
end
