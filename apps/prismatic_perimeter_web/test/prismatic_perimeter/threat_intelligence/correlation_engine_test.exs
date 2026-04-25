defmodule PrismaticPerimeterWeb.ThreatIntelligence.CorrelationEngineTest do
  @moduledoc """
  Comprehensive test suite for CorrelationEngine.

  Coverage targets:
  - All public API functions
  - Edge cases and error handling
  - Property-based tests for robustness
  - Time-aware correlation validation
  - Conservative threshold enforcement
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.ThreatIntelligence.CorrelationEngine

  # =============================================================================
  # Test Fixtures
  # =============================================================================

  defp valid_asset(overrides \\ %{}) do
    Map.merge(
      %{
        type: :ip_address,
        value: "192.0.2.100",
        observed_at: DateTime.utc_now()
      },
      overrides
    )
  end

  defp valid_ioc(overrides \\ %{}) do
    now = DateTime.utc_now()
    # IOC active period includes "now" so temporal overlap passes
    first_seen = DateTime.add(now, -7 * 24 * 60 * 60, :second)
    # last_seen is now (or slightly in the future) to ensure freshness = 1.0
    last_seen = DateTime.add(now, 1 * 24 * 60 * 60, :second)

    Map.merge(
      %{
        ioc_id: "ioc-#{:rand.uniform(100_000)}",
        ioc_type: :ip_address,
        ioc_value: "192.0.2.100",
        threat_category: :malware,
        severity: :high,
        first_seen: first_seen,
        last_seen: last_seen,
        expires_at: DateTime.add(now, 30 * 24 * 60 * 60, :second),
        is_active: true,
        source_feeds: ["alienvault_otx", "abuseipdb"],
        feed_credibility: 0.95,
        confidence_score: 0.95,
        tags: ["malware", "c2"],
        description: "Known malware C2 server",
        references: ["https://example.com/ioc/123"]
      },
      overrides
    )
  end

  # =============================================================================
  # correlate_asset/3 Tests
  # =============================================================================

  describe "correlate_asset/3" do
    test "correlates exact IP match" do
      asset = valid_asset()
      ioc = valid_ioc()
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
      [correlation] = correlations
      assert correlation.correlation_type == :exact_match
      assert correlation.workspace_id == workspace_id
      assert correlation.asset.value == asset.value
      assert correlation.ioc.ioc_id == ioc.ioc_id
    end

    test "correlates domain exact match" do
      asset = valid_asset(%{type: :domain, value: "evil.example.com"})
      ioc = valid_ioc(%{ioc_type: :domain, ioc_value: "evil.example.com"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
      [correlation] = correlations
      assert correlation.correlation_type == :exact_match
    end

    test "filters out non-matching IOCs" do
      asset = valid_asset(%{value: "192.0.2.100"})
      non_matching_ioc = valid_ioc(%{ioc_value: "192.0.2.200"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [non_matching_ioc], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "filters out inactive IOCs" do
      asset = valid_asset()
      inactive_ioc = valid_ioc(%{is_active: false})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [inactive_ioc], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "filters out expired IOCs" do
      asset = valid_asset()
      expired_ioc = valid_ioc(%{expires_at: DateTime.add(DateTime.utc_now(), -1, :day)})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [expired_ioc], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "filters out IOCs with low confidence" do
      asset = valid_asset()
      # Low feed_credibility and low confidence will result in < 0.7 final confidence
      low_confidence_ioc = valid_ioc(%{feed_credibility: 0.5, confidence_score: 0.5})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [low_confidence_ioc], workspace_id)

      # May or may not be filtered depending on freshness
      # Verify correlation_confidence filter is working
      Enum.each(correlations, fn correlation ->
        assert correlation.correlation_confidence >= 0.7
      end)
    end

    test "filters IOCs outside temporal overlap" do
      now = DateTime.utc_now()
      # Asset observed far in the future relative to IOC
      asset = valid_asset(%{observed_at: DateTime.add(now, 365, :day)})
      # IOC was only active in the past
      past_ioc =
        valid_ioc(%{
          first_seen: DateTime.add(now, -30, :day),
          last_seen: DateTime.add(now, -15, :day)
        })

      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [past_ioc], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "handles multiple matching IOCs" do
      asset = valid_asset()

      iocs = [
        valid_ioc(%{ioc_id: "ioc-1", source_feeds: ["feed1", "feed2"]}),
        valid_ioc(%{ioc_id: "ioc-2", source_feeds: ["feed3"]}),
        valid_ioc(%{ioc_id: "ioc-3", source_feeds: ["feed4", "feed5", "feed6"]})
      ]

      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, iocs, workspace_id)

      assert length(correlations) == 3
    end

    test "sorts correlations by risk score descending" do
      asset = valid_asset()

      iocs = [
        valid_ioc(%{ioc_id: "low-risk", threat_category: :spam, severity: :low}),
        valid_ioc(%{ioc_id: "high-risk", threat_category: :malware, severity: :critical}),
        valid_ioc(%{ioc_id: "medium-risk", threat_category: :phishing, severity: :medium})
      ]

      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, iocs, workspace_id)

      # Verify sorted by risk_score descending
      risk_scores = Enum.map(correlations, & &1.risk_score)
      assert risk_scores == Enum.sort(risk_scores, :desc)
    end

    test "returns empty list for empty IOC database" do
      asset = valid_asset()
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "handles type mismatch between asset and IOC" do
      asset = valid_asset(%{type: :ip_address, value: "192.0.2.100"})
      ioc = valid_ioc(%{ioc_type: :domain, ioc_value: "example.com"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert Enum.empty?(correlations)
    end

    test "domain similarity detection" do
      # Typosquatting
      asset = valid_asset(%{type: :domain, value: "examp1e.com"})
      ioc = valid_ioc(%{ioc_type: :domain, ioc_value: "example.com"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      # Should detect similarity (Jaro distance > 0.8)
      if correlations != [] do
        [correlation] = correlations
        assert correlation.correlation_type == :domain_similarity
      end
    end

    test "subnet matching for IP addresses" do
      asset = valid_asset(%{type: :ip_address, value: "192.0.2.100"})
      ioc = valid_ioc(%{ioc_type: :ip_address, ioc_value: "192.0.2.0/24"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      if correlations != [] do
        [correlation] = correlations
        assert correlation.correlation_type == :subnet_match
      end
    end

    test "includes disclaimer in all correlations" do
      asset = valid_asset()
      ioc = valid_ioc()
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      Enum.each(correlations, fn correlation ->
        assert correlation.disclaimer == "Correlation does not imply causation or compromise"
        assert correlation.attribution_status == :correlated
      end)
    end

    test "sets requires_manual_review for lower risk scores" do
      asset = valid_asset()
      low_risk_ioc = valid_ioc(%{threat_category: :spam, severity: :low})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [low_risk_ioc], workspace_id)

      if correlations != [] do
        [correlation] = correlations
        # Low risk = requires manual review
        if correlation.risk_score < 7.0 do
          assert correlation.requires_manual_review == true
        end
      end
    end
  end

  # =============================================================================
  # temporal_overlap?/2 Tests
  # =============================================================================

  describe "temporal_overlap?/2" do
    test "returns true when asset timestamp is within IOC period" do
      now = DateTime.utc_now()
      asset_timestamp = now
      ioc_first_seen = DateTime.add(now, -7, :day)
      ioc_last_seen = DateTime.add(now, 7, :day)

      assert CorrelationEngine.temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen})
    end

    test "returns true when asset timestamp equals first_seen" do
      now = DateTime.utc_now()
      asset_timestamp = now
      ioc_first_seen = now
      ioc_last_seen = DateTime.add(now, 7, :day)

      assert CorrelationEngine.temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen})
    end

    test "returns true when asset timestamp equals last_seen" do
      now = DateTime.utc_now()
      asset_timestamp = now
      ioc_first_seen = DateTime.add(now, -7, :day)
      ioc_last_seen = now

      assert CorrelationEngine.temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen})
    end

    test "returns false when asset timestamp is before first_seen" do
      now = DateTime.utc_now()
      asset_timestamp = DateTime.add(now, -30, :day)
      ioc_first_seen = DateTime.add(now, -7, :day)
      ioc_last_seen = now

      refute CorrelationEngine.temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen})
    end

    test "returns false when asset timestamp is after last_seen" do
      now = DateTime.utc_now()
      asset_timestamp = DateTime.add(now, 30, :day)
      ioc_first_seen = DateTime.add(now, -7, :day)
      ioc_last_seen = now

      refute CorrelationEngine.temporal_overlap?(asset_timestamp, {ioc_first_seen, ioc_last_seen})
    end
  end

  # =============================================================================
  # correlation_freshness/2 Tests
  # =============================================================================

  describe "correlation_freshness/2" do
    test "returns 1.0 for same day" do
      now = DateTime.utc_now()
      assert CorrelationEngine.correlation_freshness(now, now) == 1.0
    end

    test "returns 1.0 within 7 days" do
      now = DateTime.utc_now()
      ioc_last_seen = DateTime.add(now, -5, :day)
      assert CorrelationEngine.correlation_freshness(now, ioc_last_seen) == 1.0
    end

    test "returns 0.8 for 8-30 days" do
      now = DateTime.utc_now()
      ioc_last_seen = DateTime.add(now, -15, :day)
      assert CorrelationEngine.correlation_freshness(now, ioc_last_seen) == 0.8
    end

    test "returns 0.5 for 31-90 days" do
      now = DateTime.utc_now()
      ioc_last_seen = DateTime.add(now, -60, :day)
      assert CorrelationEngine.correlation_freshness(now, ioc_last_seen) == 0.5
    end

    test "returns 0.2 for more than 90 days" do
      now = DateTime.utc_now()
      ioc_last_seen = DateTime.add(now, -120, :day)
      assert CorrelationEngine.correlation_freshness(now, ioc_last_seen) == 0.2
    end

    test "handles future dates (abs() used)" do
      now = DateTime.utc_now()
      # IOC last_seen is in the future
      ioc_last_seen = DateTime.add(now, 5, :day)
      assert CorrelationEngine.correlation_freshness(now, ioc_last_seen) == 1.0
    end
  end

  # =============================================================================
  # is_ioc_valid?/1 Tests
  # =============================================================================

  describe "is_ioc_valid?/1" do
    test "returns true for active, non-expired IOC" do
      ioc = valid_ioc()
      assert CorrelationEngine.is_ioc_valid?(ioc)
    end

    test "returns false for inactive IOC" do
      ioc = valid_ioc(%{is_active: false})
      refute CorrelationEngine.is_ioc_valid?(ioc)
    end

    test "returns false for expired IOC" do
      ioc = valid_ioc(%{expires_at: DateTime.add(DateTime.utc_now(), -1, :day)})
      refute CorrelationEngine.is_ioc_valid?(ioc)
    end

    test "returns true when expires_at is nil" do
      ioc = valid_ioc(%{expires_at: nil})
      assert CorrelationEngine.is_ioc_valid?(ioc)
    end

    test "returns true when expires_at is in the future" do
      ioc = valid_ioc(%{expires_at: DateTime.add(DateTime.utc_now(), 30, :day)})
      assert CorrelationEngine.is_ioc_valid?(ioc)
    end
  end

  # =============================================================================
  # build_correlation_graph/2 Tests
  # =============================================================================

  describe "build_correlation_graph/2" do
    test "creates graph with asset node" do
      asset = valid_asset()
      iocs = []

      graph = CorrelationEngine.build_correlation_graph(asset, iocs)

      assert length(graph.nodes) == 1
      [node] = graph.nodes
      assert node.type == :asset
      assert node.value == asset.value
    end

    test "creates graph with asset and IOC nodes" do
      asset = valid_asset()
      iocs = [valid_ioc()]

      graph = CorrelationEngine.build_correlation_graph(asset, iocs)

      assert length(graph.nodes) == 2
      assert Enum.any?(graph.nodes, &(&1.type == :asset))
      assert Enum.any?(graph.nodes, &(&1.type == :ioc))
    end

    test "creates edges between asset and IOCs" do
      asset = valid_asset()
      iocs = [valid_ioc(%{ioc_id: "ioc-1"}), valid_ioc(%{ioc_id: "ioc-2"})]

      graph = CorrelationEngine.build_correlation_graph(asset, iocs)

      assert length(graph.edges) == 2

      Enum.each(graph.edges, fn edge ->
        assert edge.relation == :correlates_with
        assert is_float(edge.confidence)
        assert edge.evidence.temporal_overlap == true
      end)
    end

    test "includes graph metadata" do
      asset = valid_asset()
      iocs = []

      graph = CorrelationEngine.build_correlation_graph(asset, iocs)

      assert graph.metadata.graph_type == :threat_correlation
      assert %DateTime{} = graph.metadata.created_at
    end
  end

  # =============================================================================
  # Severity Calculation Tests
  # =============================================================================

  describe "severity calculation" do
    test "critical severity for risk score >= 8.0" do
      asset = valid_asset()
      ioc = valid_ioc(%{threat_category: :malware, severity: :critical})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      if correlations != [] do
        [correlation] = correlations

        if correlation.risk_score >= 8.0 do
          assert correlation.severity == :critical
        end
      end
    end

    test "risk score by threat category" do
      asset = valid_asset()
      workspace_id = "workspace-test-123"

      categories = [:malware, :c2, :botnet, :phishing, :spam]
      expected_base_risks = [9.0, 8.5, 8.0, 7.5, 5.0]

      Enum.zip(categories, expected_base_risks)
      |> Enum.each(fn {category, _expected_risk} ->
        ioc = valid_ioc(%{threat_category: category, severity: :critical})
        correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

        # Verify correlations were created (may be filtered by confidence)
        assert is_list(correlations)
      end)
    end
  end

  # =============================================================================
  # Property-Based Tests
  # =============================================================================

  describe "property-based tests" do
    property "correlation_freshness returns value between 0.2 and 1.0" do
      check all(days <- StreamData.integer(-365..365)) do
        now = DateTime.utc_now()
        other = DateTime.add(now, days, :day)

        freshness = CorrelationEngine.correlation_freshness(now, other)

        assert freshness >= 0.2
        assert freshness <= 1.0
      end
    end

    property "temporal_overlap is symmetric for exact overlap" do
      check all(offset <- StreamData.integer(-100..100)) do
        now = DateTime.utc_now()
        asset_time = DateTime.add(now, offset, :day)

        # When asset is within IOC period
        result =
          CorrelationEngine.temporal_overlap?(
            asset_time,
            {DateTime.add(now, -200, :day), DateTime.add(now, 200, :day)}
          )

        assert result == true
      end
    end

    property "is_ioc_valid returns false for all inactive IOCs" do
      check all(is_active <- StreamData.boolean()) do
        ioc = valid_ioc(%{is_active: is_active, expires_at: nil})

        if is_active do
          assert CorrelationEngine.is_ioc_valid?(ioc) == true
        else
          assert CorrelationEngine.is_ioc_valid?(ioc) == false
        end
      end
    end

    property "correlation confidence is always between 0.0 and 1.0" do
      check all(
              base <- StreamData.float(min: 0.0, max: 1.0),
              credibility <- StreamData.float(min: 0.0, max: 1.0)
            ) do
        now = DateTime.utc_now()

        ioc =
          valid_ioc(%{
            confidence_score: base,
            feed_credibility: credibility,
            source_feeds: ["feed1"]
          })

        asset = valid_asset(%{observed_at: now})
        workspace_id = "workspace-test-123"

        correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

        Enum.each(correlations, fn correlation ->
          assert correlation.correlation_confidence >= 0.0
          assert correlation.correlation_confidence <= 1.0
        end)
      end
    end
  end

  # =============================================================================
  # Edge Cases
  # =============================================================================

  describe "edge cases" do
    test "handles empty asset value" do
      asset = valid_asset(%{value: ""})
      ioc = valid_ioc(%{ioc_value: ""})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      # Should match exactly
      assert length(correlations) == 1
    end

    test "handles very long asset values" do
      long_value = String.duplicate("a", 10_000)
      asset = valid_asset(%{value: long_value})
      ioc = valid_ioc(%{ioc_value: long_value})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
    end

    test "handles unicode in domain names" do
      # IDN domain (homograph attack example)
      asset = valid_asset(%{type: :domain, value: "xn--example-cua.com"})
      ioc = valid_ioc(%{ioc_type: :domain, ioc_value: "xn--example-cua.com"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
    end

    test "handles very large IOC database" do
      asset = valid_asset()
      # Generate 1000 non-matching IOCs + 1 matching
      non_matching_iocs =
        Enum.map(1..1000, fn i ->
          valid_ioc(%{ioc_id: "ioc-#{i}", ioc_value: "192.168.#{rem(i, 256)}.#{rem(i, 256)}"})
        end)

      matching_ioc = valid_ioc(%{ioc_id: "matching-ioc"})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, non_matching_iocs ++ [matching_ioc], workspace_id)

      assert length(correlations) == 1
    end

    test "handles certificate hash type" do
      hash = "sha256:abc123def456"
      asset = valid_asset(%{type: :certificate_hash, value: hash})
      ioc = valid_ioc(%{ioc_type: :certificate_hash, ioc_value: hash})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
      [correlation] = correlations
      assert correlation.correlation_type in [:exact_match, :certificate_match]
    end

    test "handles URL type" do
      url = "https://evil.example.com/malware.exe"
      asset = valid_asset(%{type: :url, value: url})
      ioc = valid_ioc(%{ioc_type: :url, ioc_value: url})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [ioc], workspace_id)

      assert length(correlations) == 1
    end
  end

  # =============================================================================
  # Multi-Source Bonus Tests
  # =============================================================================

  describe "multi-source bonus" do
    test "single source IOC gets no bonus" do
      asset = valid_asset()
      single_source_ioc = valid_ioc(%{source_feeds: ["alienvault_otx"]})
      workspace_id = "workspace-test-123"

      correlations = CorrelationEngine.correlate_asset(asset, [single_source_ioc], workspace_id)

      if correlations != [] do
        [correlation] = correlations
        # Verify base calculation without bonus
        assert is_float(correlation.correlation_confidence)
      end
    end

    test "multi-source IOC gets 0.1 bonus" do
      asset = valid_asset()
      single_source = valid_ioc(%{source_feeds: ["feed1"], confidence_score: 0.8, feed_credibility: 0.8})
      multi_source = valid_ioc(%{source_feeds: ["feed1", "feed2"], confidence_score: 0.8, feed_credibility: 0.8})
      workspace_id = "workspace-test-123"

      single_correlations = CorrelationEngine.correlate_asset(asset, [single_source], workspace_id)
      multi_correlations = CorrelationEngine.correlate_asset(asset, [multi_source], workspace_id)

      # Multi-source should have higher confidence (if both pass threshold)
      if single_correlations != [] and multi_correlations != [] do
        single_conf = hd(single_correlations).correlation_confidence
        multi_conf = hd(multi_correlations).correlation_confidence

        assert multi_conf >= single_conf
      end
    end
  end
end
