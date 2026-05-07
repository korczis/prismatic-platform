defmodule PrismaticOsintNetwork.Mycelial.NetworkCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Mycelial.NetworkCoordinator

  @moduletag :mycelial

  setup do
    name = :"network_coord_test_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = NetworkCoordinator.start_link(name: name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    %{pid: pid, name: name}
  end

  describe "start_link/1" do
    test "starts the network coordinator" do
      name = :"net_start_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = NetworkCoordinator.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "get_domain_health/0" do
    test "returns health report", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.domain == :network
      assert health.overall_health in [:healthy, :degraded, :unhealthy]
      assert is_float(health.health_score)
      assert is_map(health.tools)
      assert is_integer(health.total_scans)
      assert is_integer(health.total_findings)
      assert %DateTime{} = health.last_updated
    end

    test "includes all configured tools", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      expected_tools = [:nmap, :masscan, :subfinder, :amass, :nuclei, :httpx, :theharvester]

      for tool <- expected_tools do
        assert Map.has_key?(health.tools, tool),
               "Expected tool #{tool} in health report"
      end
    end

    test "tool health includes availability", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      for {_tool_id, tool_health} <- health.tools do
        assert is_boolean(tool_health.available) or is_atom(tool_health.available)
        assert is_number(tool_health.score)
        assert is_integer(tool_health.total_scans)
      end
    end

    test "includes stealth status", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.stealth_status in [:minimal, :low, :moderate, :high, :critical]
    end
  end

  describe "get_similar_tools/1" do
    test "returns similar tools for port scanners", %{name: name} do
      similar = GenServer.call(name, {:get_similar_tools, :nmap}, 5_000)
      assert :masscan in similar
      refute :nmap in similar
    end

    test "returns similar tools for subdomain discovery", %{name: name} do
      similar = GenServer.call(name, {:get_similar_tools, :subfinder}, 5_000)
      assert :amass in similar
      refute :subfinder in similar
    end

    test "returns similar tools for HTTP probing", %{name: name} do
      similar = GenServer.call(name, {:get_similar_tools, :nuclei}, 5_000)
      assert :httpx in similar
      refute :nuclei in similar
    end

    test "returns empty list for unknown tool", %{name: name} do
      similar = GenServer.call(name, {:get_similar_tools, :unknown_tool}, 5_000)
      assert similar == []
    end
  end

  describe "correlate_results/1" do
    test "correlates results from multiple tools", %{name: name} do
      results = [
        %{
          tool: :nmap,
          findings: [
            %{target: "192.168.1.1", port: 80, service: "http"},
            %{target: "192.168.1.1", port: 443, service: "https"}
          ]
        },
        %{
          tool: :masscan,
          findings: [
            %{target: "192.168.1.1", port: 80, service: "http"},
            %{target: "192.168.1.2", port: 22, service: "ssh"}
          ]
        }
      ]

      {:ok, correlated} = GenServer.call(name, {:correlate_results, results}, 5_000)

      assert correlated.total_input_findings == 4
      assert is_integer(correlated.correlated_groups)
      assert is_integer(correlated.multi_tool_confirmations)
      assert is_list(correlated.results)
      assert %DateTime{} = correlated.correlation_timestamp
    end

    test "marks multi-tool confirmations with higher confidence", %{name: name} do
      results = [
        %{tool: :nmap, findings: [%{target: "10.0.0.1", port: 80}]},
        %{tool: :masscan, findings: [%{target: "10.0.0.1", port: 80}]}
      ]

      {:ok, correlated} = GenServer.call(name, {:correlate_results, results}, 5_000)

      multi_confirmed =
        correlated.results
        |> Enum.filter(& &1.correlated)

      for result <- multi_confirmed do
        assert result.tool_count >= 2
        assert result.confidence >= 0.7
      end
    end

    test "single tool findings have lower confidence", %{name: name} do
      results = [
        %{tool: :nmap, findings: [%{target: "10.0.0.1", port: 80}]},
        %{tool: :masscan, findings: [%{target: "10.0.0.2", port: 22}]}
      ]

      {:ok, correlated} = GenServer.call(name, {:correlate_results, results}, 5_000)

      single_tool =
        correlated.results
        |> Enum.filter(&(!&1.correlated))

      for result <- single_tool do
        assert result.tool_count == 1
        assert result.confidence <= 0.7
      end
    end

    test "handles empty results", %{name: name} do
      {:ok, correlated} = GenServer.call(name, {:correlate_results, []}, 5_000)

      assert correlated.total_input_findings == 0
      assert correlated.correlated_groups == 0
    end
  end

  describe "record_scan/2" do
    test "records a scan in history", %{name: name} do
      GenServer.cast(
        name,
        {:record_scan, :nmap,
         %{
           target: "192.168.1.0/24",
           findings_count: 15,
           duration_ms: 5000,
           status: :completed
         }}
      )

      # Give cast time to process
      Process.sleep(50)

      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)
      assert health.tools[:nmap].total_scans >= 1
      assert health.tools[:nmap].total_findings >= 15
    end

    test "tracks scan count across tools", %{name: name} do
      GenServer.cast(name, {:record_scan, :nmap, %{findings_count: 5}})
      GenServer.cast(name, {:record_scan, :masscan, %{findings_count: 10}})
      GenServer.cast(name, {:record_scan, :nmap, %{findings_count: 3}})
      Process.sleep(100)

      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)
      assert health.total_scans == 3
      assert health.total_findings == 18
    end
  end

  describe "stealth_status/0" do
    test "returns stealth assessment", %{name: name} do
      {:ok, status} = GenServer.call(name, :stealth_status, 5_000)

      assert status.overall_risk in [:minimal, :low, :moderate, :high, :critical]
      assert is_integer(status.scan_frequency)
      assert is_integer(status.aggressive_scans)
      assert is_list(status.tools_active)
      assert %DateTime{} = status.assessment_time
    end

    test "initial stealth risk is minimal", %{name: name} do
      {:ok, status} = GenServer.call(name, :stealth_status, 5_000)
      assert status.overall_risk in [:minimal, :low]
    end
  end

  describe "get_rate_limit_status/1" do
    test "returns rate limit status for all tools", %{name: name} do
      {:ok, status} = GenServer.call(name, {:get_rate_limit_status, :all}, 5_000)

      assert Map.has_key?(status, :nmap)
      assert Map.has_key?(status, :masscan)

      for {_tool, tool_status} <- status do
        assert is_integer(tool_status.scans_this_minute)
        assert is_integer(tool_status.max_per_minute)
        assert is_boolean(tool_status.available)
        assert is_integer(tool_status.cooldown_ms)
      end
    end

    test "returns rate limit status for specific tool", %{name: name} do
      {:ok, status} = GenServer.call(name, {:get_rate_limit_status, :nmap}, 5_000)

      assert Map.has_key?(status, :nmap)
      assert status[:nmap].max_per_minute == 10
    end

    test "returns error for unknown tool", %{name: name} do
      {:ok, status} = GenServer.call(name, {:get_rate_limit_status, :unknown_tool}, 5_000)
      assert Map.has_key?(status, :error)
    end
  end

  describe "can_scan?/1" do
    test "allows scan when clear", %{name: name} do
      result = GenServer.call(name, {:can_scan, :httpx}, 5_000)

      # May be :clear or :tool_not_available depending on system
      case result do
        {:ok, :clear} -> assert true
        {:error, :tool_not_available} -> assert true
        other -> flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "returns error for unknown tool", %{name: name} do
      result = GenServer.call(name, {:can_scan, :nonexistent_tool}, 5_000)
      assert result == {:error, :tool_not_found}
    end
  end

  describe "apply_cross_domain_fix/2" do
    test "applies rate limit adjustment fix", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :rate_limit_adjustment,
           %{
             origin_domain: :czech_legal,
             strategy: :exponential_backoff,
             parameters: %{base_delay_ms: 2000}
           }},
          5_000
        )

      assert result == :ok
    end

    test "applies stealth mode update fix", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :stealth_mode_update,
           %{
             origin_domain: :visitor,
             recommended_risk_level: :moderate
           }},
          5_000
        )

      assert result == :ok
    end

    test "handles unknown fix types gracefully", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :unknown_fix,
           %{
             origin_domain: :network
           }},
          5_000
        )

      assert result == :ok
    end
  end

  describe "network coordinator invariants" do
    test "tool groups are consistent", %{name: name} do
      # nmap and masscan are in the same group
      nmap_similar = GenServer.call(name, {:get_similar_tools, :nmap}, 5_000)
      masscan_similar = GenServer.call(name, {:get_similar_tools, :masscan}, 5_000)

      assert :masscan in nmap_similar
      assert :nmap in masscan_similar
    end

    test "correlation confidence is bounded [0, 1]", %{name: name} do
      results = [
        %{tool: :nmap, findings: [%{target: "10.0.0.1", port: 80}]},
        %{tool: :masscan, findings: [%{target: "10.0.0.1", port: 80}]},
        %{tool: :httpx, findings: [%{target: "10.0.0.1", port: 80}]}
      ]

      {:ok, correlated} = GenServer.call(name, {:correlate_results, results}, 5_000)

      for result <- correlated.results do
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    test "health score is bounded [0, 1]", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.health_score >= 0.0
      assert health.health_score <= 1.0

      for {_, tool_health} <- health.tools do
        assert tool_health.score >= 0.0
        assert tool_health.score <= 1.0
      end
    end
  end
end
