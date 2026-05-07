defmodule PrismaticPerimeterWeb.AttackSurface.ChangeDetectorTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticPerimeterWeb.AttackSurface.ChangeDetector.

  Tests change detection between attack surface snapshots including:
  - Domain changes (new/removed)
  - IP changes (new/removed)
  - Service/port changes (with severity calculation)
  - Certificate expiry detection
  - Vulnerability changes
  - Cloud resource changes
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.AttackSurface.ChangeDetector

  describe "detect/2 with nil surfaces" do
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

    test "returns empty list when new surface is nil" do
      old_surface = %{
        assets: %{
          domains: ["example.com"]
        }
      }

      assert ChangeDetector.detect(old_surface, nil) == []
    end

    test "returns empty list when both surfaces are nil" do
      assert ChangeDetector.detect(nil, nil) == []
    end
  end

  describe "detect/2 domain changes" do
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

    test "detects both new and removed domains simultaneously" do
      old_surface = %{
        assets: %{domains: ["example.com"], subdomains: ["api.example.com", "old.example.com"]}
      }

      new_surface = %{
        assets: %{domains: ["example.com"], subdomains: ["api.example.com", "new.example.com"]}
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_domains = Enum.filter(changes, &(&1.type == :new_domain))
      removed_domains = Enum.filter(changes, &(&1.type == :removed_domain))

      assert length(new_domains) == 1
      assert hd(new_domains).asset == "new.example.com"

      assert length(removed_domains) == 1
      assert hd(removed_domains).asset == "old.example.com"
    end

    test "returns empty when domains unchanged" do
      surface = %{
        assets: %{domains: ["example.com"], subdomains: ["api.example.com"]}
      }

      changes = ChangeDetector.detect(surface, surface)
      domain_changes = Enum.filter(changes, &(&1.type in [:new_domain, :removed_domain]))
      assert domain_changes == []
    end

    test "handles nil domains and subdomains gracefully" do
      old_surface = %{assets: %{}}
      new_surface = %{assets: %{domains: ["example.com"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(changes)
    end
  end

  describe "detect/2 IP changes" do
    test "detects new IPs" do
      old_surface = %{assets: %{ips: ["1.2.3.4"]}}
      new_surface = %{assets: %{ips: ["1.2.3.4", "5.6.7.8"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_ips = Enum.filter(changes, &(&1.type == :new_ip))
      assert length(new_ips) == 1
      assert hd(new_ips).asset == "5.6.7.8"
      assert hd(new_ips).severity == :medium
    end

    test "detects removed IPs" do
      old_surface = %{assets: %{ips: ["1.2.3.4", "5.6.7.8"]}}
      new_surface = %{assets: %{ips: ["1.2.3.4"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)

      removed_ips = Enum.filter(changes, &(&1.type == :removed_ip))
      assert length(removed_ips) == 1
      assert hd(removed_ips).asset == "5.6.7.8"
      assert hd(removed_ips).severity == :low
    end

    test "detects multiple IP changes" do
      old_surface = %{assets: %{ips: ["1.2.3.4", "2.3.4.5"]}}
      new_surface = %{assets: %{ips: ["1.2.3.4", "3.4.5.6", "4.5.6.7"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_ips = Enum.filter(changes, &(&1.type == :new_ip))
      removed_ips = Enum.filter(changes, &(&1.type == :removed_ip))

      assert length(new_ips) == 2
      assert length(removed_ips) == 1
    end

    test "handles empty IP lists" do
      old_surface = %{assets: %{ips: []}}
      new_surface = %{assets: %{ips: ["1.2.3.4"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_ips = Enum.filter(changes, &(&1.type == :new_ip))
      assert length(new_ips) == 1
    end
  end

  describe "detect/2 service changes" do
    test "detects new services" do
      old_surface = %{services: []}

      new_surface = %{
        services: [
          %{host: "example.com", port: 80, protocol: :http},
          %{host: "example.com", port: 443, protocol: :https}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_services = Enum.filter(changes, &(&1.type == :new_service))
      assert length(new_services) == 2
    end

    test "assigns critical severity to critical ports (23, 135, 139)" do
      old_surface = %{services: []}

      new_surface = %{
        services: [
          %{host: "example.com", port: 23, protocol: :telnet}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      telnet = Enum.find(changes, &(&1.type == :new_service))
      assert telnet.severity == :critical
    end

    test "assigns high severity to high-risk ports" do
      high_risk_ports = [22, 3389, 445, 21, 5432, 3306, 27_017, 6379]

      old_surface = %{services: []}

      new_surface = %{
        services: Enum.map(high_risk_ports, fn port ->
          %{host: "example.com", port: port, protocol: :tcp}
        end)
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      new_services = Enum.filter(changes, &(&1.type == :new_service))

      Enum.each(new_services, fn service ->
        assert service.severity == :high
      end)
    end

    test "assigns medium severity to standard ports" do
      old_surface = %{services: []}

      new_surface = %{
        services: [
          %{host: "example.com", port: 80, protocol: :http},
          %{host: "example.com", port: 443, protocol: :https},
          %{host: "example.com", port: 8080, protocol: :http}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      new_services = Enum.filter(changes, &(&1.type == :new_service))

      Enum.each(new_services, fn service ->
        assert service.severity == :medium
      end)
    end

    test "detects removed services" do
      old_surface = %{
        services: [
          %{host: "example.com", port: 80, protocol: :http},
          %{host: "example.com", port: 443, protocol: :https}
        ]
      }

      new_surface = %{
        services: [
          %{host: "example.com", port: 80, protocol: :http}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      removed = Enum.filter(changes, &(&1.type == :removed_service))
      assert length(removed) == 1
      assert removed |> hd() |> Map.get(:severity) == :low
    end

    test "formats service asset correctly" do
      old_surface = %{services: []}

      new_surface = %{
        services: [
          %{host: "example.com", port: 8080, protocol: :http}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      service = Enum.find(changes, &(&1.type == :new_service))

      assert service.asset == "example.com:8080/http"
    end
  end

  describe "detect/2 certificate changes" do
    test "detects expired certificates" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), -5)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      expired = Enum.filter(changes, &(&1.type == :cert_expired))
      assert length(expired) == 1
      assert hd(expired).severity == :critical
      assert hd(expired).details.days_expired == 5
    end

    test "detects certificates expiring within 7 days as critical" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), 3)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      expiring = Enum.filter(changes, &(&1.type == :cert_expiring))
      assert length(expiring) == 1
      assert hd(expiring).severity == :critical
      assert hd(expiring).details.days_remaining == 3
    end

    test "detects certificates expiring within 30 days as high" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), 20)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      expiring = Enum.filter(changes, &(&1.type == :cert_expiring))
      assert length(expiring) == 1
      assert hd(expiring).severity == :high
      assert hd(expiring).details.days_remaining == 20
    end

    test "does not flag certificates with more than 30 days" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), 60)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      expiring = Enum.filter(changes, &(&1.type in [:cert_expiring, :cert_expired]))
      assert expiring == []
    end

    test "detects new certificates" do
      old_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), 90)}
          ]
        }
      }

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com", expiration: Date.add(Date.utc_today(), 90)},
            %{subject: "api.example.com", expiration: Date.add(Date.utc_today(), 90)}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      new_certs = Enum.filter(changes, &(&1.type == :new_certificate))
      assert length(new_certs) == 1
      assert hd(new_certs).asset == "api.example.com"
    end

    test "handles certificates without expiration date" do
      old_surface = %{assets: %{certificates: []}}

      new_surface = %{
        assets: %{
          certificates: [
            %{subject: "example.com"}
          ]
        }
      }

      # Should not crash
      changes = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(changes)
    end
  end

  describe "detect/2 vulnerability changes" do
    test "detects new vulnerabilities" do
      old_surface = %{vulnerabilities: []}

      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-1234", cvss: 9.8, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))
      assert length(vulns) == 1
      assert hd(vulns).details.vuln_id == "CVE-2024-1234"
    end

    test "assigns critical severity for CVSS >= 9.0" do
      old_surface = %{vulnerabilities: []}
      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", cvss: 9.0, affected_asset: "example.com"},
          %{id: "CVE-2024-0002", cvss: 10.0, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))

      Enum.each(vulns, fn vuln ->
        assert vuln.severity == :critical
      end)
    end

    test "assigns high severity for CVSS >= 7.0 and < 9.0" do
      old_surface = %{vulnerabilities: []}
      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", cvss: 7.0, affected_asset: "example.com"},
          %{id: "CVE-2024-0002", cvss: 8.9, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))

      Enum.each(vulns, fn vuln ->
        assert vuln.severity == :high
      end)
    end

    test "assigns medium severity for CVSS >= 4.0 and < 7.0" do
      old_surface = %{vulnerabilities: []}
      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", cvss: 4.0, affected_asset: "example.com"},
          %{id: "CVE-2024-0002", cvss: 6.9, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))

      Enum.each(vulns, fn vuln ->
        assert vuln.severity == :medium
      end)
    end

    test "assigns low severity for CVSS >= 0.1 and < 4.0" do
      old_surface = %{vulnerabilities: []}
      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", cvss: 0.1, affected_asset: "example.com"},
          %{id: "CVE-2024-0002", cvss: 3.9, affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))

      Enum.each(vulns, fn vuln ->
        assert vuln.severity == :low
      end)
    end

    test "assigns medium severity for vulnerabilities without CVSS" do
      old_surface = %{vulnerabilities: []}
      new_surface = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", affected_asset: "example.com"}
        ]
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      vuln = Enum.find(changes, &(&1.type == :new_vulnerability))

      assert vuln.severity == :medium
    end

    test "does not report existing vulnerabilities" do
      existing_vuln = %{id: "CVE-2024-0001", cvss: 9.8, affected_asset: "example.com"}

      old_surface = %{vulnerabilities: [existing_vuln]}
      new_surface = %{vulnerabilities: [existing_vuln]}

      changes = ChangeDetector.detect(old_surface, new_surface)
      vulns = Enum.filter(changes, &(&1.type == :new_vulnerability))

      assert vulns == []
    end
  end

  describe "detect/2 cloud resource changes" do
    test "detects new cloud resources" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{
              provider: :aws,
              service: "S3",
              resource_id: "bucket-123",
              public: false,
              misconfigurations: []
            }
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      cloud_changes = Enum.filter(changes, &(&1.type == :new_cloud_resource))
      assert length(cloud_changes) == 1
    end

    test "assigns high severity to public resources" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{provider: :aws, service: "S3", resource_id: "bucket-123", public: true}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      cloud = Enum.find(changes, &(&1.type == :new_cloud_resource))

      assert cloud.severity == :high
    end

    test "assigns medium severity to private resources" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{provider: :aws, service: "S3", resource_id: "bucket-123", public: false}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)
      cloud = Enum.find(changes, &(&1.type == :new_cloud_resource))

      assert cloud.severity == :medium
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
              public: false,
              misconfigurations: ["public_access", "no_encryption"]
            }
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      misconfig = Enum.filter(changes, &(&1.type == :cloud_misconfiguration))
      assert length(misconfig) == 1
      assert hd(misconfig).severity == :high
      assert hd(misconfig).details.misconfigurations == ["public_access", "no_encryption"]
    end

    test "does not flag resources without misconfigurations" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{provider: :aws, service: "S3", resource_id: "bucket-123", public: false}
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      misconfig = Enum.filter(changes, &(&1.type == :cloud_misconfiguration))
      assert misconfig == []
    end

    test "does not flag resources with empty misconfigurations" do
      old_surface = %{assets: %{cloud_resources: []}}

      new_surface = %{
        assets: %{
          cloud_resources: [
            %{
              provider: :aws,
              service: "S3",
              resource_id: "bucket-123",
              public: false,
              misconfigurations: []
            }
          ]
        }
      }

      changes = ChangeDetector.detect(old_surface, new_surface)

      misconfig = Enum.filter(changes, &(&1.type == :cloud_misconfiguration))
      assert misconfig == []
    end
  end

  describe "detect/2 sorting" do
    test "sorts changes by severity descending" do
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

    test "counts all severity levels" do
      changes = [
        %{type: :test, severity: :critical, asset: "a"},
        %{type: :test, severity: :high, asset: "b"},
        %{type: :test, severity: :medium, asset: "c"},
        %{type: :test, severity: :low, asset: "d"},
        %{type: :test, severity: :minimal, asset: "e"}
      ]

      summary = ChangeDetector.summarize(changes)

      assert summary.by_severity[:critical] == 1
      assert summary.by_severity[:high] == 1
      assert summary.by_severity[:medium] == 1
      assert summary.by_severity[:low] == 1
      assert summary.by_severity[:minimal] == 1
    end
  end

  describe "edge cases" do
    test "handles missing assets key" do
      old_surface = %{}
      new_surface = %{assets: %{domains: ["example.com"]}}

      changes = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(changes)
    end

    test "handles missing services key" do
      old_surface = %{services: [%{host: "a", port: 80, protocol: "tcp"}]}
      new_surface = %{}

      changes = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(changes)
    end

    test "handles missing vulnerabilities key" do
      old_surface = %{vulnerabilities: [%{id: "CVE-1", affected_asset: "a"}]}
      new_surface = %{}

      changes = ChangeDetector.detect(old_surface, new_surface)
      assert is_list(changes)
    end

    test "handles large datasets efficiently" do
      old_domains = for i <- 1..100, do: "old#{i}.example.com"
      new_domains = for i <- 1..100, do: "new#{i}.example.com"

      old_surface = %{assets: %{domains: [], subdomains: old_domains}}
      new_surface = %{assets: %{domains: [], subdomains: new_domains}}

      {time_us, changes} = :timer.tc(fn ->
        ChangeDetector.detect(old_surface, new_surface)
      end)

      new_domain_changes = Enum.filter(changes, &(&1.type == :new_domain))
      removed_domain_changes = Enum.filter(changes, &(&1.type == :removed_domain))

      assert length(new_domain_changes) == 100
      assert length(removed_domain_changes) == 100

      # Should complete in under 1 second
      assert time_us < 1_000_000
    end
  end
end
