defmodule PrismaticPerimeter.AttackSurface.ChangeDetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeter.AttackSurface.ChangeDetector

  describe "detect/2" do
    test "returns empty list when old surface is nil" do
      new_surface = %{
        assets: %{
          domains: ["example.com"],
          subdomains: ["api.example.com"],
          ips: ["1.2.3.4"]
        }
      }

      assert ChangeDetector.detect(nil, new_surface) == []
    end

    test "detects new domains" do
      old_surface = %{
        assets: %{domains: ["example.com"], subdomains: []}
      }

      new_surface = %{
        assets: %{domains: ["example.com"], subdomains: ["api.example.com", "www.example.com"]}
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_domain_changes = Enum.filter(changes, &(&1.type == :new_domain))
      assert length(new_domain_changes) == 2

      assets = Enum.map(new_domain_changes, & &1.asset) |> Enum.sort()
      assert assets == ["api.example.com", "www.example.com"]

      Enum.each(new_domain_changes, fn change ->
        assert change.severity == :medium
        assert change.details.action == :added
        assert %DateTime{} = change.detected_at
      end)
    end

    test "detects removed domains" do
      old_surface = %{
        assets: %{domains: ["example.com"], subdomains: ["old.example.com"]}
      }

      new_surface = %{
        assets: %{domains: ["example.com"], subdomains: []}
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      removed = Enum.filter(changes, &(&1.type == :removed_domain))
      assert length(removed) == 1
      assert hd(removed).asset == "old.example.com"
      assert hd(removed).severity == :low
    end

    test "detects new IPs" do
      old_surface = %{assets: %{ips: ["1.2.3.4"]}}
      new_surface = %{assets: %{ips: ["1.2.3.4", "5.6.7.8"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_ips = Enum.filter(changes, &(&1.type == :new_ip))
      assert length(new_ips) == 1
      assert hd(new_ips).asset == "5.6.7.8"
      assert hd(new_ips).severity == :medium
    end

    test "detects new services with appropriate severity" do
      old_surface = %{services: []}

      new_surface = %{
        services: [
          %{host: "example.com", port: 80, protocol: :http},
          %{host: "example.com", port: 22, protocol: :ssh},
          %{host: "example.com", port: 23, protocol: :telnet}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_services = Enum.filter(changes, &(&1.type == :new_service))
      assert length(new_services) == 3

      # Check severity based on port
      telnet = Enum.find(new_services, &String.contains?(&1.asset, "23"))
      ssh = Enum.find(new_services, &String.contains?(&1.asset, "22"))
      http = Enum.find(new_services, &String.contains?(&1.asset, "80"))

      assert telnet.severity == :critical
      assert ssh.severity == :high
      assert http.severity == :medium
    end

    test "detects expired certificates" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), -5)},
            %{subject: "api.example.com", expiration: Date.add(Date.utc_today(), 3)},
            %{subject: "www.example.com", expiration: Date.add(Date.utc_today(), 60)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      expired = Enum.filter(changes, &(&1.type == :cert_expired))
      assert length(expired) == 1
      assert hd(expired).severity == :critical

      expiring = Enum.filter(changes, &(&1.type == :cert_expiring))
      assert length(expiring) == 1
      assert hd(expiring).severity == :critical
      assert hd(expiring).asset == "api.example.com"
    end

    test "detects new vulnerabilities with CVSS-based severity" do
      old_surface = %{vulnerabilities: []}

      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-1234", cvss: 9.8, affected_asset: "example.com"},
          %{id: "CVE-2024-5678", cvss: 6.5, affected_asset: "api.example.com"},
          %{id: "CVE-2024-9012", cvss: 3.2, affected_asset: "www.example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))
      assert length(vulns) == 3

      critical = Enum.find(vulns, &(&1.details.vuln_id == "CVE-2024-1234"))
      medium = Enum.find(vulns, &(&1.details.vuln_id == "CVE-2024-5678"))
      low = Enum.find(vulns, &(&1.details.vuln_id == "CVE-2024-9012"))

      assert critical.severity == :critical
      assert medium.severity == :medium
      assert low.severity == :low
    end

    test "detects cloud misconfigurations" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{
              provider: :aws,
              service: "S3",
              resource_id: "bucket-123",
              public: true,
              misconfigurations: ["public_access"]
            },
            %{
              provider: :azure,
              service: "Storage",
              resource_id: "storage-456",
              public: false,
              misconfigurations: []
            }
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      cloud_changes = Enum.filter(changes, &(&1.type == :new_cloud_resource))
      assert length(cloud_changes) == 2

      public_resource = Enum.find(cloud_changes, &(&1.details.public == true))
      assert public_resource.severity == :high

      misconfig = Enum.filter(changes, &(&1.type == :cloud_misconfiguration))
      assert length(misconfig) == 1
      assert hd(misconfig).severity == :high
    end

    test "sorts changes by severity" do
      old_surface = %{
        assets: %{domains: [], ips: []},
        services: [],
        vulnerabilities: []
      }

      new_surface = %{
        assets: %{domains: ["new.example.com"], ips: ["1.2.3.4"]},
        services: [%{host: "example.com", port: 23, protocol: :telnet}],
        vulnerabilities: [
          %{id: "CVE-2024-1234", cvss: 9.8, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      severities = Enum.map(changes, & &1.severity)
      severity_order = [:critical, :high, :medium, :low, :minimal]

      # Verify sorted by severity (critical first)
      sorted =
        Enum.sort_by(severities, fn s ->
          Enum.find_index(severity_order, &(&1 == s))
        end)

      assert severities == sorted
    end
  end

  describe "summarize/1" do
    test "provides correct summary of changes" do
      changes = [
        %{type: :new_domain, severity: :medium, asset: "a.com", details: %{}, detected_at: DateTime.utc_now()},
        %{type: :new_domain, severity: :medium, asset: "b.com", details: %{}, detected_at: DateTime.utc_now()},
        %{type: :new_service, severity: :critical, asset: "c.com:23", details: %{}, detected_at: DateTime.utc_now()},
        %{type: :new_vulnerability, severity: :high, asset: "d.com", details: %{}, detected_at: DateTime.utc_now()},
        %{type: :cert_expired, severity: :critical, asset: "e.com", details: %{}, detected_at: DateTime.utc_now()}
      ]

      summary = ChangeDetector.summarize(changes)

      assert summary.total == 5
      assert summary.critical_count == 2
      assert summary.high_count == 1
      assert summary.by_severity.critical == 2
      assert summary.by_severity.high == 1
      assert summary.by_severity.medium == 2
      assert summary.by_type.new_domain == 2
      assert summary.by_type.new_service == 1
      assert summary.by_type.new_vulnerability == 1
      assert summary.by_type.cert_expired == 1
    end

    test "handles empty changes list" do
      summary = ChangeDetector.summarize([])

      assert summary.total == 0
      assert summary.critical_count == 0
      assert summary.high_count == 0
      assert summary.by_severity == %{}
      assert summary.by_type == %{}
    end
  end
end
