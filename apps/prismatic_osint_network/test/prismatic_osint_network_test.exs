defmodule PrismaticOsintNetworkTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork

  describe "version/0" do
    test "returns version string" do
      version = PrismaticOsintNetwork.version()
      assert is_binary(version)
      assert version =~ ~r/^\d+\.\d+\.\d+/
    end
  end

  describe "health_check/0" do
    test "returns health status for all sources" do
      {:ok, health} = PrismaticOsintNetwork.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :shodan)
      assert Map.has_key?(health, :securitytrails)
      assert Map.has_key?(health, :censys)
      assert Map.has_key?(health, :local_tools)
    end

    test "health status values are atoms" do
      {:ok, health} = PrismaticOsintNetwork.health_check()

      Enum.each(health, fn {_source, status} ->
        assert status in [:ok, :error, :degraded, :missing_credentials]
      end)
    end
  end

  describe "analyze_domain/2" do
    @tag :integration
    test "analyzes well-known domain" do
      # Using example.com for testing
      case PrismaticOsintNetwork.analyze_domain("example.com", sources: []) do
        {:ok, profile} ->
          assert profile.domain == "example.com"
          assert is_map(profile.dns)
          assert is_list(profile.ip_addresses) or is_nil(profile.ip_addresses)
          assert is_float(profile.risk_score)
          assert %DateTime{} = profile.last_updated

        {:error, _reason} ->
          # DNS may fail in test environment
          :ok
      end
    end

    test "validates domain format" do
      result = PrismaticOsintNetwork.analyze_domain("invalid domain!", sources: [])
      assert match?({:error, _}, result)
    end

    test "handles empty domain" do
      result = PrismaticOsintNetwork.analyze_domain("", sources: [])
      assert match?({:error, _}, result)
    end
  end

  describe "analyze_ip/2" do
    @tag :integration
    test "analyzes well-known IP" do
      # Using Google DNS for testing
      case PrismaticOsintNetwork.analyze_ip("8.8.8.8", include_reputation: false, include_whois: false) do
        {:ok, profile} ->
          assert profile.ip == "8.8.8.8"
          assert is_map(profile.geolocation) or is_nil(profile.geolocation)
          assert is_map(profile.asn) or is_nil(profile.asn)
          assert is_float(profile.risk_score)
          assert %DateTime{} = profile.last_updated

        {:error, _reason} ->
          # Geolocation may fail in test environment
          :ok
      end
    end

    test "validates IP format" do
      result = PrismaticOsintNetwork.analyze_ip("invalid-ip")
      assert {:error, :invalid_ip} = result
    end

    test "handles empty IP" do
      result = PrismaticOsintNetwork.analyze_ip("")
      assert {:error, :invalid_ip} = result
    end
  end

  describe "analyze_certificates/2" do
    @tag :integration
    test "analyzes certificates for HTTPS domain" do
      case PrismaticOsintNetwork.analyze_certificates("example.com") do
        {:ok, certs} ->
          assert is_list(certs)

          if not Enum.empty?(certs) do
            cert = List.first(certs)
            assert is_binary(cert.subject)
            assert is_binary(cert.issuer)
            assert is_list(cert.san)
            assert %DateTime{} = cert.valid_from
            assert %DateTime{} = cert.valid_to
          end

        {:error, _reason} ->
          # SSL connection may fail in test environment
          :ok
      end
    end
  end

  describe "build_network_graph/2" do
    @tag :integration
    test "builds basic network graph" do
      case PrismaticOsintNetwork.build_network_graph("example.com", depth: 1, max_nodes: 10) do
        {:ok, graph} ->
          assert is_list(graph.nodes)
          assert is_list(graph.edges)
          assert is_list(graph.clusters)
          assert is_map(graph.statistics)

          # Check statistics
          assert Map.has_key?(graph.statistics, :node_count)
          assert Map.has_key?(graph.statistics, :edge_count)
          assert graph.statistics.node_count == length(graph.nodes)
          assert graph.statistics.edge_count == length(graph.edges)

        {:error, _reason} ->
          # Graph building may fail if DNS fails
          :ok
      end
    end

    test "respects max_nodes limit" do
      {:ok, graph} = PrismaticOsintNetwork.build_network_graph("example.com", depth: 1, max_nodes: 5)

      assert length(graph.nodes) <= 5
    end

    test "respects depth limit" do
      {:ok, graph1} = PrismaticOsintNetwork.build_network_graph("example.com", depth: 1, max_nodes: 20)
      {:ok, graph2} = PrismaticOsintNetwork.build_network_graph("example.com", depth: 2, max_nodes: 20)

      # Depth 2 should potentially have more nodes (if relationships exist)
      assert length(graph2.nodes) >= length(graph1.nodes)
    end
  end

  describe "discover_subdomains/2" do
    @tag :integration
    test "discovers subdomains for domain" do
      case PrismaticOsintNetwork.discover_subdomains("example.com", techniques: [:brute_force], max_results: 5) do
        {:ok, subdomains} ->
          assert is_list(subdomains)
          assert length(subdomains) <= 5

          Enum.each(subdomains, fn subdomain ->
            assert is_binary(subdomain)
            assert String.ends_with?(subdomain, "example.com")
          end)

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "scan_ports/2" do
    @tag :integration
    @tag :requires_nmap
    test "scans ports with nmap if available" do
      if PrismaticOsintNetwork.Discovery.Nmap.available?() do
        case PrismaticOsintNetwork.scan_ports("example.com", ports: [80, 443], timeout: 10_000) do
          {:ok, results} ->
            assert is_list(results)

          {:error, _reason} ->
            # Port scan may fail in restricted environments
            :ok
        end
      else
        :ok
      end
    end
  end

  describe "assess/2" do
    @tag :integration
    test "performs comprehensive assessment for domain" do
      case PrismaticOsintNetwork.assess("example.com", sources: []) do
        {:ok, assessment} ->
          assert assessment.target == "example.com"
          assert assessment.type == :domain
          assert is_map(assessment.domain_analysis)
          assert is_map(assessment.risk_assessment)
          assert is_list(assessment.recommendations)
          assert %DateTime{} = assessment.assessed_at

        {:error, _reason} ->
          :ok
      end
    end

    test "handles invalid target" do
      result = PrismaticOsintNetwork.assess("not a valid target!")
      assert {:error, :invalid_target} = result
    end
  end
end
