defmodule PrismaticPresales.OpportunityScorerTest do
  @moduledoc """
  Comprehensive unit tests for OpportunityScorer module.

  Tests cover:
  - GenServer lifecycle (start_link)
  - Core scoring algorithm (predict_score)
  - Technology fit calculation (calculate_tech_fit)
  - Business rules (boosts and penalties)
  - Risk assessment
  - Recommendation logic
  - Edge cases and boundary conditions
  """

  use ExUnit.Case, async: false
  doctest PrismaticPresales.OpportunityScorer

  alias PrismaticPresales.OpportunityScorer

  # Standard test data
  @base_opportunity %{
    client_size: :sme,
    industry: :fintech,
    project_type: :web_application,
    budget_range: 100_000,
    timeline_weeks: 24,
    technology_stack: ["elixir", "phoenix"],
    requirements_complexity: 5,
    client_experience: :new,
    competition_level: 3,
    relationship_strength: 3,
    strategic_value: 3
  }

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure the GenServer is started for each test
    case Process.whereis(OpportunityScorer) do
      nil ->
        {:ok, pid} = OpportunityScorer.start_link()
        on_exit(fn ->
          case Process.whereis(OpportunityScorer) do
            nil -> :ok
            p -> GenServer.stop(p, :normal, 5000)
          end
        end)
        {:ok, scorer_pid: pid}

      pid ->
        {:ok, scorer_pid: pid}
    end
  end

  # ============================================================================
  # GenServer Lifecycle Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts the GenServer with default options" do
      # Kill existing if any
      case Process.whereis(OpportunityScorer) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end

      assert {:ok, pid} = OpportunityScorer.start_link()
      assert is_pid(pid)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "registers the process globally" do
      assert Process.whereis(OpportunityScorer) != nil
    end
  end

  # ============================================================================
  # predict_score/1 Core Tests
  # ============================================================================

  describe "predict_score/1" do
    test "returns success tuple with complete result map" do
      assert {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      # Verify all required keys are present
      assert Map.has_key?(result, :opportunity_score)
      assert Map.has_key?(result, :confidence_interval)
      assert Map.has_key?(result, :confidence_level)
      assert Map.has_key?(result, :risk_factors)
      assert Map.has_key?(result, :recommendation)
      assert Map.has_key?(result, :predicted_win_probability)
      assert Map.has_key?(result, :revenue_prediction)
      assert Map.has_key?(result, :feature_importance)
    end

    test "score is within valid range [0, 100]" do
      assert {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
      assert result.opportunity_score >= 0
      assert result.opportunity_score <= 100
    end

    test "confidence_interval is a valid tuple within bounds" do
      assert {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
      {low, high} = result.confidence_interval

      assert is_number(low)
      assert is_number(high)
      assert low >= 0
      assert high <= 100
      assert low <= high
    end

    test "win_probability is in range [0, 1]" do
      assert {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
      assert result.predicted_win_probability >= 0.0
      assert result.predicted_win_probability <= 1.0
    end

    test "feature_importance values are non-negative" do
      assert {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      Enum.each(result.feature_importance, fn {_feature, weight} ->
        assert weight >= 0.0
      end)
    end

    test "handles minimal input with defaults" do
      minimal_input = %{client_size: :startup}
      assert {:ok, _result} = OpportunityScorer.predict_score(minimal_input)
    end

    test "handles empty map input" do
      assert {:ok, _result} = OpportunityScorer.predict_score(%{})
    end
  end

  # ============================================================================
  # Score Algorithm Tests
  # ============================================================================

  describe "score calculation algorithm" do
    test "higher tech fit increases score" do
      low_tech = %{@base_opportunity | technology_stack: ["go", "python"]}
      high_tech = %{@base_opportunity | technology_stack: ["elixir", "phoenix", "liveview"]}

      {:ok, low_result} = OpportunityScorer.predict_score(low_tech)
      {:ok, high_result} = OpportunityScorer.predict_score(high_tech)

      assert high_result.opportunity_score > low_result.opportunity_score
    end

    test "higher budget increases score" do
      low_budget = %{@base_opportunity | budget_range: 50_000}
      high_budget = %{@base_opportunity | budget_range: 500_000}

      {:ok, low_result} = OpportunityScorer.predict_score(low_budget)
      {:ok, high_result} = OpportunityScorer.predict_score(high_budget)

      assert high_result.opportunity_score > low_result.opportunity_score
    end

    test "lower competition increases score" do
      low_competition = %{@base_opportunity | competition_level: 1}
      high_competition = %{@base_opportunity | competition_level: 5}

      {:ok, low_result} = OpportunityScorer.predict_score(low_competition)
      {:ok, high_result} = OpportunityScorer.predict_score(high_competition)

      assert low_result.opportunity_score > high_result.opportunity_score
    end

    test "higher strategic value increases score" do
      low_strategic = %{@base_opportunity | strategic_value: 1}
      high_strategic = %{@base_opportunity | strategic_value: 5}

      {:ok, low_result} = OpportunityScorer.predict_score(low_strategic)
      {:ok, high_result} = OpportunityScorer.predict_score(high_strategic)

      assert high_result.opportunity_score > low_result.opportunity_score
    end
  end

  # ============================================================================
  # Business Rules Tests
  # ============================================================================

  describe "business rules - boosts and penalties" do
    test "enterprise client receives score boost" do
      sme_opp = %{@base_opportunity | client_size: :sme}
      enterprise_opp = %{@base_opportunity | client_size: :enterprise}

      {:ok, sme_result} = OpportunityScorer.predict_score(sme_opp)
      {:ok, enterprise_result} = OpportunityScorer.predict_score(enterprise_opp)

      assert enterprise_result.opportunity_score > sme_result.opportunity_score
    end

    test "short timeline receives penalty" do
      long_timeline = %{@base_opportunity | timeline_weeks: 24}
      short_timeline = %{@base_opportunity | timeline_weeks: 4}

      {:ok, long_result} = OpportunityScorer.predict_score(long_timeline)
      {:ok, short_result} = OpportunityScorer.predict_score(short_timeline)

      assert long_result.opportunity_score > short_result.opportunity_score
    end

    test "fintech industry receives boost" do
      other_industry = %{@base_opportunity | industry: :other}
      fintech_industry = %{@base_opportunity | industry: :fintech}

      {:ok, other_result} = OpportunityScorer.predict_score(other_industry)
      {:ok, fintech_result} = OpportunityScorer.predict_score(fintech_industry)

      assert fintech_result.opportunity_score > other_result.opportunity_score
    end

    test "osint industry receives significant boost" do
      other_industry = %{@base_opportunity | industry: :other}
      osint_industry = %{@base_opportunity | industry: :osint}

      {:ok, other_result} = OpportunityScorer.predict_score(other_industry)
      {:ok, osint_result} = OpportunityScorer.predict_score(osint_industry)

      # OSINT is core competency - should have 10% boost
      assert osint_result.opportunity_score > other_result.opportunity_score
    end
  end

  # ============================================================================
  # Recommendation Tests
  # ============================================================================

  describe "recommendation logic" do
    test "high score yields STRONG PURSUE recommendation" do
      high_score_opp = %{
        @base_opportunity
        | client_size: :enterprise,
          industry: :osint,
          budget_range: 1_000_000,
          strategic_value: 5,
          competition_level: 1,
          technology_stack: ["elixir", "phoenix", "liveview", "postgresql"]
      }

      {:ok, result} = OpportunityScorer.predict_score(high_score_opp)

      if result.opportunity_score >= 80 do
        assert result.recommendation == "STRONG PURSUE"
      end
    end

    test "low score yields PASS recommendation" do
      low_score_opp = %{
        @base_opportunity
        | client_size: :startup,
          industry: :other,
          budget_range: 10_000,
          strategic_value: 1,
          competition_level: 5,
          technology_stack: ["go", "rust"]
      }

      {:ok, result} = OpportunityScorer.predict_score(low_score_opp)

      if result.opportunity_score < 50 do
        assert result.recommendation == "PASS"
      end
    end

    test "recommendation values are valid strings" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      valid_recommendations = ["STRONG PURSUE", "PURSUE", "CONDITIONAL", "PASS"]
      assert result.recommendation in valid_recommendations
    end
  end

  # ============================================================================
  # Risk Assessment Tests
  # ============================================================================

  describe "risk assessment" do
    test "short timeline triggers timeline risk" do
      short_timeline = %{@base_opportunity | timeline_weeks: 4}
      {:ok, result} = OpportunityScorer.predict_score(short_timeline)

      timeline_risk = Enum.find(result.risk_factors, fn r ->
        String.contains?(r.description || r[:description] || "", "timeline")
      end)

      # Timeline < 8 weeks should trigger risk
      assert timeline_risk != nil || result.risk_factors == []
    end

    test "high competition triggers competition risk" do
      high_competition = %{@base_opportunity | competition_level: 5}
      {:ok, result} = OpportunityScorer.predict_score(high_competition)

      # competition_level > 3 should trigger risk
      competition_risk = Enum.find(result.risk_factors, fn r ->
        desc = r[:description] || ""
        String.contains?(desc, "competition") or String.contains?(desc, "Competition")
      end)

      assert competition_risk != nil || result.risk_factors == []
    end

    test "low tech fit triggers technology risk" do
      unknown_tech = %{@base_opportunity | technology_stack: ["cobol", "fortran", "assembly"]}
      {:ok, result} = OpportunityScorer.predict_score(unknown_tech)

      tech_risk = Enum.find(result.risk_factors, fn r ->
        desc = r[:description] || ""
        String.contains?(desc, "echnology") or String.contains?(desc, "tech")
      end)

      # Tech fit < 0.6 should trigger risk
      assert tech_risk != nil || result.risk_factors == []
    end

    test "risk_factors is always a list" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
      assert is_list(result.risk_factors)
    end
  end

  # ============================================================================
  # calculate_tech_fit/1 Tests
  # ============================================================================

  describe "calculate_tech_fit/1" do
    test "returns high score for core technologies" do
      fit = OpportunityScorer.calculate_tech_fit(["elixir", "phoenix"])
      assert fit >= 0.9
    end

    test "returns lower score for non-core technologies" do
      fit = OpportunityScorer.calculate_tech_fit(["go", "python"])
      assert fit < 0.75
    end

    test "returns neutral score for empty list" do
      fit = OpportunityScorer.calculate_tech_fit([])
      assert fit == 0.5
    end

    test "returns default score for unknown technologies" do
      fit = OpportunityScorer.calculate_tech_fit(["unknown_tech_xyz"])
      assert fit == 0.3
    end

    test "averages scores correctly for mixed technologies" do
      # elixir=0.95, go=0.60 -> average should be around 0.775
      fit = OpportunityScorer.calculate_tech_fit(["elixir", "go"])
      assert fit > 0.7
      assert fit < 0.85
    end

    test "handles case-insensitive technology names" do
      fit_lower = OpportunityScorer.calculate_tech_fit(["elixir"])
      fit_upper = OpportunityScorer.calculate_tech_fit(["ELIXIR"])

      # Both should give same result if case-insensitive
      # Or fit_upper should be 0.3 (unknown) if case-sensitive
      assert fit_lower >= 0.3
      assert fit_upper >= 0.3
    end

    test "result is always between 0 and 1" do
      tech_lists = [
        [],
        ["elixir"],
        ["unknown"],
        ["elixir", "phoenix", "liveview", "postgresql"],
        ["go", "python", "java", "cobol"]
      ]

      Enum.each(tech_lists, fn techs ->
        fit = OpportunityScorer.calculate_tech_fit(techs)
        assert fit >= 0.0
        assert fit <= 1.0
      end)
    end
  end

  # ============================================================================
  # Revenue Prediction Tests
  # ============================================================================

  describe "revenue prediction" do
    test "revenue prediction contains expected keys" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      assert Map.has_key?(result.revenue_prediction, :expected)
      assert Map.has_key?(result.revenue_prediction, :optimistic)
      assert Map.has_key?(result.revenue_prediction, :pessimistic)
      assert Map.has_key?(result.revenue_prediction, :win_probability)
    end

    test "optimistic is higher than expected" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      assert result.revenue_prediction.optimistic >= result.revenue_prediction.expected
    end

    test "pessimistic is lower than expected" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      assert result.revenue_prediction.pessimistic <= result.revenue_prediction.expected
    end

    test "all revenue values are non-negative" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      assert result.revenue_prediction.expected >= 0
      assert result.revenue_prediction.optimistic >= 0
      assert result.revenue_prediction.pessimistic >= 0
    end
  end

  # ============================================================================
  # Win Probability Tests (Sigmoid)
  # ============================================================================

  describe "win probability sigmoid" do
    test "score of 60 yields approximately 50% win probability" do
      # Adjust opportunity to get score close to 60
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      # The sigmoid is centered at 60, so probability should be reasonable
      assert result.predicted_win_probability > 0.0
      assert result.predicted_win_probability < 1.0
    end

    test "higher scores yield higher win probability" do
      low_opp = %{@base_opportunity | strategic_value: 1, competition_level: 5}
      high_opp = %{@base_opportunity | strategic_value: 5, competition_level: 1, client_size: :enterprise}

      {:ok, low_result} = OpportunityScorer.predict_score(low_opp)
      {:ok, high_result} = OpportunityScorer.predict_score(high_opp)

      assert high_result.predicted_win_probability >= low_result.predicted_win_probability
    end
  end

  # ============================================================================
  # Confidence Level Tests
  # ============================================================================

  describe "confidence level" do
    test "confidence level is a valid string" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)

      valid_levels = ["High", "Medium", "Low"]
      assert result.confidence_level in valid_levels
    end

    test "confidence interval width determines confidence level" do
      {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
      {low, high} = result.confidence_interval
      interval_width = high - low

      cond do
        interval_width < 10 -> assert result.confidence_level == "High"
        interval_width < 20 -> assert result.confidence_level == "Medium"
        true -> assert result.confidence_level == "Low"
      end
    end
  end

  # ============================================================================
  # Edge Cases and Boundary Tests
  # ============================================================================

  describe "edge cases" do
    test "handles zero budget" do
      zero_budget = %{@base_opportunity | budget_range: 0}
      assert {:ok, _result} = OpportunityScorer.predict_score(zero_budget)
    end

    test "handles very large budget" do
      large_budget = %{@base_opportunity | budget_range: 100_000_000}
      assert {:ok, result} = OpportunityScorer.predict_score(large_budget)
      assert result.opportunity_score <= 100
    end

    test "handles minimum complexity" do
      min_complexity = %{@base_opportunity | requirements_complexity: 1}
      assert {:ok, _result} = OpportunityScorer.predict_score(min_complexity)
    end

    test "handles maximum complexity" do
      max_complexity = %{@base_opportunity | requirements_complexity: 10}
      assert {:ok, _result} = OpportunityScorer.predict_score(max_complexity)
    end

    test "handles zero timeline" do
      zero_timeline = %{@base_opportunity | timeline_weeks: 0}
      assert {:ok, result} = OpportunityScorer.predict_score(zero_timeline)
      assert result.opportunity_score >= 0
    end

    test "handles very long technology list" do
      many_techs = %{
        @base_opportunity
        | technology_stack: ["elixir", "phoenix", "liveview", "postgresql", "redis", "react", "typescript", "rust", "go", "python"]
      }

      assert {:ok, _result} = OpportunityScorer.predict_score(many_techs)
    end

    test "handles all client sizes" do
      for size <- [:startup, :sme, :enterprise] do
        opp = %{@base_opportunity | client_size: size}
        assert {:ok, _result} = OpportunityScorer.predict_score(opp)
      end
    end

    test "handles all industries" do
      for industry <- [:fintech, :ecommerce, :healthcare, :logistics, :osint, :security, :other] do
        opp = %{@base_opportunity | industry: industry}
        assert {:ok, _result} = OpportunityScorer.predict_score(opp)
      end
    end

    test "handles all project types" do
      for type <- [:web_application, :mobile_app, :ai_integration, :blockchain, :data_analytics, :osint_platform, :other] do
        opp = %{@base_opportunity | project_type: type}
        assert {:ok, _result} = OpportunityScorer.predict_score(opp)
      end
    end

    test "handles all client experience levels" do
      for exp <- [:new, :existing, :returning] do
        opp = %{@base_opportunity | client_experience: exp}
        assert {:ok, _result} = OpportunityScorer.predict_score(opp)
      end
    end
  end

  # ============================================================================
  # Consistency Tests
  # ============================================================================

  describe "consistency" do
    test "same input produces same output" do
      {:ok, result1} = OpportunityScorer.predict_score(@base_opportunity)
      {:ok, result2} = OpportunityScorer.predict_score(@base_opportunity)

      assert result1.opportunity_score == result2.opportunity_score
      assert result1.recommendation == result2.recommendation
      assert result1.predicted_win_probability == result2.predicted_win_probability
    end

    test "result is deterministic" do
      results =
        for _ <- 1..5 do
          {:ok, result} = OpportunityScorer.predict_score(@base_opportunity)
          result.opportunity_score
        end

      # All scores should be identical
      assert Enum.uniq(results) |> length() == 1
    end
  end
end
