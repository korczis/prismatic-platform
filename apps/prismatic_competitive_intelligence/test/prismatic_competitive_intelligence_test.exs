defmodule PrismaticCompetitiveIntelligenceTest do
  use ExUnit.Case
  doctest PrismaticCompetitiveIntelligence

  alias PrismaticCompetitiveIntelligence

  describe "start_monitoring/1" do
    test "starts monitoring for valid vendors" do
      vendors = [:crowdstrike, :sentinelone, :palo_alto]

      assert {:ok, result} = PrismaticCompetitiveIntelligence.start_monitoring(vendors)

      assert result.active_monitors == 3
      assert result.status == :monitoring
      assert result.valid_vendors == vendors
      assert result.invalid_vendors == []
    end

    test "handles invalid vendors gracefully" do
      vendors = [:crowdstrike, :invalid_vendor, :sentinelone]

      assert {:ok, result} = PrismaticCompetitiveIntelligence.start_monitoring(vendors)

      assert result.active_monitors == 2
      assert result.status == :monitoring
      assert result.valid_vendors == [:crowdstrike, :sentinelone]
      assert result.invalid_vendors == [:invalid_vendor]
    end

    test "requires list of vendors" do
      assert {:ok, _result} = PrismaticCompetitiveIntelligence.start_monitoring([])
    end
  end

  describe "predict_moves/2" do
    test "generates predictions for known vendor" do
      opts = %{horizon: "6-months", confidence_threshold: 0.7}

      assert {:ok, result} = PrismaticCompetitiveIntelligence.predict_moves(:crowdstrike, opts)

      assert result.vendor == :crowdstrike
      assert result.horizon == "6-months"
      assert is_list(result.predictions)
      assert is_list(result.strategic_implications)
      assert Map.has_key?(result, :analysis_metadata)
    end

    test "uses default options when none provided" do
      assert {:ok, result} = PrismaticCompetitiveIntelligence.predict_moves(:sentinelone)

      assert result.vendor == :sentinelone
      assert Map.has_key?(result, :predictions)
      assert Map.has_key?(result, :analysis_metadata)
    end
  end

  describe "synthesize_market_intelligence/1" do
    test "synthesizes comprehensive market intelligence" do
      opts = %{focus: :emerging_threats}

      assert {:ok, result} = PrismaticCompetitiveIntelligence.synthesize_market_intelligence(opts)

      assert Map.has_key?(result, :opportunities)
      assert Map.has_key?(result, :strategic_gaps)
      assert Map.has_key?(result, :synthesis_metadata)
    end

    test "works with default options" do
      assert {:ok, result} = PrismaticCompetitiveIntelligence.synthesize_market_intelligence()

      assert Map.has_key?(result, :opportunities)
      assert Map.has_key?(result, :strategic_gaps)
    end
  end

  describe "generate_report/1" do
    test "generates strategic advantage report" do
      opts = %{type: :strategic_advantage, audience: :executive}

      assert {:ok, report} = PrismaticCompetitiveIntelligence.generate_report(opts)

      assert Map.has_key?(report, :report_metadata)
      assert report.report_metadata.report_type == :strategic_advantage
      assert report.report_metadata.audience == :executive
      assert Map.has_key?(report, :executive_summary)
      assert Map.has_key?(report, :recommendations)
    end

    test "uses default options" do
      assert {:ok, report} = PrismaticCompetitiveIntelligence.generate_report()

      assert Map.has_key?(report, :report_metadata)
      assert Map.has_key?(report, :executive_summary)
    end
  end

  describe "dashboard_data/0" do
    test "returns comprehensive dashboard data" do
      assert {:ok, dashboard} = PrismaticCompetitiveIntelligence.dashboard_data()

      assert Map.has_key?(dashboard, :monitoring_status)
      assert Map.has_key?(dashboard, :strategic_alerts)
      assert Map.has_key?(dashboard, :competitive_threats)
      assert Map.has_key?(dashboard, :strategic_opportunities)
      assert Map.has_key?(dashboard, :executive_kpis)
      assert Map.has_key?(dashboard, :dashboard_metadata)
    end
  end

  describe "analyze_weaknesses/1" do
    test "analyzes weaknesses for multiple vendors" do
      vendors = [:crowdstrike, :sentinelone]

      assert {:ok, result} = PrismaticCompetitiveIntelligence.analyze_weaknesses(vendors)

      assert result.vendors_analyzed == vendors
      assert Map.has_key?(result, :weaknesses)
      assert Map.has_key?(result, :exploitation_strategies)
      assert Map.has_key?(result, :strategic_priority_ranking)
    end

    test "handles empty vendor list" do
      assert {:ok, result} = PrismaticCompetitiveIntelligence.analyze_weaknesses([])

      assert result.vendors_analyzed == []
      assert result.weaknesses == []
    end
  end

  describe "identify_tech_gaps/1" do
    test "identifies technology gaps with specific domain" do
      opts = %{domain: :ai_security, innovation_threshold: 0.8}

      assert {:ok, result} = PrismaticCompetitiveIntelligence.identify_tech_gaps(opts)

      assert result.domain == :ai_security
      assert Map.has_key?(result, :technology_gaps)
      assert Map.has_key?(result, :advantage_opportunities)
      assert Map.has_key?(result, :investment_recommendations)
      assert Map.has_key?(result, :breakthrough_potential)
    end

    test "works with default options" do
      assert {:ok, result} = PrismaticCompetitiveIntelligence.identify_tech_gaps()

      assert Map.has_key?(result, :technology_gaps)
      assert Map.has_key?(result, :advantage_opportunities)
    end
  end

  describe "integration tests" do
    test "full competitive intelligence workflow" do
      # Start monitoring
      vendors = [:crowdstrike, :sentinelone]
      assert {:ok, _monitoring} = PrismaticCompetitiveIntelligence.start_monitoring(vendors)

      # Generate predictions
      assert {:ok, predictions} = PrismaticCompetitiveIntelligence.predict_moves(:crowdstrike)
      assert is_list(predictions.predictions)

      # Analyze weaknesses
      assert {:ok, weaknesses} = PrismaticCompetitiveIntelligence.analyze_weaknesses(vendors)
      assert length(weaknesses.weaknesses) > 0

      # Synthesize market intelligence
      assert {:ok, intelligence} =
               PrismaticCompetitiveIntelligence.synthesize_market_intelligence()

      assert Map.has_key?(intelligence, :opportunities)

      # Generate comprehensive report
      assert {:ok, report} =
               PrismaticCompetitiveIntelligence.generate_report(%{type: :comprehensive})

      assert Map.has_key?(report, :executive_summary)

      # Get dashboard data
      assert {:ok, dashboard} = PrismaticCompetitiveIntelligence.dashboard_data()
      assert Map.has_key?(dashboard, :strategic_alerts)
    end
  end
end
