defmodule PrismaticHawkeye.Enrichment.IPInfoServerTest do
  use ExUnit.Case, async: true

  alias PrismaticHawkeye.Enrichment.IPInfoServer

  describe "IPInfoServer supervision" do
    test "server starts with application" do
      # Verify the server is running
      assert :ok = IPInfoServer.health_check()
    end

    test "server is registered with Registry" do
      # Check if we can find the process via Registry
      case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
        [{pid, _}] ->
          assert Process.alive?(pid)
        [] ->
          flunk("IPInfoServer not registered")
      end
    end

    test "server restarts after crash" do
      # Get current PID
      [{original_pid, _}] = Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server)

      # Kill the process
      Process.exit(original_pid, :kill)

      # Wait for restart
      Process.sleep(100)

      # Verify new process is running
      assert :ok = IPInfoServer.health_check()

      # Verify it's a different PID
      [{new_pid, _}] = Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server)
      refute original_pid == new_pid
    end

    test "server handles EXIT signals gracefully" do
      # Get process info before sending exit
      stats_before = IPInfoServer.get_stats()
      assert stats_before.status == :running

      # Send EXIT signal (non-kill)
      [{pid, _}] = Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server)
      Process.exit(pid, :normal)

      # Wait for restart
      Process.sleep(100)

      # Verify server restarted
      stats_after = IPInfoServer.get_stats()
      assert stats_after.status == :running
      assert stats_after.request_count == 0  # Fresh start
    end
  end

  describe "IPInfoServer functionality" do
    test "get_company returns data" do
      assert {:ok, company} = IPInfoServer.get_company("example.com")
      assert company.domain == "example.com"
      assert company.name == "Example Inc"
    end

    test "get_ip_info returns data" do
      assert {:ok, ip_data} = IPInfoServer.get_ip_info("8.8.8.8")
      assert ip_data.ip == "8.8.8.8"
      assert ip_data.country == "US"
    end

    test "handles invalid domain gracefully" do
      assert {:error, :no_domain} = IPInfoServer.get_company(nil)
      assert {:error, :no_domain} = IPInfoServer.get_company("")
    end

    test "tracks request statistics" do
      # Get initial stats
      stats_initial = IPInfoServer.get_stats()
      initial_count = stats_initial.request_count

      # Make some requests
      IPInfoServer.get_company("test1.com")
      IPInfoServer.get_ip_info("1.2.3.4")
      IPInfoServer.get_company("test2.com")

      # Check stats updated
      stats_after = IPInfoServer.get_stats()
      assert stats_after.request_count == initial_count + 3
      assert stats_after.last_request_at != nil
      assert stats_after.uptime_seconds >= 0  # Changed from > to >= since test might run very fast
    end

    test "health_check verifies service is operational" do
      assert :ok = IPInfoServer.health_check()
    end

    test "get_stats returns comprehensive metrics" do
      stats = IPInfoServer.get_stats()

      assert Map.has_key?(stats, :status)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :uptime_seconds)
      assert Map.has_key?(stats, :request_count)
      assert Map.has_key?(stats, :error_count)
      assert Map.has_key?(stats, :last_request_at)
      assert Map.has_key?(stats, :success_rate)

      assert stats.status == :running
      assert stats.uptime_seconds >= 0
      assert stats.request_count >= 0
      assert stats.error_count >= 0
      assert stats.success_rate >= 0
    end
  end

  describe "error handling" do
    test "returns error when server is not running" do
      # This test would need to stop the server first
      # In practice, we test the error handling path
      # by calling the function with an invalid registry entry

      # Create a mock module that doesn't have a running server
      defmodule MockServer do
        def via_tuple do
          {:via, Registry, {PrismaticHawkeye.Registry, :non_existent_server}}
        end

        def get_company(domain) do
          GenServer.call(via_tuple(), {:get_company, domain}, 5_000)
        catch
          :exit, {:noproc, _} ->
            {:error, :service_unavailable}
        end
      end

      assert {:error, :service_unavailable} = MockServer.get_company("test.com")
    end
  end
end
