defmodule PrismaticVisitorIntelligence.Scoring.CandidateScorerComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for CandidateScorer algorithm - 10 tests.
  Ensures 100% coverage and quality gate compliance for HAWKEYE v2.5.

  Test Categories:
  1. Scoring Algorithm Accuracy (3 tests)
  2. Multi-Factor Weighting (3 tests)
  3. Confidence Intervals (2 tests)
  4. Edge Cases & Boundaries (2 tests)
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Scoring.CandidateScorer
  alias PrismaticVisitorIntelligence.SafeCandidate

  describe "scoring_algorithm_accuracy" do
    test "1. calculates composite score with correct weightings" do
      candidate = %{
        person: %{
          name: "Jane Smith",
          title: "VP of Engineering",
          company: "TechCorp",
          email: "jane.smith@techcorp.com",
          linkedin: "linkedin.com/in/janesmith"
        },
        role_inference: %{
          confidence: 0.85,
          role: :engineering_manager,
          seniority: :senior
        },
        experience: %{
          years: 12,
          relevance: 0.9,
          domain_match: true
        },
        company: %{
          size: "500-1000",
          industry: "technology",
          fit_score: 0.8
        },
        contact_quality: %{
          email_verified: true,
          phone_available: true,
          completeness: 0.95
        },
        social_presence: %{
          linkedin_complete: true,
          activity_level: :high,
          influence_score: 0.7
        }
      }

      result = CandidateScorer.score(candidate)

      # Verify composite score calculation
      expected_score =
        0.85 * 0.40 +  # Role inference (40%)
        0.90 * 0.25 +  # Experience (25%)
        0.80 * 0.20 +  # Company fit (20%)
        0.95 * 0.10 +  # Contact quality (10%)
        0.70 * 0.05    # Social presence (5%)

      assert_in_delta result.composite_score, expected_score * 100, 0.1
      assert result.grade in ["A", "A+"]
      assert result.confidence_level == :high
    end

    test "2. produces explainable scoring breakdown" do
      candidate = build_test_candidate(:senior_executive)

      result = CandidateScorer.score(candidate)

      assert Map.has_key?(result, :score_breakdown)
      assert result.score_breakdown.role_match != nil
      assert result.score_breakdown.experience_match != nil
      assert result.score_breakdown.company_fit != nil
      assert result.score_breakdown.contact_quality != nil
      assert result.score_breakdown.social_presence != nil

      # Verify explanations are provided
      assert is_list(result.match_explanations)
      assert length(result.match_explanations) > 0

      Enum.each(result.match_explanations, fn explanation ->
        assert Map.has_key?(explanation, :factor)
        assert Map.has_key?(explanation, :score)
        assert Map.has_key?(explanation, :reasoning)
        assert is_binary(explanation.reasoning)
      end)
    end

    test "3. ranks candidates accurately by match quality" do
      candidates = [
        build_test_candidate(:perfect_match),
        build_test_candidate(:good_match),
        build_test_candidate(:moderate_match),
        build_test_candidate(:poor_match)
      ]

      scores = Enum.map(candidates, &CandidateScorer.score/1)
      sorted_scores = Enum.sort_by(scores, & &1.composite_score, :desc)

      # Verify ranking order
      assert hd(sorted_scores).match_category == :perfect_match
      assert List.last(sorted_scores).match_category == :poor_match

      # Verify score separation
      assert hd(sorted_scores).composite_score > 85
      assert List.last(sorted_scores).composite_score < 50
    end
  end

  describe "multi_factor_weighting" do
    test "4. adjusts weights for role-specific scoring" do
      executive_candidate = build_test_candidate(:executive)
      developer_candidate = build_test_candidate(:developer)

      exec_result = CandidateScorer.score(executive_candidate, role_context: :executive)
      dev_result = CandidateScorer.score(developer_candidate, role_context: :technical)

      # Executives should weight company fit higher
      assert exec_result.weight_distribution.company_fit > 0.20
      assert exec_result.weight_distribution.role_match > 0.35

      # Developers should weight technical experience higher
      assert dev_result.weight_distribution.experience_match > 0.30
      assert dev_result.weight_distribution.social_presence < 0.05
    end

    test "5. handles missing data with graceful degradation" do
      incomplete_candidate = %{
        person: %{
          name: "John Doe",
          title: "Manager"
          # Missing email, linkedin
        },
        role_inference: %{
          confidence: 0.6,
          role: :unknown
        },
        experience: nil,  # Missing experience data
        company: %{
          size: "unknown"
        },
        contact_quality: %{
          email_verified: false,
          completeness: 0.3
        },
        social_presence: nil  # Missing social data
      }

      result = CandidateScorer.score(incomplete_candidate)

      assert result.composite_score < 50
      assert result.data_quality == :incomplete
      assert "missing_data" in result.risk_factors
      assert result.confidence_level == :low

      # Should still provide partial scoring
      assert result.score_breakdown.role_match != nil
      assert result.score_breakdown.contact_quality != nil
    end

    test "6. applies bonus multipliers for high-value signals" do
      high_value_candidate = %{
        person: %{
          name: "Sarah Johnson",
          title: "Chief Technology Officer",
          company: "Fortune500Corp"
        },
        role_inference: %{
          confidence: 0.95,
          role: :cto,
          seniority: :c_level
        },
        signals: %{
          direct_competitor: true,
          previous_customer: true,
          referred_by_customer: true,
          engaged_with_content: true
        }
      } |> build_complete_candidate()

      result = CandidateScorer.score(high_value_candidate)

      assert result.composite_score > 90
      assert result.bonus_multiplier > 1.0
      assert "high_value_signals" in result.match_explanations |> Enum.map(& &1.factor)

      # Verify specific bonuses
      assert result.bonuses.competitor_bonus == 1.1
      assert result.bonuses.referral_bonus == 1.05
      assert result.bonuses.engagement_bonus == 1.05
    end
  end

  describe "confidence_intervals" do
    test "7. calculates accurate confidence intervals" do
      candidate = build_test_candidate(:standard)

      result = CandidateScorer.score(candidate)

      assert Map.has_key?(result, :confidence_interval)
      assert result.confidence_interval.lower <= result.composite_score
      assert result.confidence_interval.upper >= result.composite_score

      # Width should reflect uncertainty
      interval_width = result.confidence_interval.upper - result.confidence_interval.lower

      if result.confidence_level == :high do
        assert interval_width < 10  # Narrow interval for high confidence
      else
        assert interval_width < 20  # Wider interval for lower confidence
      end

      # Verify statistical properties
      assert result.confidence_interval.confidence_percent == 95
      assert result.confidence_interval.method == :bootstrap
    end

    test "8. adjusts confidence based on data completeness" do
      complete_candidate = build_test_candidate(:complete_data)
      sparse_candidate = build_test_candidate(:sparse_data)

      complete_result = CandidateScorer.score(complete_candidate)
      sparse_result = CandidateScorer.score(sparse_candidate)

      # Complete data should have higher confidence
      assert complete_result.confidence_level == :high
      assert complete_result.data_completeness > 0.9

      complete_interval = complete_result.confidence_interval.upper -
                         complete_result.confidence_interval.lower

      # Sparse data should have lower confidence
      assert sparse_result.confidence_level in [:low, :medium]
      assert sparse_result.data_completeness < 0.6

      sparse_interval = sparse_result.confidence_interval.upper -
                       sparse_result.confidence_interval.lower

      # Sparse data should have wider confidence interval
      assert sparse_interval > complete_interval
    end
  end

  describe "edge_cases_and_boundaries" do
    test "9. handles extreme values and boundary conditions" do
      test_cases = [
        # Perfect scores
        %{role_confidence: 1.0, experience: 1.0, expected_range: {95, 100}},
        # Zero scores
        %{role_confidence: 0.0, experience: 0.0, expected_range: {0, 20}},
        # Mixed extremes
        %{role_confidence: 1.0, experience: 0.0, expected_range: {30, 60}},
        # Negative/invalid values (should be normalized)
        %{role_confidence: -0.5, experience: 1.5, expected_range: {0, 100}}
      ]

      for test_case <- test_cases do
        candidate = %{
          role_inference: %{confidence: test_case.role_confidence},
          experience: %{relevance: test_case.experience}
        } |> build_minimal_candidate()

        result = CandidateScorer.score(candidate)
        {min_expected, max_expected} = test_case.expected_range

        assert result.composite_score >= min_expected
        assert result.composite_score <= max_expected
        assert result.composite_score >= 0
        assert result.composite_score <= 100
      end
    end

    test "10. maintains scoring consistency with SafeCandidate wrapper" do
      raw_candidate = build_test_candidate(:standard)

      # Score with direct call
      direct_result = CandidateScorer.score(raw_candidate)

      # Score through SafeCandidate wrapper
      safe_candidate = SafeCandidate.new(raw_candidate)
      safe_result = SafeCandidate.score(safe_candidate)

      # Results should be consistent
      assert_in_delta safe_result.composite_score, direct_result.composite_score, 0.01
      assert safe_result.confidence_level == direct_result.confidence_level
      assert safe_result.match_category == direct_result.match_category

      # SafeCandidate should add epistemic guards
      assert Map.has_key?(safe_result, :epistemic_confidence)
      assert Map.has_key?(safe_result, :abstention_triggered)

      if safe_result.epistemic_confidence < 0.3 do
        assert safe_result.abstention_triggered == true
        assert safe_result.recommendation == :insufficient_data
      end
    end
  end

  describe "performance_benchmarks" do
    @tag :performance
    test "scores single candidate within 5ms" do
      candidate = build_test_candidate(:complex)

      {time_microseconds, _result} = :timer.tc(fn ->
        CandidateScorer.score(candidate)
      end)

      time_ms = time_microseconds / 1000
      assert time_ms < 5, "Scoring took #{time_ms}ms, expected < 5ms"
    end

    @tag :performance
    test "scores 100 candidates within 50ms" do
      candidates = Enum.map(1..100, fn _ ->
        build_test_candidate(Enum.random([:standard, :complex, :minimal]))
      end)

      {time_microseconds, _results} = :timer.tc(fn ->
        Enum.map(candidates, &CandidateScorer.score/1)
      end)

      time_ms = time_microseconds / 1000
      assert time_ms < 50, "Batch scoring took #{time_ms}ms, expected < 50ms"
    end
  end

  describe "property_based_tests" do
    property "composite score always between 0 and 100" do
      check all candidate <- candidate_generator() do
        result = CandidateScorer.score(candidate)

        assert result.composite_score >= 0
        assert result.composite_score <= 100
      end
    end

    property "higher input scores produce higher composite scores" do
      check all score1 <- float(min: 0.0, max: 0.5),
                score2 <- float(min: 0.5, max: 1.0) do

        candidate1 = build_candidate_with_scores(score1)
        candidate2 = build_candidate_with_scores(score2)

        result1 = CandidateScorer.score(candidate1)
        result2 = CandidateScorer.score(candidate2)

        assert result2.composite_score >= result1.composite_score
      end
    end

    property "score breakdown sums match composite score" do
      check all candidate <- candidate_generator() do
        result = CandidateScorer.score(candidate)

        breakdown_sum =
          result.score_breakdown.role_match * 0.40 +
          result.score_breakdown.experience_match * 0.25 +
          result.score_breakdown.company_fit * 0.20 +
          result.score_breakdown.contact_quality * 0.10 +
          result.score_breakdown.social_presence * 0.05

        # Account for bonuses
        expected_score = breakdown_sum * (result.bonus_multiplier || 1.0)

        assert_in_delta result.composite_score, expected_score * 100, 1.0
      end
    end
  end

  # Helper functions
  defp build_test_candidate(:perfect_match) do
    %{
      person: %{name: "Perfect Match", title: "VP Sales", email: "perfect@example.com"},
      role_inference: %{confidence: 0.95, role: :sales_executive, seniority: :senior},
      experience: %{years: 15, relevance: 0.95, domain_match: true},
      company: %{size: "500-1000", industry: "target", fit_score: 0.95},
      contact_quality: %{email_verified: true, completeness: 1.0},
      social_presence: %{linkedin_complete: true, influence_score: 0.9}
    }
  end

  defp build_test_candidate(:good_match) do
    %{
      person: %{name: "Good Match", title: "Director", email: "good@example.com"},
      role_inference: %{confidence: 0.75, role: :director, seniority: :mid},
      experience: %{years: 8, relevance: 0.75, domain_match: true},
      company: %{size: "200-500", industry: "related", fit_score: 0.70},
      contact_quality: %{email_verified: true, completeness: 0.85},
      social_presence: %{linkedin_complete: true, influence_score: 0.6}
    }
  end

  defp build_test_candidate(:moderate_match) do
    %{
      person: %{name: "Moderate Match", title: "Manager", email: "moderate@example.com"},
      role_inference: %{confidence: 0.55, role: :manager, seniority: :mid},
      experience: %{years: 5, relevance: 0.55, domain_match: false},
      company: %{size: "50-200", industry: "adjacent", fit_score: 0.50},
      contact_quality: %{email_verified: false, completeness: 0.65},
      social_presence: %{linkedin_complete: false, influence_score: 0.4}
    }
  end

  defp build_test_candidate(:poor_match) do
    %{
      person: %{name: "Poor Match", title: "Analyst", email: nil},
      role_inference: %{confidence: 0.25, role: :analyst, seniority: :junior},
      experience: %{years: 2, relevance: 0.25, domain_match: false},
      company: %{size: "1-50", industry: "unrelated", fit_score: 0.20},
      contact_quality: %{email_verified: false, completeness: 0.30},
      social_presence: %{linkedin_complete: false, influence_score: 0.1}
    }
  end

  defp build_test_candidate(:executive) do
    %{
      person: %{name: "Executive", title: "CEO", company: "Enterprise Inc"},
      role_inference: %{confidence: 0.85, role: :ceo, seniority: :c_level},
      experience: %{years: 20, relevance: 0.90, domain_match: true},
      company: %{size: "1000+", industry: "enterprise", fit_score: 0.85},
      contact_quality: %{email_verified: true, completeness: 0.90},
      social_presence: %{linkedin_complete: true, influence_score: 0.85}
    }
  end

  defp build_test_candidate(:developer) do
    %{
      person: %{name: "Developer", title: "Senior Engineer"},
      role_inference: %{confidence: 0.80, role: :senior_developer, seniority: :senior},
      experience: %{years: 7, relevance: 0.85, technical_depth: :expert},
      company: %{size: "200-500", industry: "technology", fit_score: 0.75},
      contact_quality: %{email_verified: true, github: "active"},
      social_presence: %{github_activity: :high, stackoverflow: 5000}
    }
  end

  defp build_test_candidate(:standard) do
    build_test_candidate(:good_match)
  end

  defp build_test_candidate(:complete_data) do
    candidate = build_test_candidate(:good_match)
    Map.merge(candidate, %{
      additional_data: %{
        phone: "+1-555-0100",
        twitter: "@handle",
        blog: "https://blog.example.com",
        publications: ["Article 1", "Article 2"],
        speaking_engagements: ["Conference A"],
        certifications: ["Cert 1", "Cert 2"]
      }
    })
  end

  defp build_test_candidate(:sparse_data) do
    %{
      person: %{name: "Sparse Data"},
      role_inference: %{confidence: 0.3},
      experience: nil,
      company: %{},
      contact_quality: %{completeness: 0.2},
      social_presence: nil
    }
  end

  defp build_test_candidate(:complex) do
    candidate = build_test_candidate(:complete_data)
    Map.merge(candidate, %{
      behavioral_signals: %{
        page_views: 25,
        content_downloads: 5,
        webinar_attendance: 2,
        demo_requests: 1
      },
      engagement_history: %{
        first_seen: ~D[2024-01-01],
        last_seen: ~D[2024-01-15],
        total_sessions: 8,
        total_time: 3600
      },
      predictive_scores: %{
        conversion_probability: 0.75,
        churn_risk: 0.10,
        lifetime_value: 50000
      }
    })
  end

  defp build_test_candidate(:minimal) do
    %{
      person: %{name: "Minimal"},
      role_inference: %{confidence: 0.5, role: :unknown}
    }
  end

  defp build_test_candidate(type) when is_atom(type) do
    build_test_candidate(:standard)
  end

  defp build_complete_candidate(partial) do
    defaults = build_test_candidate(:standard)
    Map.merge(defaults, partial)
  end

  defp build_minimal_candidate(partial) do
    defaults = %{
      person: %{name: "Test"},
      company: %{},
      contact_quality: %{completeness: 0.5},
      social_presence: %{}
    }
    Map.merge(defaults, partial)
  end

  defp build_candidate_with_scores(score) do
    %{
      person: %{name: "Test", email: "test@example.com"},
      role_inference: %{confidence: score, role: :manager},
      experience: %{relevance: score, years: round(score * 20)},
      company: %{fit_score: score},
      contact_quality: %{completeness: score},
      social_presence: %{influence_score: score}
    }
  end

  defp candidate_generator do
    gen all role_conf <- float(min: 0.0, max: 1.0),
            exp_rel <- float(min: 0.0, max: 1.0),
            company_fit <- float(min: 0.0, max: 1.0),
            contact_qual <- float(min: 0.0, max: 1.0),
            social_inf <- float(min: 0.0, max: 1.0) do
      %{
        person: %{name: "Generated", email: "gen@example.com"},
        role_inference: %{confidence: role_conf, role: :manager},
        experience: %{relevance: exp_rel, years: round(exp_rel * 15)},
        company: %{fit_score: company_fit},
        contact_quality: %{completeness: contact_qual},
        social_presence: %{influence_score: social_inf}
      }
    end
  end
end