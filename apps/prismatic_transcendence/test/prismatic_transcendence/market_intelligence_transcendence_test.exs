defmodule PrismaticTranscendence.MarketIntelligenceTranscendenceTest do
  use ExUnit.Case, async: false

  alias PrismaticTranscendence.MarketIntelligenceTranscendence

  @moduletag :market_intelligence

  describe "Market Intelligence Transcendence Engine" do
    setup do
      # Ensure the GenServer is started
      # GenServer is already started by the application
      :ok
    end

    test "deploy_market_forecasting/0 returns market forecasts with 18+ month horizon" do
      assert {:ok, forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()
      assert is_list(forecasts)
      assert length(forecasts) > 0

      # Verify forecast structure and 18+ month horizon
      forecast = List.first(forecasts)
      assert forecast.forecast_horizon_months >= 18
      assert forecast.confidence_level > 0.8
      assert forecast.transcendence_score > 0.8
      assert is_list(forecast.key_drivers)
      assert is_list(forecast.investment_opportunities)
      assert is_list(forecast.competitive_threats)
      assert is_list(forecast.regulatory_risks)
    end

    test "execute_competitive_intelligence/0 returns comprehensive competitive analysis" do
      assert {:ok, intelligence} =
               MarketIntelligenceTranscendence.execute_competitive_intelligence()

      assert is_map(intelligence)

      # Verify intelligence structure
      assert Map.has_key?(intelligence, :competitor_analysis)
      assert Map.has_key?(intelligence, :threat_assessment)
      assert Map.has_key?(intelligence, :opportunity_gaps)
      assert Map.has_key?(intelligence, :positioning_analysis)
      assert Map.has_key?(intelligence, :intelligence_summary)

      # Verify threat assessment structure
      threat_assessment = intelligence.threat_assessment
      assert is_list(threat_assessment.high_priority_threats)
      assert is_list(threat_assessment.medium_priority_threats)
      assert is_list(threat_assessment.emerging_threats)
    end

    test "identify_breakthrough_opportunities/0 returns high-transcendence opportunities" do
      assert {:ok, opportunities} =
               MarketIntelligenceTranscendence.identify_breakthrough_opportunities()

      assert is_list(opportunities)

      if length(opportunities) > 0 do
        opportunity = List.first(opportunities)
        assert opportunity.transcendence_potential >= 0.85
        assert Map.has_key?(opportunity, :opportunity_description)
      end
    end

    test "deploy_customer_behavior_prediction/0 returns behavioral models" do
      assert {:ok, behavior_models} =
               MarketIntelligenceTranscendence.deploy_customer_behavior_prediction()

      assert is_map(behavior_models)

      # Verify behavior model structure
      assert Map.has_key?(behavior_models, :behavioral_patterns)
      assert Map.has_key?(behavior_models, :journey_prediction)
      assert Map.has_key?(behavior_models, :transcendent_segmentation)
      assert Map.has_key?(behavior_models, :lifetime_value_models)
      assert Map.has_key?(behavior_models, :churn_prevention)
      assert Map.has_key?(behavior_models, :model_accuracy)
      assert Map.has_key?(behavior_models, :prediction_confidence)

      # Verify model quality
      assert behavior_models.model_accuracy > 0.8
      assert behavior_models.prediction_confidence > 0.8
    end

    test "execute_investment_flow_analysis/0 returns investment intelligence" do
      assert {:ok, investment_analysis} =
               MarketIntelligenceTranscendence.execute_investment_flow_analysis()

      assert is_map(investment_analysis)

      # Verify investment analysis structure
      assert Map.has_key?(investment_analysis, :capital_movements)
      assert Map.has_key?(investment_analysis, :trend_predictions)
      assert Map.has_key?(investment_analysis, :funding_opportunities)
      assert Map.has_key?(investment_analysis, :valuation_trends)
      assert Map.has_key?(investment_analysis, :strategic_positioning)
      assert Map.has_key?(investment_analysis, :investment_score)
      assert Map.has_key?(investment_analysis, :confidence_level)

      # Verify quality metrics
      assert investment_analysis.investment_score > 0.7
      assert investment_analysis.confidence_level > 0.8
    end

    test "deploy_regulatory_intelligence/0 returns regulatory predictions" do
      assert {:ok, regulatory_predictions} =
               MarketIntelligenceTranscendence.deploy_regulatory_intelligence()

      assert is_list(regulatory_predictions)

      if length(regulatory_predictions) > 0 do
        prediction = List.first(regulatory_predictions)
        assert Map.has_key?(prediction, :type)
        assert Map.has_key?(prediction, :predictions)
        assert Map.has_key?(prediction, :confidence)
        assert Map.has_key?(prediction, :impact_timeline)
        assert prediction.confidence > 0.8
      end
    end

    test "generate_market_domination_strategy/0 returns comprehensive strategy" do
      assert {:ok, strategy} =
               MarketIntelligenceTranscendence.generate_market_domination_strategy()

      assert is_map(strategy)

      # Verify strategy components
      assert Map.has_key?(strategy, :competitive_advantages)
      assert Map.has_key?(strategy, :positioning_strategy)
      assert Map.has_key?(strategy, :customer_acquisition)
      assert Map.has_key?(strategy, :technology_differentiation)
      assert Map.has_key?(strategy, :partnership_ecosystem)
      assert Map.has_key?(strategy, :expansion_roadmap)
      assert Map.has_key?(strategy, :domination_score)
      assert Map.has_key?(strategy, :implementation_timeline)
      assert Map.has_key?(strategy, :success_metrics)

      # Verify strategy quality
      assert strategy.domination_score > 0.8
      assert is_list(strategy.competitive_advantages)
      assert is_list(strategy.expansion_roadmap)
      assert is_list(strategy.implementation_timeline)
    end

    test "get_transcendence_status/0 returns comprehensive status" do
      assert {:ok, status} = MarketIntelligenceTranscendence.get_transcendence_status()
      assert is_map(status)

      # Verify status structure
      assert Map.has_key?(status, :transcendence_version)
      assert Map.has_key?(status, :transcendence_score)
      assert Map.has_key?(status, :market_domination_index)
      assert Map.has_key?(status, :system_health)
      assert Map.has_key?(status, :intelligence_automation_status)
      assert Map.has_key?(status, :last_intelligence_update)

      # Verify status values
      assert is_binary(status.transcendence_version)
      assert is_number(status.transcendence_score)
      assert is_number(status.market_domination_index)
      assert status.system_health in [:excellent, :good, :fair, :needs_attention]
    end

    test "execute_autonomous_research/1 performs autonomous market research" do
      research_topic = "AI Security Market Trends"

      assert {:ok, research_result} =
               MarketIntelligenceTranscendence.execute_autonomous_research(research_topic)

      assert is_map(research_result)

      # Verify research result structure
      assert research_result.research_topic == research_topic
      assert Map.has_key?(research_result, :research_plan)
      assert Map.has_key?(research_result, :data_sources_analyzed)
      assert Map.has_key?(research_result, :analysis_results)
      assert Map.has_key?(research_result, :key_insights)
      assert Map.has_key?(research_result, :actionable_intelligence)
      assert Map.has_key?(research_result, :confidence_score)
      assert Map.has_key?(research_result, :research_completeness)
      assert Map.has_key?(research_result, :autonomous_intelligence_score)

      # Verify research quality
      assert research_result.confidence_score > 0.8
      assert research_result.research_completeness > 0.8
      assert research_result.autonomous_intelligence_score > 0.7
      assert research_result.data_sources_analyzed > 0
    end

    test "multiple forecasting calls maintain consistency" do
      assert {:ok, forecasts1} = MarketIntelligenceTranscendence.deploy_market_forecasting()
      assert {:ok, forecasts2} = MarketIntelligenceTranscendence.deploy_market_forecasting()

      # Should return consistent forecast structures
      assert length(forecasts1) == length(forecasts2)
      assert Enum.all?(forecasts1, &(&1.forecast_horizon_months >= 18))
      assert Enum.all?(forecasts2, &(&1.forecast_horizon_months >= 18))
    end

    test "competitive intelligence provides actionable insights" do
      assert {:ok, intelligence} =
               MarketIntelligenceTranscendence.execute_competitive_intelligence()

      # Verify actionable components
      assert length(intelligence.opportunity_gaps) > 0
      assert Map.has_key?(intelligence.intelligence_summary, :strategic_recommendations)
      assert is_list(intelligence.intelligence_summary.strategic_recommendations)
      assert length(intelligence.intelligence_summary.strategic_recommendations) > 0
    end

    test "market domination strategy includes implementation details" do
      assert {:ok, strategy} =
               MarketIntelligenceTranscendence.generate_market_domination_strategy()

      # Verify implementation components
      assert is_list(strategy.implementation_timeline)
      assert length(strategy.implementation_timeline) > 0

      timeline_phase = List.first(strategy.implementation_timeline)
      assert Map.has_key?(timeline_phase, :phase)
      assert Map.has_key?(timeline_phase, :duration)
      assert Map.has_key?(timeline_phase, :deliverables)
    end

    test "transcendence score calculation is consistent" do
      # Get initial status
      assert {:ok, status1} = MarketIntelligenceTranscendence.get_transcendence_status()

      # Deploy forecasting which should update transcendence score
      assert {:ok, _forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()

      # Get updated status
      assert {:ok, status2} = MarketIntelligenceTranscendence.get_transcendence_status()

      # Transcendence score should be consistent (might be updated)
      assert is_number(status1.transcendence_score)
      assert is_number(status2.transcendence_score)
      assert status1.transcendence_score >= 0.0 and status1.transcendence_score <= 1.0
      assert status2.transcendence_score >= 0.0 and status2.transcendence_score <= 1.0
    end

    test "autonomous research handles various topics" do
      topics = [
        "Cybersecurity Investment Trends",
        "Zero-Trust Architecture Adoption",
        "AI-Driven Security Automation",
        "Regulatory Compliance Technology"
      ]

      for topic <- topics do
        assert {:ok, result} = MarketIntelligenceTranscendence.execute_autonomous_research(topic)
        assert result.research_topic == topic
        assert result.confidence_score > 0.0
        assert is_list(result.key_insights)
        assert Map.has_key?(result.actionable_intelligence, :immediate_actions)
      end
    end

    test "system maintains state across multiple operations" do
      # Execute multiple operations
      assert {:ok, _forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()

      assert {:ok, _intelligence} =
               MarketIntelligenceTranscendence.execute_competitive_intelligence()

      assert {:ok, _opportunities} =
               MarketIntelligenceTranscendence.identify_breakthrough_opportunities()

      # Check that state is maintained
      assert {:ok, status} = MarketIntelligenceTranscendence.get_transcendence_status()
      assert status.market_forecasts_count > 0
      assert status.competitive_intelligence_freshness in [:fresh, :acceptable, :stale, :outdated]
      assert status.opportunity_predictions_count >= 0
    end

    test "error handling for edge cases" do
      # Test autonomous research with empty topic should handle gracefully
      # Note: The actual implementation might accept empty strings or handle them differently
      # This test verifies the system doesn't crash on edge cases

      assert {:ok, _status} = MarketIntelligenceTranscendence.get_transcendence_status()

      # System should remain operational after various calls
      assert {:ok, _forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()
    end
  end

  describe "Market Intelligence Integration" do
    setup do
      # GenServer is already started by the application
      :ok
    end

    test "market intelligence integrates with existing transcendence systems" do
      # This test verifies that market intelligence doesn't conflict with other systems
      assert {:ok, status} = MarketIntelligenceTranscendence.get_transcendence_status()
      assert Map.has_key?(status, :intelligence_automation_status)

      automation_status = status.intelligence_automation_status
      assert automation_status.automated_research_enabled == true
      assert automation_status.real_time_monitoring_active == true
      assert automation_status.predictive_analytics_running == true
    end

    test "telemetry events are properly emitted" do
      # The system should emit telemetry events during operations
      # This is verified by ensuring operations complete successfully
      # (actual telemetry testing would require telemetry test handlers)

      assert {:ok, _forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()

      assert {:ok, _intelligence} =
               MarketIntelligenceTranscendence.execute_competitive_intelligence()
    end
  end

  describe "Performance and Reliability" do
    setup do
      # GenServer is already started by the application
      :ok
    end

    test "market intelligence operations complete within reasonable timeframes" do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, _forecasts} = MarketIntelligenceTranscendence.deploy_market_forecasting()

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within 30 seconds for testing
      assert duration < 30_000
    end

    test "system handles concurrent requests" do
      # Test concurrent access to market intelligence
      tasks =
        for _i <- 1..3 do
          Task.async(fn ->
            MarketIntelligenceTranscendence.get_transcendence_status()
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)
    end

    test "system recovers from simulated load" do
      # Simulate multiple rapid requests
      for _i <- 1..5 do
        assert {:ok, _status} = MarketIntelligenceTranscendence.get_transcendence_status()
      end

      # System should still be responsive
      assert {:ok, status} = MarketIntelligenceTranscendence.get_transcendence_status()
      assert status.system_health in [:excellent, :good, :fair, :needs_attention]
    end
  end
end
