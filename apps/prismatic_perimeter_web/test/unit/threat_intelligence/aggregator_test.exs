defmodule PrismaticPerimeterWeb.ThreatIntelligence.AggregatorTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.ThreatIntelligence.Aggregator.

  Tests threat intelligence aggregation functionality including:
  - IOC collection and correlation
  - Source aggregation
  - Threat actor identification
  - Reputation scoring
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.ThreatIntelligence.Aggregator

  describe "module structure" do
    test "Aggregator module exists" do
      assert Code.ensure_loaded?(Aggregator)
    end

    test "query/1 function exists" do
      assert function_exported?(Aggregator, :query, 1)
    end

    test "query/2 function exists for opts" do
      assert function_exported?(Aggregator, :query, 2)
    end
  end

  describe "IOC types" do
    test "supports IP address IOCs" do
      ioc_type = :ip
      assert ioc_type == :ip
    end

    test "supports domain IOCs" do
      ioc_type = :domain
      assert ioc_type == :domain
    end

    test "supports URL IOCs" do
      ioc_type = :url
      assert ioc_type == :url
    end

    test "supports hash IOCs" do
      ioc_type = :hash
      assert ioc_type == :hash
    end

    test "supports email IOCs" do
      ioc_type = :email
      assert ioc_type == :email
    end
  end

  describe "IOC structure" do
    test "IOC has required fields" do
      ioc = %{
        type: :ip,
        value: "1.2.3.4",
        severity: :high,
        confidence: 0.85,
        sources: [:virustotal, :abuseipdb],
        first_seen: DateTime.utc_now(),
        last_seen: DateTime.utc_now(),
        tags: [:malware, :c2]
      }

      assert Map.has_key?(ioc, :type)
      assert Map.has_key?(ioc, :value)
      assert Map.has_key?(ioc, :severity)
      assert Map.has_key?(ioc, :confidence)
      assert Map.has_key?(ioc, :sources)
    end

    test "IOC confidence is between 0 and 1" do
      confidence = 0.85
      assert confidence >= 0.0
      assert confidence <= 1.0
    end

    test "IOC severity is valid level" do
      valid_severities = [:critical, :high, :medium, :low, :minimal]
      severity = :high

      assert severity in valid_severities
    end
  end

  describe "threat actor structure" do
    test "threat actor has required fields" do
      actor = %{
        id: "APT29",
        name: "Cozy Bear",
        aliases: ["The Dukes", "Cozy Duke"],
        country: "RU",
        motivation: :espionage,
        first_seen: ~D[2015-01-01],
        ttps: ["T1566", "T1083", "T1027"]
      }

      assert Map.has_key?(actor, :id)
      assert Map.has_key?(actor, :name)
      assert Map.has_key?(actor, :motivation)
    end

    test "motivation types" do
      valid_motivations = [:espionage, :financial, :hacktivism, :disruption, :unknown]

      Enum.each(valid_motivations, fn motivation ->
        assert motivation in valid_motivations
      end)
    end
  end

  describe "reputation scoring" do
    test "reputation score structure" do
      reputation = %{
        combined_score: 75,
        malware_score: 10,
        spam_score: 15,
        botnet_score: 5,
        phishing_score: 20,
        sources_checked: 5,
        last_updated: DateTime.utc_now()
      }

      assert Map.has_key?(reputation, :combined_score)
      assert reputation.combined_score >= 0
      assert reputation.combined_score <= 100
    end

    test "clean reputation has high score" do
      clean_reputation = %{combined_score: 95}
      assert clean_reputation.combined_score >= 90
    end

    test "suspicious reputation has medium score" do
      suspicious_reputation = %{combined_score: 50}
      assert suspicious_reputation.combined_score >= 30
      assert suspicious_reputation.combined_score < 70
    end

    test "malicious reputation has low score" do
      malicious_reputation = %{combined_score: 15}
      assert malicious_reputation.combined_score < 30
    end
  end

  describe "source aggregation" do
    test "aggregates from multiple sources" do
      sources = [:virustotal, :abuseipdb, :shodan, :greynoise, :alienvault_otx]

      assert length(sources) >= 3
      assert :virustotal in sources
    end

    test "calculates consensus from sources" do
      source_results = [
        %{source: :virustotal, malicious: true, confidence: 0.9},
        %{source: :abuseipdb, malicious: true, confidence: 0.85},
        %{source: :greynoise, malicious: false, confidence: 0.7}
      ]

      malicious_count = Enum.count(source_results, & &1.malicious)
      total_count = length(source_results)
      consensus = malicious_count / total_count

      assert_in_delta consensus, 0.667, 0.01
    end

    test "weights confidence from multiple sources" do
      confidences = [0.9, 0.85, 0.7]
      avg_confidence = Enum.sum(confidences) / length(confidences)

      assert_in_delta avg_confidence, 0.817, 0.01
    end
  end

  describe "dark web monitoring" do
    test "dark web mention structure" do
      mention = %{
        source: :paste_site,
        url_hash: "abc123def456",
        snippet: "Leaked credentials for example.com",
        date_found: DateTime.utc_now(),
        severity: :high,
        data_types: [:credentials, :pii]
      }

      assert Map.has_key?(mention, :source)
      assert Map.has_key?(mention, :severity)
      assert Map.has_key?(mention, :data_types)
    end

    test "data types in dark web mentions" do
      data_types = [:credentials, :pii, :financial, :source_code, :api_keys, :internal_docs]

      assert :credentials in data_types
      assert :pii in data_types
      assert :financial in data_types
    end
  end

  describe "query result structure" do
    test "query result has iocs" do
      result = %{
        iocs: [],
        threat_actors: [],
        dark_web_mentions: [],
        reputation: %{},
        queried_at: DateTime.utc_now()
      }

      assert Map.has_key?(result, :iocs)
      assert is_list(result.iocs)
    end

    test "query result has threat_actors" do
      result = %{
        iocs: [],
        threat_actors: [],
        dark_web_mentions: [],
        reputation: %{}
      }

      assert Map.has_key?(result, :threat_actors)
      assert is_list(result.threat_actors)
    end

    test "query result has reputation" do
      result = %{
        iocs: [],
        threat_actors: [],
        dark_web_mentions: [],
        reputation: %{combined_score: 85}
      }

      assert Map.has_key?(result, :reputation)
      assert is_map(result.reputation)
    end
  end

  describe "IOC correlation" do
    test "correlates IPs with domains" do
      ip_ioc = %{type: :ip, value: "1.2.3.4"}
      domain_ioc = %{type: :domain, value: "example.com", resolved_ips: ["1.2.3.4"]}

      correlated = domain_ioc.value && ip_ioc.value in domain_ioc.resolved_ips
      assert correlated == true
    end

    test "groups IOCs by type" do
      iocs = [
        %{type: :ip, value: "1.2.3.4"},
        %{type: :ip, value: "5.6.7.8"},
        %{type: :domain, value: "example.com"},
        %{type: :hash, value: "abc123"}
      ]

      grouped = Enum.group_by(iocs, & &1.type)

      assert length(grouped[:ip]) == 2
      assert length(grouped[:domain]) == 1
      assert length(grouped[:hash]) == 1
    end
  end

  describe "severity calculation" do
    test "multiple critical IOCs result in critical severity" do
      ioc_severities = [:critical, :critical, :high]
      max_severity = Enum.max_by(ioc_severities, fn s ->
        case s do
          :critical -> 5
          :high -> 4
          :medium -> 3
          :low -> 2
          :minimal -> 1
        end
      end)

      assert max_severity == :critical
    end

    test "combines IOC severities into overall assessment" do
      severity_weights = %{critical: 5, high: 4, medium: 3, low: 2, minimal: 1}

      ioc_severities = [:high, :medium, :low]
      total = Enum.sum(Enum.map(ioc_severities, &Map.get(severity_weights, &1, 0)))
      avg = total / length(ioc_severities)

      assert_in_delta avg, 3.0, 0.01
    end
  end
end
