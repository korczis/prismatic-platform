defmodule PrismaticOsintCore.Mycelial.NetworkCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Mycelial.NetworkCoordinator

  @moduletag :mycelial

  # ===== Test Data Helpers =====

  defp build_target(host, opts \\ %{}) do
    %{
      host: host,
      ip: Map.get(opts, :ip),
      ports: Map.get(opts, :ports),
      protocol: Map.get(opts, :protocol, :tcp),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  defp build_finding(type, opts \\ %{}) do
    %{
      type: type,
      port: Map.get(opts, :port),
      service: Map.get(opts, :service),
      version: Map.get(opts, :version),
      severity: Map.get(opts, :severity, :info),
      description: Map.get(opts, :description, "Test finding"),
      evidence: Map.get(opts, :evidence, %{}),
      confidence: Map.get(opts, :confidence, 0.85),
      host: Map.get(opts, :host, "test.example.com")
    }
  end

  # ===== coordinate_scan/2 =====

  describe "coordinate_scan/2" do
    test "coordinates scan for a single target" do
      target = build_target("example.com", %{ip: "93.184.216.34"})

      {:ok, result} = NetworkCoordinator.coordinate_scan([target])

      assert result.scan_id =~ "scan_"
      assert result.targets_count == 1
      assert is_list(result.results)
      assert is_map(result.summary)
      assert %DateTime{} = result.coordinated_at
    end

    test "coordinates scan for multiple targets" do
      targets = [
        build_target("web.example.com", %{ports: [80, 443]}),
        build_target("db.example.com", %{ports: [3306, 5432]}),
        build_target("mail.example.com", %{ports: [25, 143]})
      ]

      {:ok, result} = NetworkCoordinator.coordinate_scan(targets)

      assert result.targets_count == 3
      assert length(result.results) == 3
      assert result.summary.unique_hosts == 3
    end

    test "accepts a single target map directly" do
      target = build_target("example.com")

      {:ok, result} = NetworkCoordinator.coordinate_scan(target)

      assert result.targets_count == 1
    end

    test "applies specified scan types" do
      target = build_target("example.com", %{ports: [80, 443]})

      {:ok, result} =
        NetworkCoordinator.coordinate_scan([target], %{
          scan_types: [:port_scan, :service_detection]
        })

      assert result.scan_types == [:port_scan, :service_detection]
      # Two scan types x one target = 2 results
      assert length(result.results) == 2
    end

    test "returns error for empty target list" do
      assert {:error, :empty_targets} = NetworkCoordinator.coordinate_scan([])
    end

    test "returns error for invalid targets" do
      assert {:error, :invalid_targets} = NetworkCoordinator.coordinate_scan("not a list")
    end

    test "filters out invalid targets from list" do
      targets = [
        build_target("valid.example.com"),
        %{no_host_key: true},
        %{host: ""},
        build_target("also-valid.example.com")
      ]

      {:ok, result} = NetworkCoordinator.coordinate_scan(targets)

      assert result.targets_count == 2
    end

    test "returns error when all targets are invalid" do
      targets = [
        %{no_host_key: true},
        %{host: ""}
      ]

      assert {:error, :no_valid_targets} = NetworkCoordinator.coordinate_scan(targets)
    end

    test "scan results include target and scan type" do
      target = build_target("example.com", %{ports: [80]})

      {:ok, result} = NetworkCoordinator.coordinate_scan([target])

      scan_result = hd(result.results)
      assert scan_result.target.host == "example.com"
      assert scan_result.scan_type == :port_scan
      assert scan_result.status == :completed
      assert is_list(scan_result.findings)
    end

    test "summary includes severity distribution" do
      target = build_target("example.com", %{ports: [22, 80, 443]})

      {:ok, result} = NetworkCoordinator.coordinate_scan([target])

      assert is_map(result.summary.severity_distribution)
      assert result.summary.total_findings > 0
    end

    test "summary calculates average confidence" do
      target = build_target("example.com", %{ports: [80, 443]})

      {:ok, result} = NetworkCoordinator.coordinate_scan([target])

      assert is_float(result.summary.avg_confidence)
      assert result.summary.avg_confidence > 0.0
      assert result.summary.avg_confidence <= 1.0
    end

    test "generates unique scan IDs" do
      target = build_target("example.com", %{ports: [80]})

      {:ok, result_a} = NetworkCoordinator.coordinate_scan([target])
      {:ok, result_b} = NetworkCoordinator.coordinate_scan([target])

      assert result_a.scan_id != result_b.scan_id
    end

    test "dns_recon scan type produces DNS findings" do
      target = build_target("example.com")

      {:ok, result} =
        NetworkCoordinator.coordinate_scan([target], %{scan_types: [:dns_recon]})

      findings = hd(result.results).findings
      assert Enum.all?(findings, &(&1.type == :dns_record))
    end

    test "ssl_analysis scan type produces SSL findings" do
      target = build_target("example.com")

      {:ok, result} =
        NetworkCoordinator.coordinate_scan([target], %{scan_types: [:ssl_analysis]})

      findings = hd(result.results).findings
      assert Enum.any?(findings, &(&1.type == :ssl_issue))
    end
  end

  # ===== merge_results/2 =====

  describe "merge_results/2" do
    test "merges results from two scan sources" do
      target_a = build_target("example.com", %{ports: [80, 443]})
      target_b = build_target("example.com", %{ports: [443, 8080]})

      {:ok, results_a} = NetworkCoordinator.coordinate_scan([target_a])
      {:ok, results_b} = NetworkCoordinator.coordinate_scan([target_b])

      {:ok, merged} = NetworkCoordinator.merge_results(results_a, results_b)

      assert merged.merge_id =~ "merge_"
      assert is_list(merged.findings)
      assert merged.total_findings > 0
      assert is_integer(merged.conflicts_detected)
      assert %DateTime{} = merged.merged_at
    end

    test "deduplicates findings across sources" do
      target = build_target("example.com", %{ports: [80, 443]})

      {:ok, results_a} = NetworkCoordinator.coordinate_scan([target])
      {:ok, results_b} = NetworkCoordinator.coordinate_scan([target])

      {:ok, merged} = NetworkCoordinator.merge_results(results_a, results_b)

      # After dedup, should have fewer findings than the combined total
      total_raw =
        length(extract_all_findings(results_a)) + length(extract_all_findings(results_b))

      assert merged.total_findings <= total_raw
    end

    test "counts unique hosts and ports" do
      target_a = build_target("web.example.com", %{ports: [80, 443]})
      target_b = build_target("db.example.com", %{ports: [3306]})

      {:ok, results_a} = NetworkCoordinator.coordinate_scan([target_a])
      {:ok, results_b} = NetworkCoordinator.coordinate_scan([target_b])

      {:ok, merged} = NetworkCoordinator.merge_results(results_a, results_b)

      assert merged.unique_hosts >= 1
      assert merged.unique_ports >= 1
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_results} = NetworkCoordinator.merge_results("bad", "data")
    end

    test "includes source summaries" do
      target = build_target("example.com", %{ports: [80]})

      {:ok, results_a} = NetworkCoordinator.coordinate_scan([target])
      {:ok, results_b} = NetworkCoordinator.coordinate_scan([target])

      {:ok, merged} = NetworkCoordinator.merge_results(results_a, results_b)

      assert is_map(merged.source_a)
      assert is_map(merged.source_b)
    end
  end

  # ===== prioritize_targets/2 =====

  describe "prioritize_targets/2" do
    test "prioritizes targets by risk score" do
      targets = [
        %{
          host: "low.example.com",
          findings: [
            build_finding(:open_port, %{port: 80, severity: :low})
          ]
        },
        %{
          host: "high.example.com",
          findings: [
            build_finding(:open_port, %{port: 3306, severity: :high}),
            build_finding(:open_port, %{port: 22, severity: :medium})
          ]
        }
      ]

      {:ok, prioritized} = NetworkCoordinator.prioritize_targets(targets)

      assert length(prioritized) == 2
      # Higher risk target should be first
      first = hd(prioritized)
      assert first.target.host == "high.example.com"
      assert first.priority_score > 0.0
    end

    test "assigns priority levels based on score" do
      targets = [
        %{
          host: "critical.example.com",
          findings: [
            build_finding(:open_port, %{port: 3389, severity: :critical, confidence: 0.99})
          ]
        }
      ]

      {:ok, [prioritized | _]} = NetworkCoordinator.prioritize_targets(targets)

      assert prioritized.priority_level in [:critical, :high, :medium, :low, :informational]
      assert is_float(prioritized.priority_score)
      assert %DateTime{} = prioritized.scored_at
    end

    test "extracts risk indicators" do
      targets = [
        %{
          host: "test.example.com",
          findings: [
            build_finding(:open_port, %{port: 22, severity: :medium}),
            build_finding(:open_port, %{port: 3306, severity: :high})
          ]
        }
      ]

      {:ok, [result | _]} = NetworkCoordinator.prioritize_targets(targets)

      indicators = result.risk_indicators
      assert is_list(indicators.high_risk_ports)
      assert is_integer(indicators.total_findings)
      assert is_list(indicators.services_detected)
    end

    test "includes recommended actions" do
      targets = [
        %{
          host: "test.example.com",
          findings: [
            build_finding(:open_port, %{port: 80, severity: :medium})
          ]
        }
      ]

      {:ok, [result | _]} = NetworkCoordinator.prioritize_targets(targets)

      assert is_list(result.recommended_actions)
      assert length(result.recommended_actions) > 0
    end

    test "filters by minimum priority" do
      targets = [
        %{
          host: "low.example.com",
          findings: [
            build_finding(:open_port, %{port: 80, severity: :info, confidence: 0.1})
          ]
        },
        %{
          host: "high.example.com",
          findings: [
            build_finding(:open_port, %{port: 3306, severity: :high, confidence: 0.99}),
            build_finding(:open_port, %{port: 22, severity: :high, confidence: 0.99}),
            build_finding(:open_port, %{port: 3389, severity: :critical, confidence: 0.99})
          ]
        }
      ]

      {:ok, prioritized} =
        NetworkCoordinator.prioritize_targets(targets, %{min_priority: :high})

      # Only high+ priority targets
      for item <- prioritized do
        assert item.priority_level in [:critical, :high]
      end
    end

    test "handles targets with no findings" do
      targets = [%{host: "empty.example.com", findings: []}]

      {:ok, prioritized} = NetworkCoordinator.prioritize_targets(targets)

      assert length(prioritized) == 1
      # With no findings, risk/exposure/confidence are 0.0 but freshness
      # contributes a small score (0.5 * freshness_weight)
      assert hd(prioritized).priority_score < 0.2
    end

    test "returns error for non-list input" do
      assert {:error, :invalid_targets} = NetworkCoordinator.prioritize_targets("bad")
    end

    test "respects custom weight configuration" do
      targets = [
        %{
          host: "test.example.com",
          findings: [
            build_finding(:open_port, %{port: 80, severity: :medium})
          ]
        }
      ]

      {:ok, result_default} = NetworkCoordinator.prioritize_targets(targets)

      {:ok, result_custom} =
        NetworkCoordinator.prioritize_targets(targets, %{
          risk_weight: 0.9,
          exposure_weight: 0.1,
          freshness_weight: 0.0,
          confidence_weight: 0.0
        })

      # Both should produce valid results (scores may differ)
      assert length(result_default) == length(result_custom)
      assert hd(result_default).priority_score >= 0.0
      assert hd(result_custom).priority_score >= 0.0
    end
  end

  # ===== correlate_findings/2 =====

  describe "correlate_findings/2" do
    test "correlates findings from the same host" do
      findings = [
        build_finding(:open_port, %{host: "web.example.com", port: 80, service: "http"}),
        build_finding(:open_port, %{host: "web.example.com", port: 443, service: "https"}),
        build_finding(:ssl_issue, %{host: "web.example.com", port: 443, service: "https"})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      assert result.correlation_id =~ "corr_"
      assert result.total_findings == 3
      assert is_list(result.host_groups)
      assert is_list(result.correlations)
      assert %DateTime{} = result.correlated_at
    end

    test "groups findings by host" do
      findings = [
        build_finding(:open_port, %{host: "host-a.example.com", port: 80}),
        build_finding(:open_port, %{host: "host-a.example.com", port: 443}),
        build_finding(:open_port, %{host: "host-b.example.com", port: 80})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      host_keys = Enum.map(result.host_groups, & &1.key)
      assert "host-a.example.com" in host_keys
      assert "host-b.example.com" in host_keys
    end

    test "groups findings by port" do
      findings = [
        build_finding(:open_port, %{host: "a.example.com", port: 443}),
        build_finding(:open_port, %{host: "b.example.com", port: 443}),
        build_finding(:open_port, %{host: "c.example.com", port: 80})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      port_keys = Enum.map(result.port_groups, & &1.key)
      assert 443 in port_keys
    end

    test "groups findings by service" do
      findings = [
        build_finding(:service_identified, %{host: "a.example.com", port: 80, service: "http"}),
        build_finding(:service_identified, %{host: "b.example.com", port: 80, service: "http"}),
        build_finding(:service_identified, %{host: "c.example.com", port: 3306, service: "mysql"})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      service_keys = Enum.map(result.service_groups, & &1.key)
      assert "http" in service_keys
      assert "mysql" in service_keys
    end

    test "identifies correlation patterns" do
      findings = [
        build_finding(:open_port, %{host: "multi.example.com", port: 80, service: "http"}),
        build_finding(:open_port, %{host: "multi.example.com", port: 443, service: "https"}),
        build_finding(:open_port, %{host: "multi.example.com", port: 8080, service: "http-proxy"})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      assert result.pattern_count > 0
      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :multi_service_host in pattern_types
    end

    test "computes correlation strength" do
      findings = [
        build_finding(:open_port, %{host: "same.example.com", port: 443, service: "https"}),
        build_finding(:ssl_issue, %{host: "same.example.com", port: 443, service: "https"})
      ]

      {:ok, result} = NetworkCoordinator.correlate_findings(findings)

      # Same host + same port + same service should have high correlation
      if result.correlations != [] do
        strongest = hd(result.correlations)
        assert strongest.strength > 0.5
      end
    end

    test "respects correlation threshold" do
      findings = [
        build_finding(:open_port, %{host: "a.example.com", port: 80}),
        build_finding(:open_port, %{host: "b.example.com", port: 443})
      ]

      {:ok, result_strict} =
        NetworkCoordinator.correlate_findings(findings, %{correlation_threshold: 0.9})

      {:ok, result_loose} =
        NetworkCoordinator.correlate_findings(findings, %{
          correlation_threshold: 0.1,
          include_weak: true
        })

      assert result_strict.correlation_count <= result_loose.correlation_count
    end

    test "includes weak correlations when requested" do
      findings = [
        build_finding(:open_port, %{host: "a.example.com", port: 80}),
        build_finding(:open_port, %{host: "b.example.com", port: 80})
      ]

      {:ok, result} =
        NetworkCoordinator.correlate_findings(findings, %{include_weak: true})

      assert result.config.include_weak == true
    end

    test "handles empty findings list" do
      {:ok, result} = NetworkCoordinator.correlate_findings([])

      assert result.total_findings == 0
      assert result.correlations == []
      assert result.patterns == []
    end

    test "returns error for non-list input" do
      assert {:error, :invalid_findings} = NetworkCoordinator.correlate_findings("bad")
    end
  end

  # ===== Utility Functions =====

  describe "service_for_port/1" do
    test "returns service name for well-known ports" do
      assert NetworkCoordinator.service_for_port(80) == "http"
      assert NetworkCoordinator.service_for_port(443) == "https"
      assert NetworkCoordinator.service_for_port(22) == "ssh"
      assert NetworkCoordinator.service_for_port(3306) == "mysql"
      assert NetworkCoordinator.service_for_port(5432) == "postgresql"
    end

    test "returns nil for unknown ports" do
      assert NetworkCoordinator.service_for_port(12345) == nil
      assert NetworkCoordinator.service_for_port(65535) == nil
    end
  end

  describe "high_risk_ports/0" do
    test "returns a non-empty list of integers" do
      ports = NetworkCoordinator.high_risk_ports()

      assert is_list(ports)
      assert length(ports) > 0
      assert Enum.all?(ports, &is_integer/1)
    end

    test "includes commonly targeted ports" do
      ports = NetworkCoordinator.high_risk_ports()

      assert 22 in ports
      assert 3389 in ports
      assert 3306 in ports
    end
  end

  describe "dns_record_types/0" do
    test "returns supported DNS record types" do
      types = NetworkCoordinator.dns_record_types()

      assert is_list(types)
      assert :a in types
      assert :mx in types
      assert :ns in types
      assert :txt in types
    end
  end

  # ===== Helpers =====

  defp extract_all_findings(%{results: results}) do
    Enum.flat_map(results, &Map.get(&1, :findings, []))
  end
end
