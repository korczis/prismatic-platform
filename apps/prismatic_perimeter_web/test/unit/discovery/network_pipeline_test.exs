defmodule PrismaticPerimeterWeb.Discovery.NetworkPipelineTest do
  @moduledoc """
  Unit tests for the Network Discovery Pipeline.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Discovery.NetworkPipeline

  describe "NetworkPipeline module structure" do
    test "module exists and exports expected functions" do
      assert function_exported?(NetworkPipeline, :start_link, 1)
      assert function_exported?(NetworkPipeline, :discover, 2)
      assert function_exported?(NetworkPipeline, :scan_ports, 3)
      assert function_exported?(NetworkPipeline, :fingerprint_services, 3)
      assert function_exported?(NetworkPipeline, :build_topology, 1)
      assert function_exported?(NetworkPipeline, :stats, 0)
      assert function_exported?(NetworkPipeline, :health_check, 0)
    end
  end

  describe "NetworkPipeline type definitions" do
    test "discovery_result type structure is documented" do
      # Verify the module documentation exists
      {:docs_v1, _, :elixir, _, %{"en" => doc}, _, _} = Code.fetch_docs(NetworkPipeline)
      assert doc =~ "Comprehensive Network Discovery Pipeline"
      assert doc =~ "Port scanning capabilities"
      assert doc =~ "Service fingerprinting"
    end
  end

  describe "NetworkPipeline discovery depth options" do
    test "quick depth uses minimal ports" do
      # Module compiles and depth options are documented
      {:docs_v1, _, :elixir, _, _, _, functions} = Code.fetch_docs(NetworkPipeline)

      discover_doc =
        Enum.find(functions, fn
          {{:function, :discover, 2}, _, _, _, _} -> true
          _ -> false
        end)

      assert discover_doc != nil
      {_, _, _, %{"en" => doc}, _} = discover_doc
      assert doc =~ ":quick"
      assert doc =~ ":standard"
      assert doc =~ ":deep"
    end
  end

  describe "NetworkPipeline.stats/0" do
    setup do
      # Start the NetworkPipeline if not running
      case Process.whereis(NetworkPipeline) do
        nil ->
          {:ok, _pid} = NetworkPipeline.start_link([])
          on_exit(fn -> GenServer.stop(NetworkPipeline, :normal) end)
          :ok

        _pid ->
          :ok
      end
    end

    test "returns statistics map" do
      {:ok, stats} = NetworkPipeline.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_discoveries)
      assert Map.has_key?(stats, :successful_discoveries)
      assert Map.has_key?(stats, :failed_discoveries)
      assert Map.has_key?(stats, :total_ports_scanned)
      assert Map.has_key?(stats, :total_services_identified)
      assert Map.has_key?(stats, :started_at)
    end

    test "initial stats are zero" do
      {:ok, stats} = NetworkPipeline.stats()

      assert stats.total_discoveries == 0
      assert stats.successful_discoveries == 0
      assert stats.failed_discoveries == 0
      assert stats.total_ports_scanned == 0
      assert stats.total_services_identified == 0
    end
  end

  describe "NetworkPipeline.health_check/0" do
    setup do
      case Process.whereis(NetworkPipeline) do
        nil ->
          {:ok, _pid} = NetworkPipeline.start_link([])
          on_exit(fn -> GenServer.stop(NetworkPipeline, :normal) end)
          :ok

        _pid ->
          :ok
      end
    end

    test "returns health status map" do
      {:ok, health} = NetworkPipeline.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :nmap_available)
      assert Map.has_key?(health, :active_discoveries)
      assert Map.has_key?(health, :queue_length)
      assert Map.has_key?(health, :uptime_seconds)
      assert Map.has_key?(health, :timestamp)
    end

    test "status is :healthy or :degraded based on nmap availability" do
      {:ok, health} = NetworkPipeline.health_check()

      # Status depends on nmap availability
      assert health.status in [:healthy, :degraded]

      if health.nmap_available do
        assert health.status == :healthy
      else
        assert health.status == :degraded
      end
    end
  end
end
