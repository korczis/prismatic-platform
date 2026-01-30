defmodule PrismaticPerimeter.SandboxTest do
  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Sandbox
  alias PrismaticPerimeter.Sandbox.NetworkIsolation
  alias PrismaticPerimeter.Sandbox.ResourceMonitor

  describe "PrismaticPerimeter.Sandbox" do
    test "initialization returns valid status" do
      # Test that initialize returns proper structure without GenServer
      result = Sandbox.initialize()
      assert {:ok, status} = result
      assert status.active == true
      assert status.network_isolated == true
      assert status.resource_monitored == true
    end

    test "verify_discovery_allowed accepts valid domains" do
      assert :ok = Sandbox.verify_discovery_allowed("example.com", :standard)
      assert :ok = Sandbox.verify_discovery_allowed("test.org", :deep)
      assert :ok = Sandbox.verify_discovery_allowed("security.io", :shallow)
    end

    test "verify_discovery_allowed rejects internal domains" do
      assert {:error, :internal_domain_blocked} = Sandbox.verify_discovery_allowed("localhost", :standard)
      assert {:error, :internal_domain_blocked} = Sandbox.verify_discovery_allowed("127.0.0.1", :standard)
      assert {:error, :internal_domain_blocked} = Sandbox.verify_discovery_allowed("10.0.0.1", :standard)
      assert {:error, :internal_domain_blocked} = Sandbox.verify_discovery_allowed("192.168.1.1", :standard)
      assert {:error, :internal_domain_blocked} = Sandbox.verify_discovery_allowed("test.local", :standard)
    end

    test "verify_discovery_allowed rejects invalid depth" do
      assert {:error, {:invalid_depth, :invalid}} = Sandbox.verify_discovery_allowed("example.com", :invalid)
    end

    test "report_isolation_status returns expected structure" do
      status = Sandbox.report_isolation_status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :network)
      assert Map.has_key?(status, :resources)
      assert Map.has_key?(status, :operations)
      assert Map.has_key?(status, :violations)
      assert status.easm_compliance == true
    end

    test "get_configuration returns EASM-specific config" do
      config = Sandbox.get_configuration()

      assert config.easm_mode == true
      assert config.network_isolation_enabled == true
      assert config.resource_monitoring_enabled == true
      assert config.ct_log_access == :whitelisted
      assert config.osint_api_access == :whitelisted
    end

    test "set_isolation_level accepts valid levels" do
      assert :ok = Sandbox.set_isolation_level(:strict)
      assert :ok = Sandbox.set_isolation_level(:standard)
      assert :ok = Sandbox.set_isolation_level(:permissive)
    end

    test "set_isolation_level rejects invalid levels" do
      assert {:error, _} = Sandbox.set_isolation_level(:invalid)
      assert {:error, _} = Sandbox.set_isolation_level(:unknown)
    end
  end

  describe "PrismaticPerimeter.Sandbox.NetworkIsolation" do
    test "get_status returns expected structure without GenServer" do
      status = NetworkIsolation.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :isolation_active)
      assert Map.has_key?(status, :mode)
      assert Map.has_key?(status, :whitelist_count)
    end

    test "test_isolation returns :isolated without GenServer" do
      assert :isolated = NetworkIsolation.test_isolation()
    end

    test "is_host_allowed? checks against static whitelist" do
      # CT log hosts should be allowed
      assert NetworkIsolation.is_host_allowed?("crt.sh")
      assert NetworkIsolation.is_host_allowed?("ct.googleapis.com")

      # OSINT API hosts should be allowed
      assert NetworkIsolation.is_host_allowed?("api.shodan.io")
      assert NetworkIsolation.is_host_allowed?("api.virustotal.com")

      # DNS resolvers should be allowed
      assert NetworkIsolation.is_host_allowed?("8.8.8.8")
      assert NetworkIsolation.is_host_allowed?("1.1.1.1")

      # System hosts should be allowed
      assert NetworkIsolation.is_host_allowed?("localhost")
      assert NetworkIsolation.is_host_allowed?("127.0.0.1")
    end

    test "is_ct_log_allowed? validates CT log endpoints" do
      assert NetworkIsolation.is_ct_log_allowed?("crt.sh")
      assert NetworkIsolation.is_ct_log_allowed?("ct.googleapis.com")
      assert NetworkIsolation.is_ct_log_allowed?("ct.cloudflare.com")

      refute NetworkIsolation.is_ct_log_allowed?("malicious.com")
      refute NetworkIsolation.is_ct_log_allowed?("random.endpoint.io")
    end

    test "is_osint_api_allowed? validates OSINT endpoints" do
      assert NetworkIsolation.is_osint_api_allowed?("api.shodan.io")
      assert NetworkIsolation.is_osint_api_allowed?("viewdns.info")
      assert NetworkIsolation.is_osint_api_allowed?("api.virustotal.com")

      refute NetworkIsolation.is_osint_api_allowed?("random-api.com")
      refute NetworkIsolation.is_osint_api_allowed?("malware.example.net")
    end
  end

  describe "PrismaticPerimeter.Sandbox.ResourceMonitor" do
    test "get_status returns expected structure without GenServer" do
      status = ResourceMonitor.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :monitoring_active)
      assert Map.has_key?(status, :memory_usage_mb)
      assert Map.has_key?(status, :memory_limit_mb)
      assert Map.has_key?(status, :within_limits)
    end

    test "test_monitoring returns :monitoring without GenServer" do
      assert :monitoring = ResourceMonitor.test_monitoring()
    end

    test "check_limits returns :ok without GenServer" do
      assert :ok = ResourceMonitor.check_limits()
    end

    test "get_limits returns default limits" do
      limits = ResourceMonitor.get_limits()

      assert limits.max_memory_mb == 512
      assert limits.max_cpu_percent == 80
      assert limits.max_operations == 1000
      assert limits.max_execution_time_seconds == 300
    end

    test "get_metrics returns expected structure" do
      metrics = ResourceMonitor.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :memory)
      assert Map.has_key?(metrics, :cpu)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :timestamp)
    end

    test "track_operation is safe to call without GenServer" do
      assert :ok = ResourceMonitor.track_operation("test-op-1", :started)
      assert :ok = ResourceMonitor.track_operation("test-op-1", {:completed, 1000})
      assert :ok = ResourceMonitor.track_operation("test-op-2", {:error, "test error"})
      assert :ok = ResourceMonitor.track_operation("test-op-3", :timeout)
    end
  end

  describe "PrismaticPerimeter.Sandbox.Supervisor" do
    test "child_spec is available" do
      spec = PrismaticPerimeter.Sandbox.Supervisor.child_spec([])
      assert spec.id == PrismaticPerimeter.Sandbox.Supervisor
      assert spec.start == {PrismaticPerimeter.Sandbox.Supervisor, :start_link, [[]]}
    end
  end

  describe "with_isolated_discovery/2" do
    test "executes function and returns result" do
      result = Sandbox.with_isolated_discovery(fn -> {:ok, "test_result"} end)
      assert {:ok, {:ok, "test_result"}} = result
    end

    test "handles timeout option" do
      result = Sandbox.with_isolated_discovery(
        fn -> {:ok, "fast"} end,
        timeout: 5000
      )
      assert {:ok, {:ok, "fast"}} = result
    end

    test "returns timeout error when function exceeds timeout" do
      result = Sandbox.with_isolated_discovery(
        fn ->
          Process.sleep(200)
          {:ok, "slow"}
        end,
        timeout: 50
      )
      assert {:error, :timeout} = result
    end

    test "handles function errors" do
      result = Sandbox.with_isolated_discovery(fn -> raise "test error" end)
      assert {:error, {:execution_error, _}} = result
    end
  end
end
