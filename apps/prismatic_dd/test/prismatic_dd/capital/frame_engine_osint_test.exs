defmodule PrismaticDd.Capital.FrameEngineOsintTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.FrameEngine

  @base_intake %{
    transaction_type: :acquisition,
    capital_size_range: :range_10m_50m,
    jurisdiction: "Czech Republic",
    target_entity: "Acme Corp s.r.o.",
    stakeholders: ["Jan Novak", "Eva Svobodova"],
    risk_hypothesis:
      "Target entity has undisclosed liabilities from 2023 restructuring that may significantly affect valuation and deal terms",
    urgency_level: :standard,
    confidentiality_level: :standard
  }

  @legal_finding_critical %{
    title: "Court Proceedings Active",
    category: :legal,
    risk_level: :critical,
    confidence: 0.95,
    source_type: :court,
    source_ref: "justice.cz/case/123"
  }

  @legal_finding_high %{
    title: "Pending Regulatory Action",
    category: :legal,
    risk_level: :high,
    confidence: 0.85,
    source_type: :registry,
    source_ref: "ares.gov.cz/ico/12345"
  }

  @financial_finding_critical %{
    title: "Major Tax Liability",
    category: :financial,
    risk_level: :critical,
    confidence: 0.90,
    source_type: :financial_records,
    source_ref: "insolvencni-rejstrik.cz/123"
  }

  @financial_finding_high %{
    title: "Revenue Inconsistency",
    category: :financial,
    risk_level: :high,
    confidence: 0.80,
    source_type: :financial_records,
    source_ref: "or.justice.cz/annual-report/456"
  }

  @reputation_finding_critical %{
    title: "Fraud Allegations in Media",
    category: :reputation,
    risk_level: :critical,
    confidence: 0.88,
    source_type: :news,
    source_ref: "idnes.cz/article/12345"
  }

  @reputation_finding_high %{
    title: "Negative Press Coverage",
    category: :reputation,
    risk_level: :high,
    confidence: 0.75,
    source_type: :news,
    source_ref: "aktualne.cz/article/67890"
  }

  @reputation_finding_medium %{
    title: "Employee Complaints",
    category: :reputation,
    risk_level: :medium,
    confidence: 0.65,
    source_type: :social,
    source_ref: "glassdoor.com/review/789"
  }

  @relationships_finding_critical %{
    title: "Hidden Ownership Structure",
    category: :relationships,
    risk_level: :critical,
    confidence: 0.92,
    source_type: :registry,
    source_ref: "or.justice.cz/ownership/chain"
  }

  @relationships_finding_high %{
    title: "Sanctioned Entity Connection",
    category: :relationships,
    risk_level: :high,
    confidence: 0.70,
    source_type: :registry,
    source_ref: "sanctionslist.eu/entity/456"
  }

  @activity_finding_high %{
    title: "Unusual Transaction Pattern",
    category: :activity,
    risk_level: :high,
    confidence: 0.82,
    source_type: :financial_records,
    source_ref: "monitor/txn/pattern/001"
  }

  @identity_finding_low %{
    title: "Company Registration Confirmed",
    category: :identity,
    risk_level: :low,
    confidence: 0.99,
    source_type: :registry,
    source_ref: "ares.gov.cz/basic/12345"
  }

  describe "version fields with OSINT" do
    test "OSINT-enhanced frame has same engine_version as non-OSINT frame" do
      frame_plain = FrameEngine.generate("case-plain", @base_intake)
      frame_osint = FrameEngine.generate("case-osint-ver", @base_intake, [@legal_finding_critical])

      assert frame_plain.engine_version == frame_osint.engine_version
      assert frame_plain.scoring_hash == frame_osint.scoring_hash
    end

    test "version fields survive serialization roundtrip with OSINT" do
      frame =
        FrameEngine.generate("case-rt-ver", @base_intake, [
          @legal_finding_critical,
          @financial_finding_high
        ])

      map = Frame.to_map(frame)
      restored = Frame.from_map(map)

      assert restored.engine_version == frame.engine_version
      assert restored.scoring_hash == frame.scoring_hash
    end
  end

  describe "backward compatibility (generate/2)" do
    test "generate/2 returns a frame without OSINT fields set" do
      frame = FrameEngine.generate("case-compat", @base_intake)
      assert %Frame{} = frame
      assert frame.osint_enhanced == false
      assert frame.findings_hash == nil
      assert frame.osint_findings_summary == nil
    end

    test "generate/2 produces identical scores to generate/3 with empty findings" do
      frame2 = FrameEngine.generate("case-a", @base_intake)
      frame3 = FrameEngine.generate("case-a", @base_intake, [])

      assert frame2.structural_fragility_score == frame3.structural_fragility_score
      assert frame2.reputational_instability_score == frame3.reputational_instability_score
      assert frame2.recommendation == frame3.recommendation
      assert frame2.inputs_hash == frame3.inputs_hash
    end
  end

  describe "generate/3 with OSINT findings" do
    test "sets osint_enhanced to true when findings provided" do
      frame = FrameEngine.generate("case-osint", @base_intake, [@legal_finding_critical])
      assert frame.osint_enhanced == true
    end

    test "sets findings_hash when findings provided" do
      frame = FrameEngine.generate("case-osint", @base_intake, [@legal_finding_critical])
      assert is_binary(frame.findings_hash)
      assert frame.findings_hash != ""
    end

    test "sets osint_findings_summary when findings provided" do
      frame =
        FrameEngine.generate("case-osint", @base_intake, [
          @legal_finding_critical,
          @financial_finding_high
        ])

      assert is_map(frame.osint_findings_summary)
      assert frame.osint_findings_summary.total_findings == 2
      assert is_map(frame.osint_findings_summary.by_category)
      assert is_map(frame.osint_findings_summary.by_risk_level)
      assert is_number(frame.osint_findings_summary.avg_confidence)
    end

    test "osint_enhanced is false when findings list is empty" do
      frame = FrameEngine.generate("case-no-osint", @base_intake, [])
      assert frame.osint_enhanced == false
      assert frame.findings_hash == nil
      assert frame.osint_findings_summary == nil
    end
  end

  describe "determinism with OSINT" do
    test "same intake + findings produces identical frame" do
      findings = [@legal_finding_critical, @financial_finding_high]
      frame1 = FrameEngine.generate("case-det", @base_intake, findings)
      frame2 = FrameEngine.generate("case-det", @base_intake, findings)

      assert frame1.structural_fragility_score == frame2.structural_fragility_score
      assert frame1.reputational_instability_score == frame2.reputational_instability_score
      assert frame1.recommendation == frame2.recommendation
      assert frame1.findings_hash == frame2.findings_hash
      assert frame1.osint_findings_summary == frame2.osint_findings_summary
      assert frame1.red_flags == frame2.red_flags
    end

    test "findings hash is deterministic" do
      findings = [@legal_finding_critical, @reputation_finding_high]
      hash1 = FrameEngine.compute_findings_hash(findings)
      hash2 = FrameEngine.compute_findings_hash(findings)
      assert hash1 == hash2
    end

    test "different findings produce different hash" do
      hash1 = FrameEngine.compute_findings_hash([@legal_finding_critical])
      hash2 = FrameEngine.compute_findings_hash([@financial_finding_critical])
      refute hash1 == hash2
    end
  end

  describe "normalize_findings/1" do
    test "filters out findings below confidence threshold" do
      low_confidence = %{
        title: "Weak Signal",
        category: :identity,
        risk_level: :low,
        confidence: 0.1,
        source_type: :social,
        source_ref: "weak/signal"
      }

      result = FrameEngine.normalize_findings([low_confidence, @legal_finding_critical])
      assert length(result) == 1
    end

    test "sorts findings by category + title" do
      findings = [
        @reputation_finding_high,
        @legal_finding_critical,
        @financial_finding_critical
      ]

      result = FrameEngine.normalize_findings(findings)
      categories = Enum.map(result, fn f -> to_string(Map.get(f, :category)) end)
      assert categories == Enum.sort(categories)
    end

    test "returns empty list for non-list input" do
      assert FrameEngine.normalize_findings(nil) == []
      assert FrameEngine.normalize_findings("not a list") == []
    end

    test "handles empty list" do
      assert FrameEngine.normalize_findings([]) == []
    end

    test "confidence at exactly threshold is included" do
      at_threshold = %{
        title: "Threshold Finding",
        category: :identity,
        risk_level: :low,
        confidence: 0.3,
        source_type: :registry,
        source_ref: "threshold"
      }

      result = FrameEngine.normalize_findings([at_threshold])
      assert length(result) == 1
    end
  end

  describe "compute_osint_adjustments/1" do
    test "returns {0, 0} for empty findings" do
      assert FrameEngine.compute_osint_adjustments([]) == {0, 0}
    end

    test "legal critical finding increases structural score" do
      {structural, _reputational} =
        FrameEngine.compute_osint_adjustments([@legal_finding_critical])

      assert structural > 0
    end

    # Formula: round(weight * confidence * severity_multiplier)
    # Legal weight=8, critical mult=1.0
    # round(8 * 0.95 * 1.0) = 8
    test "legal critical finding: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@legal_finding_critical])
      assert structural == 8
    end

    # Legal weight=8, high mult=0.8
    # round(8 * 0.85 * 0.8) = round(5.44) = 5
    test "legal high finding: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@legal_finding_high])
      assert structural == 5
    end

    # Financial weight=7, critical mult=1.0
    # round(7 * 0.90 * 1.0) = round(6.3) = 6
    test "financial critical: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@financial_finding_critical])
      assert structural == 6
    end

    # Financial weight=7, high mult=0.8
    # round(7 * 0.80 * 0.8) = round(4.48) = 4
    test "financial high: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@financial_finding_high])
      assert structural == 4
    end

    # Relationships weight=6, critical mult=1.0
    # round(6 * 0.92 * 1.0) = round(5.52) = 6
    test "relationships critical: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@relationships_finding_critical])
      assert structural == 6
    end

    # Relationships weight=6, high mult=0.8
    # round(6 * 0.70 * 0.8) = round(3.36) = 3
    test "relationships high: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@relationships_finding_high])
      assert structural == 3
    end

    # Activity weight=5, high mult=0.8
    # round(5 * 0.82 * 0.8) = round(3.28) = 3
    test "activity high: structural score" do
      {structural, _} = FrameEngine.compute_osint_adjustments([@activity_finding_high])
      assert structural == 3
    end

    # Reputation weight=10, critical mult=1.0
    # round(10 * 0.88 * 1.0) = round(8.8) = 9
    # Plus critical bonus: 4
    # Total: 9 + 4 = 13
    test "reputation critical: reputational score" do
      {_, reputational} = FrameEngine.compute_osint_adjustments([@reputation_finding_critical])
      assert reputational == 13
    end

    # Reputation weight=10, high mult=0.8
    # round(10 * 0.75 * 0.8) = round(6.0) = 6
    test "reputation high: reputational score" do
      {_, reputational} = FrameEngine.compute_osint_adjustments([@reputation_finding_high])
      assert reputational == 6
    end

    # Reputation weight=10, medium mult=0.5
    # round(10 * 0.65 * 0.5) = round(3.25) = 3
    test "reputation medium: reputational score" do
      {_, reputational} = FrameEngine.compute_osint_adjustments([@reputation_finding_medium])
      assert reputational == 3
    end

    test "structural adjustment capped at 40" do
      many_legal =
        for i <- 1..10 do
          %{@legal_finding_critical | title: "Legal #{i}"}
        end

      many_financial =
        for i <- 1..10 do
          %{@financial_finding_critical | title: "Financial #{i}"}
        end

      {structural, _} =
        FrameEngine.compute_osint_adjustments(many_legal ++ many_financial)

      assert structural <= 40
    end

    test "reputational adjustment capped at 35" do
      many_reputation =
        for i <- 1..10 do
          %{@reputation_finding_critical | title: "Reputation #{i}"}
        end

      {_, reputational} = FrameEngine.compute_osint_adjustments(many_reputation)
      assert reputational <= 35
    end

    test "low risk findings contribute nothing to structural" do
      {structural, _reputational} =
        FrameEngine.compute_osint_adjustments([@identity_finding_low])

      # identity is not a scored category for structural/reputational
      assert structural == 0
    end
  end

  describe "OSINT red flags" do
    test "critical findings generate red flags" do
      frame =
        FrameEngine.generate("case-flags", @base_intake, [
          @legal_finding_critical,
          @reputation_finding_critical
        ])

      osint_flags =
        Enum.filter(frame.red_flags, fn f -> String.starts_with?(f.name, "OSINT:") end)

      assert length(osint_flags) == 2
    end

    test "high findings generate red flags" do
      frame = FrameEngine.generate("case-flags", @base_intake, [@legal_finding_high])

      osint_flags =
        Enum.filter(frame.red_flags, fn f -> String.starts_with?(f.name, "OSINT:") end)

      assert length(osint_flags) == 1
    end

    test "low findings do not generate red flags" do
      frame = FrameEngine.generate("case-flags", @base_intake, [@identity_finding_low])

      osint_flags =
        Enum.filter(frame.red_flags, fn f -> String.starts_with?(f.name, "OSINT:") end)

      assert osint_flags == []
    end

    test "OSINT red flags have evidence_refs" do
      frame = FrameEngine.generate("case-flags", @base_intake, [@legal_finding_critical])

      osint_flags =
        Enum.filter(frame.red_flags, fn f -> String.starts_with?(f.name, "OSINT:") end)

      for flag <- osint_flags do
        assert length(flag.evidence_refs) > 0
      end
    end
  end

  describe "OSINT conflict vectors" do
    test "high risk categories generate conflict vectors" do
      frame =
        FrameEngine.generate("case-cv", @base_intake, [
          @legal_finding_critical,
          @financial_finding_high
        ])

      osint_vectors =
        Enum.filter(frame.conflict_vector_map, fn v ->
          String.starts_with?(v.source, "osint_")
        end)

      assert length(osint_vectors) >= 1
    end

    test "unique categories produce unique vectors" do
      frame =
        FrameEngine.generate("case-cv", @base_intake, [
          @legal_finding_critical,
          @financial_finding_critical,
          @reputation_finding_critical
        ])

      osint_vectors =
        Enum.filter(frame.conflict_vector_map, fn v ->
          String.starts_with?(v.source, "osint_")
        end)

      sources = Enum.map(osint_vectors, & &1.source)
      assert length(sources) == length(Enum.uniq(sources))
    end
  end

  describe "OSINT scenarios" do
    test "findings add an OSINT assessment scenario" do
      frame =
        FrameEngine.generate("case-sc", @base_intake, [
          @legal_finding_critical,
          @reputation_finding_high
        ])

      # Base 3 scenarios + 1 OSINT assessment
      assert length(frame.scenarios) == 4

      osint_scenario = Enum.find(frame.scenarios, fn s -> s.type == :osint_assessment end)
      assert osint_scenario != nil
      assert length(osint_scenario.bullets) >= 3
    end

    test "base scenarios still present when OSINT findings provided" do
      frame =
        FrameEngine.generate("case-sc", @base_intake, [@legal_finding_critical])

      types = Enum.map(frame.scenarios, & &1.type)
      assert :conservative in types
      assert :realistic in types
      assert :stress in types
    end
  end

  describe "recommendation impact" do
    test "OSINT findings can change recommendation from proceed to conditional" do
      # Base intake produces proceed (structural=30, reputational=20, avg=25)
      frame_no_osint = FrameEngine.generate("case-base", @base_intake)
      assert frame_no_osint.recommendation == :proceed

      # Add enough findings to push avg > 40
      heavy_findings = [
        @legal_finding_critical,
        @financial_finding_critical,
        @reputation_finding_critical,
        @relationships_finding_critical
      ]

      frame_with_osint = FrameEngine.generate("case-osint", @base_intake, heavy_findings)
      assert frame_with_osint.recommendation != :proceed
    end

    test "scores always bounded 0-100 even with max OSINT" do
      max_findings =
        for i <- 1..20 do
          %{@legal_finding_critical | title: "Critical Legal #{i}"}
        end ++
          for i <- 1..20 do
            %{@reputation_finding_critical | title: "Critical Reputation #{i}"}
          end

      frame = FrameEngine.generate("case-max", @base_intake, max_findings)
      assert frame.structural_fragility_score >= 0
      assert frame.structural_fragility_score <= 100
      assert frame.reputational_instability_score >= 0
      assert frame.reputational_instability_score <= 100
    end
  end

  describe "serialization roundtrip with OSINT" do
    test "Frame.to_map includes OSINT fields when enhanced" do
      frame =
        FrameEngine.generate("case-serial", @base_intake, [
          @legal_finding_critical,
          @financial_finding_high
        ])

      map = Frame.to_map(frame)
      assert map.osint_enhanced == true
      assert is_binary(map.findings_hash)
      assert is_map(map.osint_findings_summary)
    end

    test "Frame.from_map restores OSINT fields" do
      frame =
        FrameEngine.generate("case-rt", @base_intake, [
          @legal_finding_critical
        ])

      map = Frame.to_map(frame)
      restored = Frame.from_map(map)

      assert restored.osint_enhanced == true
      assert restored.findings_hash == frame.findings_hash
    end

    test "Frame.to_map excludes OSINT details when not enhanced" do
      frame = FrameEngine.generate("case-no-osint", @base_intake, [])
      map = Frame.to_map(frame)
      assert map.osint_enhanced == false
      refute Map.has_key?(map, :findings_hash)
      refute Map.has_key?(map, :osint_findings_summary)
    end
  end

  describe "Czech M&A realistic scenario" do
    test "Czech acquisition with multiple OSINT signals" do
      czech_intake = %{
        transaction_type: :acquisition,
        capital_size_range: :range_50m_100m,
        jurisdiction: "Czech Republic",
        target_entity: "Energotech Praha a.s.",
        stakeholders: ["Karel Dvorak", "Marie Benesova", "Petr Cerny"],
        risk_hypothesis:
          "Target entity Energotech Praha may have undisclosed environmental liabilities from prior industrial operations that could materially impact post-acquisition value",
        urgency_level: :urgent,
        confidentiality_level: :restricted
      }

      czech_findings = [
        %{
          title: "Active Environmental Lawsuit",
          category: :legal,
          risk_level: :high,
          confidence: 0.88,
          source_type: :court,
          source_ref: "justice.cz/env/case/2024-001"
        },
        %{
          title: "Declining Revenue Trend",
          category: :financial,
          risk_level: :medium,
          confidence: 0.75,
          source_type: :financial_records,
          source_ref: "or.justice.cz/energotech/annual-2023"
        },
        %{
          title: "Board Member Conflict of Interest",
          category: :relationships,
          risk_level: :high,
          confidence: 0.82,
          source_type: :registry,
          source_ref: "or.justice.cz/ownership/energotech"
        },
        %{
          title: "Negative Environmental Press",
          category: :reputation,
          risk_level: :medium,
          confidence: 0.70,
          source_type: :news,
          source_ref: "lidovky.cz/energotech-env-2024"
        }
      ]

      frame = FrameEngine.generate("czech-deal-001", czech_intake, czech_findings)

      assert %Frame{} = frame
      assert frame.osint_enhanced == true
      assert frame.osint_findings_summary.total_findings == 4
      assert frame.structural_fragility_score > 30
      assert frame.reputational_instability_score > 20
      assert is_binary(frame.findings_hash)
      assert frame.recommendation in [:proceed, :proceed_with_conditions, :halt]
    end
  end
end
