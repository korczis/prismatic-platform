defmodule PrismaticPerimeterWeb.Risk.EvidenceChainTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticPerimeterWeb.Risk.EvidenceChain.

  Tests the evidence chain system including:
  - Chain creation and management
  - Evidence addition and linking
  - Factor explanations
  - Audit trail generation
  - Integrity hashing
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Risk.EvidenceChain

  describe "new/1" do
    test "creates a new evidence chain for a domain" do
      chain = EvidenceChain.new("example.com")

      assert chain.domain == "example.com"
      assert %DateTime{} = chain.created_at
      assert %DateTime{} = chain.updated_at
      assert chain.total_evidence_count == 0
      assert is_nil(chain.hash)
    end

    test "initializes all risk factors with empty evidence" do
      chain = EvidenceChain.new("test.com")

      expected_factors = [
        :network_security,
        :application_security,
        :patching_cadence,
        :dns_email_security,
        :threat_intelligence,
        :compliance,
        :cloud_security
      ]

      for factor <- expected_factors do
        assert Map.has_key?(chain.factors, factor)
        factor_evidence = chain.factors[factor]
        assert factor_evidence.items == []
        assert factor_evidence.total_impact == 0.0
        assert factor_evidence.item_count == 0
      end
    end
  end

  describe "add_evidence/3" do
    test "adds evidence to a specific factor" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH port 22 exposed",
          severity: :high
        })

      assert chain.total_evidence_count == 1
      assert chain.factors[:network_security].item_count == 1
      assert length(chain.factors[:network_security].items) == 1
    end

    test "calculates impact based on severity and confidence" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Critical port exposed",
          severity: :critical,
          confidence: 0.95
        })

      item = List.first(chain.factors[:network_security].items)

      # Critical severity (1.0) * confidence (0.95) = 0.95
      assert_in_delta item.impact, 0.95, 0.01
    end

    test "adds multiple evidence items to the same factor" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Telnet exposed",
          severity: :critical
        })

      assert chain.total_evidence_count == 2
      assert chain.factors[:network_security].item_count == 2
    end

    test "updates total_impact for the factor" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high,
          confidence: 0.9
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Telnet exposed",
          severity: :medium,
          confidence: 0.8
        })

      # high (0.7) * 0.9 + medium (0.4) * 0.8 = 0.63 + 0.32 = 0.95
      expected_impact = 0.7 * 0.9 + 0.4 * 0.8
      assert_in_delta chain.factors[:network_security].total_impact, expected_impact, 0.01
    end

    test "ignores unknown risk factors" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:unknown_factor, %{
          source: :test,
          description: "Test evidence",
          severity: :low
        })

      assert chain.total_evidence_count == 0
    end

    test "generates unique evidence IDs" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Finding 1",
          severity: :low
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Finding 2",
          severity: :low
        })

      items = chain.factors[:network_security].items
      ids = Enum.map(items, & &1.id)

      assert length(Enum.uniq(ids)) == 2
    end

    test "uses provided finding_id when present" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          finding_id: "custom-id-123",
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })

      item = List.first(chain.factors[:network_security].items)
      assert item.id == "custom-id-123"
    end

    test "stores raw_data and metadata" do
      raw_data = %{port: 22, protocol: "ssh", banner: "OpenSSH 8.0"}
      metadata = %{scan_id: "scan-123", region: "us-east-1"}

      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high,
          raw_data: raw_data,
          metadata: metadata
        })

      item = List.first(chain.factors[:network_security].items)
      assert item.raw_data == raw_data
      assert item.metadata == metadata
    end

    test "stores corroborating sources" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high,
          corroborating_sources: [:censys, :nmap]
        })

      item = List.first(chain.factors[:network_security].items)
      assert item.corroborating_sources == [:censys, :nmap]
    end
  end

  describe "add_evidence_batch/3" do
    test "adds multiple evidence items at once" do
      evidence_list = [
        %{source: :shodan, description: "SSH exposed", severity: :high},
        %{source: :censys, description: "Telnet exposed", severity: :critical},
        %{source: :nmap, description: "FTP exposed", severity: :medium}
      ]

      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence_batch(:network_security, evidence_list)

      assert chain.total_evidence_count == 3
      assert chain.factors[:network_security].item_count == 3
    end
  end

  describe "explain_factor/2" do
    test "returns explanation for a factor with evidence" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed on port 22",
          severity: :high
        })

      {:ok, explanation} = EvidenceChain.explain_factor(chain, :network_security)

      assert explanation.factor == :network_security
      assert is_binary(explanation.summary)
      assert length(explanation.evidence_items) == 1
      assert is_float(explanation.total_impact)
      assert is_float(explanation.confidence)
      assert is_list(explanation.recommendations)
    end

    test "returns error for unknown factor" do
      chain = EvidenceChain.new("example.com")

      assert {:error, :unknown_factor} = EvidenceChain.explain_factor(chain, :unknown)
    end

    test "generates recommendations for high-impact factors" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Critical port exposed",
          severity: :critical
        })

      {:ok, explanation} = EvidenceChain.explain_factor(chain, :network_security)

      refute Enum.empty?(explanation.recommendations)
    end

    test "sorts evidence items by impact descending" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Low severity finding",
          severity: :low
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Critical finding",
          severity: :critical
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :nmap,
          description: "Medium finding",
          severity: :medium
        })

      {:ok, explanation} = EvidenceChain.explain_factor(chain, :network_security)

      impacts = Enum.map(explanation.evidence_items, & &1.impact)
      assert impacts == Enum.sort(impacts, :desc)
    end
  end

  describe "explain_all/1" do
    test "returns explanations for all factors" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :assessment,
          description: "NIS2 gap",
          severity: :medium
        })

      {:ok, explanations} = EvidenceChain.explain_all(chain)

      assert length(explanations) == 7
      factors = Enum.map(explanations, & &1.factor)

      assert :network_security in factors
      assert :compliance in factors
    end

    test "sorts explanations by total_impact descending" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Critical finding",
          severity: :critical
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :assessment,
          description: "Low finding",
          severity: :low
        })

      {:ok, explanations} = EvidenceChain.explain_all(chain)

      impacts = Enum.map(explanations, & &1.total_impact)
      assert impacts == Enum.sort(impacts, :desc)
    end
  end

  describe "audit_trail/1" do
    test "returns audit entries for all evidence" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :assessment,
          description: "NIS2 gap",
          severity: :medium
        })

      {:ok, audit} = EvidenceChain.audit_trail(chain)

      assert length(audit) == 2

      for entry <- audit do
        assert is_binary(entry.id)
        assert %DateTime{} = entry.timestamp
        assert is_atom(entry.factor)
        assert is_atom(entry.source)
        assert is_binary(entry.description)
        assert is_float(entry.impact)
        assert is_binary(entry.hash)
      end
    end

    test "sorts audit entries by timestamp descending" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "First finding",
          severity: :high
        })

      # Small delay to ensure different timestamps
      Process.sleep(10)

      chain =
        chain
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Second finding",
          severity: :medium
        })

      {:ok, audit} = EvidenceChain.audit_trail(chain)

      timestamps = Enum.map(audit, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  describe "link_evidence/4" do
    test "links two evidence items with a relationship" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          finding_id: "evidence-1",
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          finding_id: "evidence-2",
          source: :assessment,
          description: "Related compliance gap",
          severity: :medium
        })
        |> EvidenceChain.link_evidence("evidence-1", "evidence-2", :causes)

      # Verify link was created in metadata
      item =
        chain.factors[:network_security].items
        |> Enum.find(fn i -> i.id == "evidence-1" end)

      assert item.metadata[:links] == [{"evidence-2", :causes}]
    end

    test "handles missing source evidence gracefully" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:compliance, %{
          finding_id: "evidence-2",
          source: :assessment,
          description: "Some finding",
          severity: :medium
        })
        |> EvidenceChain.link_evidence("nonexistent", "evidence-2", :causes)

      # Chain should remain unchanged
      assert chain.total_evidence_count == 1
    end
  end

  describe "stats/1" do
    test "returns comprehensive statistics" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Telnet exposed",
          severity: :critical
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :assessment,
          description: "NIS2 gap",
          severity: :medium
        })

      {:ok, stats} = EvidenceChain.stats(chain)

      assert stats.domain == "example.com"
      assert stats.total_evidence_count == 3
      assert Map.has_key?(stats.factors, :network_security)
      assert stats.factors[:network_security].item_count == 2
      assert stats.factors[:network_security].sources == [:censys, :shodan]
    end
  end

  describe "calculate_hash/1" do
    test "generates integrity hash" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.calculate_hash()

      assert is_binary(chain.hash)
      assert String.length(chain.hash) == 64
      assert String.match?(chain.hash, ~r/^[a-f0-9]+$/)
    end

    test "different evidence produces different hashes" do
      chain1 =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.calculate_hash()

      chain2 =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Telnet exposed",
          severity: :critical
        })
        |> EvidenceChain.calculate_hash()

      assert chain1.hash != chain2.hash
    end
  end

  describe "get_factor_evidence/2" do
    test "returns evidence items for a factor" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })

      {:ok, items} = EvidenceChain.get_factor_evidence(chain, :network_security)

      assert length(items) == 1
      assert List.first(items).source == :shodan
    end

    test "returns error for unknown factor" do
      chain = EvidenceChain.new("example.com")

      assert {:error, :unknown_factor} = EvidenceChain.get_factor_evidence(chain, :unknown)
    end
  end

  describe "get_evidence_by_source/2" do
    test "returns evidence from a specific source" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Telnet exposed",
          severity: :critical
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :shodan,
          description: "Another Shodan finding",
          severity: :medium
        })

      {:ok, items} = EvidenceChain.get_evidence_by_source(chain, :shodan)

      assert length(items) == 2
      assert Enum.all?(items, fn i -> i.source == :shodan end)
    end
  end

  describe "get_evidence_by_severity/2" do
    test "returns evidence with specific severity" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Critical finding",
          severity: :critical
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "High finding",
          severity: :high
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :assessment,
          description: "Another critical",
          severity: :critical
        })

      {:ok, critical_items} = EvidenceChain.get_evidence_by_severity(chain, :critical)

      assert length(critical_items) == 2
      assert Enum.all?(critical_items, fn i -> i.severity == :critical end)
    end
  end

  describe "risk_factors/0" do
    test "returns all risk factor definitions" do
      factors = EvidenceChain.risk_factors()

      assert Map.has_key?(factors, :network_security)
      assert Map.has_key?(factors, :application_security)
      assert Map.has_key?(factors, :patching_cadence)
      assert Map.has_key?(factors, :dns_email_security)
      assert Map.has_key?(factors, :threat_intelligence)
      assert Map.has_key?(factors, :compliance)
      assert Map.has_key?(factors, :cloud_security)
    end

    test "all factors have weight and name" do
      factors = EvidenceChain.risk_factors()

      for {_key, factor} <- factors do
        assert is_float(factor.weight)
        assert is_binary(factor.name)
      end
    end

    test "factor weights sum to 1.0" do
      factors = EvidenceChain.risk_factors()

      total_weight =
        factors
        |> Enum.map(fn {_k, v} -> v.weight end)
        |> Enum.sum()

      assert_in_delta total_weight, 1.0, 0.001
    end
  end

  describe "to_map/1" do
    test "converts chain to serializable map" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "SSH exposed",
          severity: :high
        })
        |> EvidenceChain.calculate_hash()

      map = EvidenceChain.to_map(chain)

      assert is_map(map)
      assert map.domain == "example.com"
      assert is_binary(map.created_at)
      assert is_binary(map.updated_at)
      assert map.total_evidence_count == 1
      assert is_binary(map.hash)
      assert is_map(map.factors)
    end

    test "timestamps are ISO8601 strings" do
      chain = EvidenceChain.new("example.com")
      map = EvidenceChain.to_map(chain)

      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
      assert {:ok, _, _} = DateTime.from_iso8601(map.updated_at)
    end
  end

  describe "confidence calculation" do
    test "confidence increases with multiple sources" do
      chain_single =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Finding 1",
          severity: :high,
          confidence: 0.8
        })

      chain_multi =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :shodan,
          description: "Finding 1",
          severity: :high,
          confidence: 0.8
        })
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :censys,
          description: "Finding 2",
          severity: :high,
          confidence: 0.8
        })

      single_confidence = chain_single.factors[:network_security].confidence
      multi_confidence = chain_multi.factors[:network_security].confidence

      assert multi_confidence > single_confidence
    end
  end

  describe "severity impact" do
    test "critical severity has highest impact" do
      chain =
        EvidenceChain.new("example.com")
        |> EvidenceChain.add_evidence(:network_security, %{
          source: :test,
          description: "Critical",
          severity: :critical,
          confidence: 1.0
        })
        |> EvidenceChain.add_evidence(:compliance, %{
          source: :test,
          description: "Low",
          severity: :low,
          confidence: 1.0
        })

      critical_item = List.first(chain.factors[:network_security].items)
      low_item = List.first(chain.factors[:compliance].items)

      assert critical_item.impact > low_item.impact
    end
  end
end
