defmodule PrismaticOsintNetwork.InfrastructureMapperTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.InfrastructureMapper

  describe "detect_cloud_providers/2" do
    test "detects Cloudflare from IP range" do
      ips = [
        %{
          ip: "104.16.50.111",
          version: :ipv4,
          asn: nil,
          organization: nil,
          country: nil,
          hosting_provider: nil,
          is_shared: false
        }
      ]

      domains = []

      providers = InfrastructureMapper.detect_cloud_providers(ips, domains)
      cloudflare = Enum.find(providers, fn p -> p.provider == :cloudflare end)
      assert cloudflare != nil
      assert cloudflare.confidence > 0.0
    end

    test "detects cloud from ASN organization" do
      ips = [
        %{
          ip: "1.2.3.4",
          version: :ipv4,
          asn: "AS13335",
          organization: "Cloudflare Inc",
          country: "US",
          hosting_provider: nil,
          is_shared: false
        }
      ]

      domains = []

      providers = InfrastructureMapper.detect_cloud_providers(ips, domains)
      cloudflare = Enum.find(providers, fn p -> p.provider == :cloudflare end)
      assert cloudflare != nil
    end

    test "detects AWS from organization" do
      ips = [
        %{
          ip: "1.2.3.4",
          version: :ipv4,
          asn: "AS16509",
          organization: "Amazon.com Inc.",
          country: "US",
          hosting_provider: nil,
          is_shared: false
        }
      ]

      providers = InfrastructureMapper.detect_cloud_providers(ips, [])
      aws = Enum.find(providers, fn p -> p.provider == :aws end)
      assert aws != nil
    end

    test "returns empty for unknown IPs" do
      ips = [
        %{
          ip: "192.168.1.1",
          version: :ipv4,
          asn: nil,
          organization: nil,
          country: nil,
          hosting_provider: nil,
          is_shared: false
        }
      ]

      providers = InfrastructureMapper.detect_cloud_providers(ips, [])
      assert providers == []
    end

    test "deduplicates providers from multiple evidence" do
      ips = [
        %{
          ip: "104.16.50.111",
          version: :ipv4,
          asn: "AS13335",
          organization: "Cloudflare Inc",
          country: "US",
          hosting_provider: nil,
          is_shared: false
        }
      ]

      providers = InfrastructureMapper.detect_cloud_providers(ips, [])
      cloudflare_providers = Enum.filter(providers, fn p -> p.provider == :cloudflare end)
      # Should be deduplicated to 1 provider with merged evidence
      assert length(cloudflare_providers) == 1

      if not Enum.empty?(cloudflare_providers) do
        cf = List.first(cloudflare_providers)
        assert length(cf.evidence) >= 1
      end
    end
  end

  describe "detect_technology_stack/1" do
    test "returns technology stack structure" do
      assert {:ok, stack} = InfrastructureMapper.detect_technology_stack("example.com")
      assert is_map(stack)
      assert Map.has_key?(stack, :web_server)
      assert Map.has_key?(stack, :javascript_frameworks)
      assert Map.has_key?(stack, :security_headers)
    end
  end

  describe "infrastructure_score/1" do
    test "calculates score from infrastructure map" do
      infra_map = %{
        target: "example.com",
        domains: [
          %{
            domain: "example.com",
            type: :primary,
            dns_records: %{
              a: ["93.184.216.34"],
              txt: ["v=spf1 include:example.com ~all"]
            },
            registrar: nil,
            created_date: nil,
            expiry_date: nil,
            nameservers: ["ns1.example.com", "ns2.example.com"]
          }
        ],
        ip_addresses: [
          %{
            ip: "93.184.216.34",
            version: :ipv4,
            asn: nil,
            organization: nil,
            country: nil,
            hosting_provider: nil,
            is_shared: false
          }
        ],
        services: [
          %{
            host: "example.com",
            port: 443,
            protocol: :tcp,
            service: "https",
            version: nil,
            tls: true,
            tls_version: "TLS 1.3"
          }
        ],
        cloud_providers: [],
        cdn_providers: [],
        technology_stack: %{
          web_server: "nginx",
          application_framework: nil,
          cms: nil,
          javascript_frameworks: [],
          css_frameworks: [],
          analytics: [],
          security_headers: %{
            "strict-transport-security" => "max-age=31536000",
            "x-content-type-options" => "nosniff"
          },
          detected_technologies: []
        },
        relationships: [],
        score: %{overall: 0.5, dimensions: %{}, issues: [], grade: "B-"},
        mapped_at: DateTime.utc_now()
      }

      assert {:ok, score} = InfrastructureMapper.infrastructure_score(infra_map)
      assert is_float(score.overall)
      assert score.overall >= 0.0 and score.overall <= 1.0
      assert is_binary(score.grade)
      assert is_map(score.dimensions)
      assert is_list(score.issues)
    end
  end
end
