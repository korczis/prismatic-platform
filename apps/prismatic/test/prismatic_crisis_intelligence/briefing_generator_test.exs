defmodule PrismaticCrisisIntelligence.BriefingGeneratorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.BriefingGenerator

  @valid_briefing_data %{
    crisis_type: :cybersecurity_incident,
    severity: :high,
    affected_systems: ["customer_database", "payment_processing"],
    intelligence_sources: [
      %{source: "osint", confidence: 0.9, severity: :high, reliability: :high},
      %{source: "internal", confidence: 0.8, severity: :medium, reliability: :medium}
    ],
    timeline: %{},
    stakeholders: [
      %{name: "Security Operations Team", department: "Security"},
      %{name: "Communications Team", department: "Communications"}
    ]
  }

  @minimal_briefing_data %{
    crisis_type: :data_breach,
    severity: :low,
    affected_systems: ["email_server"],
    intelligence_sources: [],
    timeline: %{},
    stakeholders: []
  }

  describe "generate_executive_briefing/3" do
    test "returns {:ok, briefing} with valid data and :public classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :public)

      assert is_binary(briefing.id)
      assert String.starts_with?(briefing.id, "briefing_")
      assert briefing.classification == :public
      assert is_binary(briefing.executive_summary)
      assert is_list(briefing.key_findings)
      assert is_list(briefing.recommendations)
      assert is_map(briefing.risk_assessment)
      assert %DateTime{} = briefing.generated_at
      assert %DateTime{} = briefing.valid_until
      assert DateTime.compare(briefing.valid_until, briefing.generated_at) == :gt
    end

    test "returns {:ok, briefing} with :restricted classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert briefing.classification == :restricted
      assert is_list(briefing.distribution_list)
    end

    test "returns {:ok, briefing} with :secret classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :secret)

      assert briefing.classification == :secret
    end

    test "returns {:ok, briefing} with :confidential classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :confidential)

      assert briefing.classification == :confidential
    end

    test "returns {:ok, briefing} with :internal classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :internal)

      assert briefing.classification == :internal
    end

    test "handles minimal data with empty intelligence sources" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@minimal_briefing_data, :public)

      assert briefing.classification == :public
      assert is_list(briefing.key_findings)
    end

    test "raises KeyError for missing crisis_type (accessed by Logger before validation)" do
      data = Map.delete(@valid_briefing_data, :crisis_type)

      assert_raise KeyError, ~r/key :crisis_type not found/, fn ->
        BriefingGenerator.generate_executive_briefing(data, :public)
      end
    end

    test "returns error for missing severity" do
      data = Map.delete(@valid_briefing_data, :severity)

      assert {:error, {:missing_required_field, :severity}} =
               BriefingGenerator.generate_executive_briefing(data, :public)
    end

    test "returns error for missing affected_systems" do
      data = Map.delete(@valid_briefing_data, :affected_systems)

      assert {:error, {:missing_required_field, :affected_systems}} =
               BriefingGenerator.generate_executive_briefing(data, :public)
    end

    test "returns error for empty affected_systems list" do
      data = %{@valid_briefing_data | affected_systems: []}

      assert {:error, :empty_affected_systems} =
               BriefingGenerator.generate_executive_briefing(data, :public)
    end

    test "briefing metadata contains crisis_type and severity" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert briefing.metadata.crisis_type == :cybersecurity_incident
      assert briefing.metadata.severity == :high
      assert briefing.metadata.intelligence_sources_count == 2
    end

    test "briefing validity period varies by classification" do
      assert {:ok, secret} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :secret)

      assert {:ok, public} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :public)

      secret_validity = DateTime.diff(secret.valid_until, secret.generated_at)
      public_validity = DateTime.diff(public.valid_until, public.generated_at)

      # Secret briefings should have shorter validity than public ones
      assert secret_validity < public_validity
    end

    test "includes technical details when option is set" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(
                 @valid_briefing_data,
                 :restricted,
                 include_technical_appendix: true
               )

      assert is_map(briefing.technical_details)
      assert Map.has_key?(briefing.technical_details, :threat_analysis)
    end

    test "excludes technical details by default" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert is_nil(briefing.technical_details)
    end

    test "executive summary contains situation overview sections" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert briefing.executive_summary =~ "Situation Overview"
      assert briefing.executive_summary =~ "Key Findings"
      assert briefing.executive_summary =~ "Recommended Actions"
    end

    test "recommendations include immediate priority actions" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      immediate_recs =
        Enum.filter(briefing.recommendations, fn rec -> rec.priority == :immediate end)

      assert length(immediate_recs) > 0
    end
  end

  describe "generate_comprehensive_briefing/2" do
    test "returns {:ok, briefing} with technical appendix included" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_comprehensive_briefing(@valid_briefing_data)

      assert is_map(briefing.technical_details)
    end

    test "defaults to :restricted classification" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_comprehensive_briefing(@valid_briefing_data)

      assert briefing.classification == :restricted
    end

    test "respects explicit classification option" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_comprehensive_briefing(
                 @valid_briefing_data,
                 classification: :confidential
               )

      assert briefing.classification == :confidential
    end
  end

  describe "generate_rapid_response_briefing/2" do
    test "returns {:ok, briefing} for immediate urgency" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_rapid_response_briefing(
                 @valid_briefing_data,
                 :immediate
               )

      assert briefing.classification == :restricted
    end

    test "returns {:ok, briefing} for high urgency" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_rapid_response_briefing(@valid_briefing_data, :high)

      assert is_binary(briefing.executive_summary)
    end

    test "does not include technical appendix" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_rapid_response_briefing(
                 @valid_briefing_data,
                 :immediate
               )

      assert is_nil(briefing.technical_details)
    end
  end

  describe "update_briefing/3" do
    test "updates existing briefing with new intelligence" do
      {:ok, original} =
        BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      new_intel = %{
        source: "new_source",
        data: %{finding: "additional threat vector identified"}
      }

      assert {:ok, updated} = BriefingGenerator.update_briefing(original, new_intel)
      assert updated.id == original.id
      assert length(updated.key_findings) > length(original.key_findings)
      assert Map.has_key?(updated.metadata, :last_updated)
    end
  end

  describe "briefing ID generation" do
    test "generates unique briefing IDs" do
      {:ok, briefing1} =
        BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :public)

      {:ok, briefing2} =
        BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :public)

      assert briefing1.id != briefing2.id
    end
  end

  describe "risk assessment" do
    test "risk score is calculated from severity and confidence" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert is_number(briefing.risk_assessment.overall_risk_score)
      assert briefing.risk_assessment.overall_risk_score > 0
    end

    test "risk level reflects severity" do
      high_data = %{@valid_briefing_data | severity: :critical}

      assert {:ok, high_briefing} =
               BriefingGenerator.generate_executive_briefing(high_data, :restricted)

      low_data = %{@valid_briefing_data | severity: :low}

      assert {:ok, low_briefing} =
               BriefingGenerator.generate_executive_briefing(low_data, :restricted)

      assert high_briefing.risk_assessment.overall_risk_score >
               low_briefing.risk_assessment.overall_risk_score
    end

    test "risk assessment includes mitigation strategies" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert is_list(briefing.risk_assessment.mitigation_strategies)
      assert length(briefing.risk_assessment.mitigation_strategies) > 0
    end
  end

  describe "next_steps generation" do
    test "next_steps are derived from immediate/high priority recommendations" do
      assert {:ok, briefing} =
               BriefingGenerator.generate_executive_briefing(@valid_briefing_data, :restricted)

      assert is_list(briefing.next_steps)
      assert length(briefing.next_steps) > 0
      assert length(briefing.next_steps) <= 5
    end
  end
end
