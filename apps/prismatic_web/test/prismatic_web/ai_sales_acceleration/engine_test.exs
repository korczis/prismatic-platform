defmodule PrismaticWeb.AiSalesAcceleration.EngineTest do
  @moduledoc """
  Tests for AI Sales Acceleration Engine - Customer Acquisition Singularity

  This test suite verifies all breakthrough customer acquisition capabilities
  including autonomous lead generation, predictive sales intelligence,
  Fortune 500 pipeline management, and AI-powered deal acceleration.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.AiSalesAcceleration.Engine

  doctest Engine

  describe "execute_autonomous_lead_generation/2" do
    test "successfully generates qualified prospects with AI confidence scoring" do
      target_profile = %{
        industry: "cybersecurity",
        company_size: "enterprise",
        revenue_range: "$1B+",
        pain_points: ["threat_detection", "compliance"],
        decision_makers: ["CISO", "CTO"]
      }

      generation_params = %{
        target_quantity: 50,
        timeline_days: 60,
        geographic_focus: ["north_america", "europe"]
      }

      assert {:ok, results} = Engine.execute_autonomous_lead_generation(target_profile, generation_params)

      # Verify result structure
      assert %{
               prospects: prospects,
               confidence_score: confidence,
               projected_pipeline: pipeline,
               market_intelligence: intelligence,
               generation_timestamp: timestamp
             } = results

      # Verify prospects quality
      assert length(prospects) == 50
      assert confidence >= 0.6
      assert confidence <= 1.0

      # Verify prospect structure and quality
      prospect = List.first(prospects)

      assert %{
               id: _id,
               name: _name,
               company: _company,
               ai_confidence_score: ai_score,
               pain_point_alignment: pain_alignment,
               decision_maker_influence: dm_influence,
               qualification_insights: insights
             } = prospect

      assert ai_score >= 0.6
      assert pain_alignment >= 0.7
      assert dm_influence >= 0.8
      assert is_map(insights)

      # Verify pipeline projection
      assert %{
               total_prospects: 50,
               confidence: _confidence,
               projected_close_rate: close_rate
             } = pipeline

      assert close_rate > 0
      assert close_rate <= 1.0

      # Verify market intelligence
      assert %{
               industry_trends: trends,
               competitive_landscape: landscape,
               market_size: size
             } = intelligence

      assert is_list(trends)
      assert is_list(landscape)
      assert is_map(size)

      # Verify timestamp
      assert %DateTime{} = timestamp
    end

    test "handles invalid target profile gracefully" do
      invalid_profile = %{}
      generation_params = %{target_quantity: 10, timeline_days: 30}

      # Should still work with defaults or return appropriate error
      result = Engine.execute_autonomous_lead_generation(invalid_profile, generation_params)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects quantity limits and generates accurate pipeline projections" do
      target_profile = %{
        industry: "fintech",
        company_size: "mid_market"
      }

      generation_params = %{
        target_quantity: 100,
        timeline_days: 90
      }

      assert {:ok, results} = Engine.execute_autonomous_lead_generation(target_profile, generation_params)

      # Should generate exactly the requested quantity after qualification
      qualified_count = length(results.prospects)
      # Some may be filtered out by qualification
      assert qualified_count <= 100
      # But should retain most high-quality prospects
      assert qualified_count >= 75

      # Pipeline value should be proportional to prospect count
      assert results.projected_pipeline.total_prospects == qualified_count
      assert results.projected_pipeline.total_value > 0
    end
  end

  describe "optimize_sales_sequences/2" do
    test "analyzes performance and generates optimization insights" do
      sequence_config = %{
        type: :email_sequence,
        current_open_rate: 0.21,
        current_response_rate: 0.05
      }

      performance_data = %{
        last_30_days: %{
          emails_sent: 1000,
          opens: 210,
          responses: 50,
          meetings: 15
        }
      }

      assert {:ok, optimization} = Engine.optimize_sales_sequences(sequence_config, performance_data)

      # Verify optimization structure
      assert %{
               optimized_sequence: optimized,
               projected_improvement: improvement,
               confidence: confidence,
               optimization_insights: insights,
               optimization_timestamp: timestamp
             } = optimization

      # Verify improvement projections
      assert improvement > 0
      # Percentage improvement
      assert improvement <= 100
      assert confidence >= 0.5
      assert confidence <= 1.0

      # Verify optimized sequence has enhanced strategies
      assert %{
               timing_strategy: timing,
               content_strategy: content,
               channel_strategy: channel
             } = optimized

      assert %{send_days: days, send_times: times} = timing
      assert is_list(days)
      assert is_list(times)

      assert %{personalization_level: :high} = content
      assert %{multi_touch_enabled: true} = channel

      # Verify insights provide actionable recommendations
      assert %{
               timing_optimizations: timing_opts,
               content_optimizations: content_opts,
               channel_optimizations: channel_opts
             } = insights

      assert is_list(timing_opts)
      assert is_list(content_opts)
      assert is_list(channel_opts)

      # Verify timestamp
      assert %DateTime{} = timestamp
    end

    test "handles edge cases in performance data" do
      sequence_config = %{type: :linkedin_sequence}

      # Empty performance data
      empty_performance = %{}

      assert {:ok, _} = Engine.optimize_sales_sequences(sequence_config, empty_performance)

      # Extreme performance data
      extreme_performance = %{
        last_30_days: %{
          emails_sent: 0,
          opens: 0,
          responses: 0
        }
      }

      assert {:ok, optimization} = Engine.optimize_sales_sequences(sequence_config, extreme_performance)
      assert optimization.projected_improvement >= 0
    end
  end

  describe "execute_intelligent_engagement/2" do
    test "analyzes prospect behavior and generates dynamic engagement strategy" do
      prospect_id = Ecto.UUID.generate()

      engagement_context = %{
        stage: "initial_outreach",
        previous_interactions: 2,
        response_history: ["opened_email", "visited_website"]
      }

      assert {:ok, engagement} = Engine.execute_intelligent_engagement(prospect_id, engagement_context)

      # Verify engagement structure
      assert %{
               engagement_strategy: strategy,
               predicted_outcome: outcome,
               next_actions: actions,
               behavioral_insights: insights,
               execution_timestamp: timestamp
             } = engagement

      # Verify strategy components
      assert %{
               primary_approach: approach,
               messaging_framework: messaging,
               engagement_sequence: sequence
             } = strategy

      assert approach in [:consultative_selling, :solution_selling, :challenger_selling]
      assert is_map(messaging)
      assert is_list(sequence)

      # Verify outcome prediction
      assert %{
               success_probability: probability,
               timeline_prediction: timeline,
               confidence_level: confidence
             } = outcome

      assert probability >= 0
      assert probability <= 1
      assert is_binary(timeline)
      assert confidence >= 0
      assert confidence <= 1

      # Verify next actions are actionable
      assert is_list(actions)
      refute Enum.empty?(actions)

      action = List.first(actions)
      assert %{action: _action, timing: _timing, priority: priority} = action
      assert priority in [:high, :medium, :low]

      # Verify behavioral insights
      assert %{
               engagement_receptivity: receptivity,
               success_probability: _success_prob
             } = insights

      assert receptivity >= 0
      assert receptivity <= 1

      # Verify timestamp
      assert %DateTime{} = timestamp
    end

    test "handles non-existent prospect gracefully" do
      non_existent_id = Ecto.UUID.generate()
      engagement_context = %{stage: "initial"}

      # Should handle gracefully - either return error or create default profile
      result = Engine.execute_intelligent_engagement(non_existent_id, engagement_context)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "accelerate_deal_progression/2" do
    test "analyzes deal dynamics and creates breakthrough acceleration plan" do
      deal_id = Ecto.UUID.generate()
      acceleration_mode = :breakthrough

      assert {:ok, acceleration} = Engine.accelerate_deal_progression(deal_id, acceleration_mode)

      # Verify acceleration structure
      assert %{
               acceleration_plan: plan,
               timeline_reduction: reduction,
               success_probability: probability,
               bottlenecks_identified: bottleneck_count,
               execution_start: start_time
             } = acceleration

      # Verify timeline reduction is significant
      # At least 30% reduction
      assert reduction >= 30
      # Maximum realistic reduction
      assert reduction <= 80

      # Verify success probability is realistic
      assert probability >= 0.5
      assert probability <= 1.0

      # Verify acceleration plan has comprehensive strategies
      assert %{
               immediate_actions: immediate,
               weekly_milestones: milestones,
               resource_allocation: resources,
               success_metrics: metrics
             } = plan

      assert is_list(immediate)
      refute Enum.empty?(immediate)
      assert is_list(milestones)
      assert is_map(resources)
      assert is_map(metrics)

      # Verify bottlenecks were identified
      assert bottleneck_count >= 0
      assert is_integer(bottleneck_count)

      # Verify execution start time
      assert %DateTime{} = start_time
    end

    test "adjusts acceleration strategies based on mode" do
      deal_id = Ecto.UUID.generate()

      # Test different acceleration modes
      modes = [:standard, :aggressive, :breakthrough]

      results =
        Enum.map(modes, fn mode ->
          {:ok, result} = Engine.accelerate_deal_progression(deal_id, mode)
          {mode, result}
        end)

      # Verify breakthrough mode provides maximum reduction
      breakthrough_result = Keyword.get(results, :breakthrough)
      standard_result = Keyword.get(results, :standard)

      assert breakthrough_result.timeline_reduction >= standard_result.timeline_reduction
    end
  end

  describe "generate_fortune_500_pipeline/2" do
    test "creates enterprise-grade Fortune 500 acquisition pipeline" do
      fortune_500_config = %{
        target_industries: ["technology", "financial_services"],
        revenue_threshold: 1_000_000_000,
        geographic_focus: ["north_america"]
      }

      pipeline_targets = %{
        target_companies: 50,
        target_pipeline_value: 100_000_000,
        timeline: "90_days"
      }

      assert {:ok, pipeline} = Engine.generate_fortune_500_pipeline(fortune_500_config, pipeline_targets)

      # Verify pipeline structure
      assert %{
               fortune_500_pipeline: f500_pipeline,
               executive_contacts: contacts,
               engagement_strategy: strategy,
               enterprise_opportunities: opportunities,
               generation_timestamp: timestamp
             } = pipeline

      # Verify Fortune 500 pipeline metrics
      assert %{
               total_opportunities: total,
               total_value: value,
               weighted_value: weighted,
               success_probability: probability
             } = f500_pipeline

      assert total > 0
      assert value > 0
      assert weighted <= value
      assert probability >= 0
      assert probability <= 1

      # Verify executive contacts are high-quality
      assert is_list(contacts)
      refute Enum.empty?(contacts)

      contact = List.first(contacts)

      assert %{
               company: _company,
               name: _name,
               title: title,
               influence_level: influence,
               decision_authority: authority
             } = contact

      assert title in ["Chief Information Security Officer", "Chief Technology Officer"]
      assert influence in [:high, :medium]
      assert authority in [:primary, :influencer, :blocker]

      # Verify engagement strategy is enterprise-appropriate
      assert %{
               executive_approach: exec_approach,
               technical_approach: tech_approach,
               timeline: timeline
             } = strategy

      assert is_map(exec_approach)
      assert is_map(tech_approach)
      assert is_map(timeline)

      # Verify opportunities are high-value enterprise deals
      assert is_list(opportunities)
      opportunity = List.first(opportunities)
      assert %{opportunity_value: opp_value} = opportunity
      # Minimum enterprise deal size
      assert opp_value >= 1_000_000

      # Verify timestamp
      assert %DateTime{} = timestamp
    end

    test "handles different industry focuses and geographic constraints" do
      config_healthcare = %{
        target_industries: ["healthcare"],
        revenue_threshold: 5_000_000_000,
        geographic_focus: ["europe"]
      }

      targets = %{
        target_companies: 25,
        target_pipeline_value: 200_000_000
      }

      assert {:ok, pipeline} = Engine.generate_fortune_500_pipeline(config_healthcare, targets)

      # Should adapt to healthcare industry and European focus
      assert pipeline.fortune_500_pipeline.total_opportunities > 0
      refute Enum.empty?(pipeline.executive_contacts)
    end
  end

  describe "get_sales_performance_analytics/0" do
    test "provides comprehensive AI-powered sales analytics" do
      assert {:ok, analytics} = Engine.get_sales_performance_analytics()

      # Verify analytics structure
      assert %{
               performance_metrics: metrics,
               ai_insights: insights,
               predictive_analytics: predictive,
               optimization_recommendations: recommendations,
               analytics_timestamp: timestamp
             } = analytics

      # Verify performance metrics comprehensiveness
      assert %{
               pipeline: pipeline,
               conversion_rates: conversions,
               activity_metrics: activities,
               revenue_metrics: revenue
             } = metrics

      # Pipeline metrics
      assert %{
               total_value: _value,
               qualified_opportunities: _opps,
               average_deal_size: avg_deal,
               velocity: _velocity
             } = pipeline

      assert avg_deal > 0

      # Conversion rates
      assert %{
               lead_to_opportunity: lead_conv,
               opportunity_to_closed_won: opp_conv,
               overall_conversion: overall_conv
             } = conversions

      assert lead_conv >= 0 and lead_conv <= 1
      assert opp_conv >= 0 and opp_conv <= 1
      assert overall_conv >= 0 and overall_conv <= 1

      # Verify AI insights provide actionable intelligence
      assert %{
               pipeline_health: health,
               optimization_opportunities: opt_opps,
               trend_analysis: trends,
               predictive_insights: pred_insights
             } = insights

      assert health in [:strong, :moderate, :weak]
      assert is_list(opt_opps)
      assert is_map(trends)
      assert is_map(pred_insights)

      # Verify predictive analytics
      assert %{
               growth_projection: growth,
               pipeline_forecast: forecast,
               conversion_optimization_potential: conv_opt,
               velocity_improvement_potential: vel_improvement
             } = predictive

      # Can have negative growth
      assert growth >= -100
      # Reasonable upper bound
      assert growth <= 1000
      assert is_map(forecast)
      assert is_map(conv_opt)
      assert is_map(vel_improvement)

      # Verify optimization recommendations are actionable
      assert is_list(recommendations)
      refute Enum.empty?(recommendations)

      recommendation = List.first(recommendations)

      assert %{
               category: category,
               recommendation: rec_text,
               impact: impact,
               effort: effort,
               timeline: timeline
             } = recommendation

      assert is_atom(category)
      assert is_binary(rec_text)
      assert impact in [:high, :medium, :low]
      assert effort in [:high, :medium, :low]
      assert is_binary(timeline)

      # Verify timestamp
      assert %DateTime{} = timestamp
    end

    test "analytics remain consistent across multiple calls" do
      {:ok, analytics1} = Engine.get_sales_performance_analytics()
      {:ok, analytics2} = Engine.get_sales_performance_analytics()

      # Core metrics should be consistent (allowing for minor variations)
      assert analytics1.performance_metrics.pipeline.total_value ==
               analytics2.performance_metrics.pipeline.total_value

      assert analytics1.ai_insights.pipeline_health ==
               analytics2.ai_insights.pipeline_health
    end
  end

  describe "integration and performance tests" do
    test "all functions execute within acceptable time limits" do
      # Lead generation should complete within 5 seconds
      start_time = System.monotonic_time()

      target_profile = %{industry: "technology"}
      generation_params = %{target_quantity: 10, timeline_days: 30}

      {:ok, _results} = Engine.execute_autonomous_lead_generation(target_profile, generation_params)

      execution_time = System.monotonic_time() - start_time
      execution_ms = System.convert_time_unit(execution_time, :native, :millisecond)

      assert execution_ms < 5000, "Lead generation took #{execution_ms}ms, expected < 5000ms"
    end

    test "functions handle concurrent execution safely" do
      # Test concurrent execution of different functions
      tasks = [
        Task.async(fn -> Engine.get_sales_performance_analytics() end),
        Task.async(fn ->
          Engine.execute_autonomous_lead_generation(%{industry: "tech"}, %{target_quantity: 5})
        end),
        Task.async(fn ->
          Engine.accelerate_deal_progression(Ecto.UUID.generate(), :standard)
        end)
      ]

      results = Task.await_many(tasks, 10_000)

      # All tasks should complete successfully
      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "error handling and recovery mechanisms" do
      # Test with invalid inputs to verify graceful error handling
      invalid_cases = [
        {&Engine.execute_autonomous_lead_generation/2, [nil, nil]},
        {&Engine.optimize_sales_sequences/2, [%{}, nil]},
        {&Engine.execute_intelligent_engagement/2, ["invalid_id", %{}]},
        {&Engine.accelerate_deal_progression/2, [nil, :invalid_mode]}
      ]

      Enum.each(invalid_cases, fn {function, args} ->
        # Should either succeed with defaults or return appropriate error
        result = apply(function, args)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end

    @tag :integration
    test "full customer acquisition workflow integration" do
      # Test complete workflow from lead generation to deal acceleration

      # Step 1: Generate leads
      {:ok, leads} =
        Engine.execute_autonomous_lead_generation(
          %{industry: "cybersecurity", company_size: "enterprise"},
          %{target_quantity: 10}
        )

      refute Enum.empty?(leads.prospects)

      # Step 2: Execute intelligent engagement for first prospect
      first_prospect = List.first(leads.prospects)

      {:ok, engagement} =
        Engine.execute_intelligent_engagement(
          first_prospect.id,
          %{stage: "initial_outreach"}
        )

      assert engagement.predicted_outcome.success_probability > 0

      # Step 3: Accelerate deal progression
      deal_id = Ecto.UUID.generate()
      {:ok, acceleration} = Engine.accelerate_deal_progression(deal_id, :breakthrough)

      assert acceleration.timeline_reduction > 0

      # Step 4: Get performance analytics
      {:ok, analytics} = Engine.get_sales_performance_analytics()

      assert analytics.ai_insights.pipeline_health in [:strong, :moderate, :weak]

      # Verify workflow coherence
      assert is_map(leads.projected_pipeline)
      assert is_map(engagement.engagement_strategy)
      assert is_map(acceleration.acceleration_plan)
      assert is_map(analytics.performance_metrics)
    end
  end
end
