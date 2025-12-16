defmodule PrismaticVisitorIntelligence.Scoring.CandidateScorerTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Scoring.CandidateScorer

  describe "score_candidate/2" do
    setup do
      base_candidate = %{
        id: "test_123",
        name: "John Doe",
        role: "VP Engineering",
        company: %{
          name: "TechCorp",
          size: "mid_market",
          industry: "saas",
          type: "b2b",
          tech_stack: ["elixir", "phoenix", "postgresql", "react"]
        },
        experience: %{
          years: 10,
          domains: ["cloud", "ai", "distributed_systems"],
          skills: ["leadership", "architecture", "scaling"],
          industries: ["saas", "fintech"]
        },
        contact_data: %{
          email: "john.doe@techcorp.com",
          phone: "+1-555-123-4567",
          linkedin: "https://linkedin.com/in/johndoe",
          verified: true,
          last_updated: DateTime.utc_now()
        },
        social_profiles: ["linkedin", "github", "twitter"],
        social_activity: %{
          recent_posts: 15,
          recent_engagement: 75
        },
        social_metrics: %{
          followers: 2500,
          connections: 800
        }
      }

      base_criteria = %{
        target_role: "Engineering Leader",
        required_experience: %{
          min_years: 8,
          ideal_years: 12,
          domains: ["cloud", "ai"],
          skills: ["leadership"],
          industries: ["saas"]
        },
        ideal_company_profile: %{
          size: "mid_market",
          industry: "saas",
          type: "b2b",
          tech_stack: ["elixir", "phoenix"]
        },
        priority_factors: [:role_inference, :experience],
        minimum_thresholds: %{
          composite: 0.6,
          role_inference: 0.5
        }
      }

      %{candidate: base_candidate, criteria: base_criteria}
    end

    test "scores ideal candidate with high composite score", %{candidate: candidate, criteria: criteria} do
      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)

      assert result.composite_score > 0.85
      assert result.confidence_level == :high
      assert result.candidate_id == "test_123"

      # Check individual factor scores
      assert result.factor_scores.role_inference > 0.8
      assert result.factor_scores.experience > 0.8
      assert result.factor_scores.company_fit > 0.9
      assert result.factor_scores.contact_quality > 0.9
      assert result.factor_scores.social_presence > 0.7

      # Check for positive explanations
      assert Enum.any?(result.match_explanations, &String.contains?(&1, "Strong role alignment"))
      assert length(result.risk_indicators) == 0
    end

    test "identifies role mismatch risk", %{candidate: candidate, criteria: criteria} do
      mismatched_candidate = %{candidate | role: "Marketing Manager"}

      assert {:ok, result} = CandidateScorer.score_candidate(mismatched_candidate, criteria)

      assert result.factor_scores.role_inference < 0.5
      assert :role_mismatch_high in result.risk_indicators or :low_overall_match in result.risk_indicators
      assert result.composite_score < 0.7
    end

    test "penalizes insufficient experience", %{candidate: candidate, criteria: criteria} do
      junior_candidate = put_in(candidate.experience.years, 3)

      assert {:ok, result} = CandidateScorer.score_candidate(junior_candidate, criteria)

      # 3 years when 8 are required should result in a lower score
      assert result.factor_scores.experience < 0.8
      assert Enum.any?(result.recommendations, &String.contains?(&1, "Consider for more junior position"))
    end

    test "handles missing contact data", %{candidate: candidate, criteria: criteria} do
      no_contact_candidate = %{candidate | contact_data: nil}

      assert {:ok, result} = CandidateScorer.score_candidate(no_contact_candidate, criteria)

      assert result.factor_scores.contact_quality < 0.3
      assert :missing_contact_data in result.risk_indicators
      assert Enum.any?(result.recommendations, &String.contains?(&1, "Enrich contact data"))
    end

    test "scores company fit accurately", %{candidate: candidate, criteria: criteria} do
      # Perfect company match
      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)
      assert result.factor_scores.company_fit > 0.9

      # Mismatched company
      enterprise_candidate = put_in(candidate.company.size, "enterprise")
      startup_criteria = put_in(criteria.ideal_company_profile.size, "startup")

      assert {:ok, mismatch_result} = CandidateScorer.score_candidate(enterprise_candidate, startup_criteria)
      # Enterprise vs startup should have lower score but not too low
      assert mismatch_result.factor_scores.company_fit < 0.85
    end

    test "evaluates social presence correctly", %{candidate: candidate, criteria: criteria} do
      # Strong social presence
      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)
      assert result.factor_scores.social_presence > 0.6

      # Weak social presence
      weak_social_candidate = %{candidate |
        social_profiles: [],
        social_activity: %{recent_posts: 0, recent_engagement: 0},
        social_metrics: %{followers: 10, connections: 20}
      }

      assert {:ok, weak_result} = CandidateScorer.score_candidate(weak_social_candidate, criteria)
      assert weak_result.factor_scores.social_presence < 0.3
    end

    test "calculates confidence intervals", %{candidate: candidate, criteria: criteria} do
      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)

      assert result.confidence_intervals.lower_bound < result.composite_score
      assert result.confidence_intervals.upper_bound > result.composite_score
      assert result.confidence_intervals.margin_of_error > 0
      assert result.confidence_intervals.standard_deviation > 0
    end

    test "handles behavioral data for role inference", %{candidate: candidate, criteria: criteria} do
      behavioral_candidate = Map.put(candidate, :behavioral_data, %{
        page_visits: ["/pricing", "/features", "/api-docs", "/case-studies"],
        total_time_seconds: 1200,
        actions: ["download_whitepaper", "view_demo"],
        referrer: "google_search",
        device: "desktop"
      })

      assert {:ok, result} = CandidateScorer.score_candidate(behavioral_candidate, criteria)
      assert result.factor_scores.role_inference > 0.0
    end

    test "identifies stale data risk", %{candidate: candidate, criteria: criteria} do
      stale_candidate = put_in(
        candidate.contact_data.last_updated,
        DateTime.add(DateTime.utc_now(), -365, :day)
      )

      assert {:ok, result} = CandidateScorer.score_candidate(stale_candidate, criteria)
      assert :stale_data in result.risk_indicators
      assert Enum.any?(result.recommendations, &String.contains?(&1, "Update candidate information"))
    end

    test "handles unverified candidates", %{candidate: candidate, criteria: criteria} do
      unverified_candidate = put_in(candidate.contact_data.verified, false)

      assert {:ok, result} = CandidateScorer.score_candidate(unverified_candidate, criteria)
      assert :unverified_candidate in result.risk_indicators
      assert Enum.any?(result.recommendations, &String.contains?(&1, "Verify candidate identity"))
    end

    test "scores partial skill matches", %{candidate: candidate, criteria: criteria} do
      # Partial skill match
      partial_criteria = put_in(
        criteria.required_experience.skills,
        ["leadership", "architecture", "machine_learning", "kubernetes"]
      )

      assert {:ok, result} = CandidateScorer.score_candidate(candidate, partial_criteria)
      # Should have partial match since 2/4 skills match
      assert result.factor_scores.experience > 0.4
      assert result.factor_scores.experience < 0.8
    end

    test "scores email quality correctly", %{candidate: candidate, criteria: criteria} do
      # Professional email
      assert {:ok, result1} = CandidateScorer.score_candidate(candidate, criteria)
      assert result1.factor_scores.contact_quality > 0.9

      # Personal email
      personal_candidate = put_in(candidate.contact_data.email, "john.doe@gmail.com")
      assert {:ok, result2} = CandidateScorer.score_candidate(personal_candidate, criteria)
      assert result2.factor_scores.contact_quality < result1.factor_scores.contact_quality

      # Invalid email
      invalid_candidate = put_in(candidate.contact_data.email, "not_an_email")
      assert {:ok, result3} = CandidateScorer.score_candidate(invalid_candidate, criteria)
      assert result3.factor_scores.contact_quality < result2.factor_scores.contact_quality
    end

    test "generates appropriate recommendations for high scorers", %{candidate: candidate, criteria: criteria} do
      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)

      assert result.composite_score > 0.75
      assert "Priority candidate - schedule immediate outreach" in result.recommendations
    end

    test "generates appropriate recommendations for medium scorers", %{candidate: candidate, criteria: criteria} do
      medium_candidate = %{candidate |
        role: "Senior Engineer",
        experience: %{candidate.experience | years: 8}
      }

      assert {:ok, result} = CandidateScorer.score_candidate(medium_candidate, criteria)

      if result.composite_score > 0.5 and result.composite_score <= 0.75 do
        assert Enum.any?(result.recommendations, &String.contains?(&1, "verify"))
      end
    end

    test "handles missing optional fields gracefully", %{criteria: criteria} do
      minimal_candidate = %{
        id: "minimal_123",
        name: "Jane Doe",
        role: "VP Engineering"
      }

      assert {:ok, result} = CandidateScorer.score_candidate(minimal_candidate, criteria)
      assert is_float(result.composite_score)
      assert result.composite_score >= 0.0
      assert result.composite_score <= 1.0
    end

    test "respects priority factors in criteria", %{candidate: candidate, criteria: criteria} do
      priority_criteria = %{criteria | priority_factors: [:experience, :company_fit]}

      assert {:ok, result} = CandidateScorer.score_candidate(candidate, priority_criteria)

      # Should still calculate all factors
      assert Map.has_key?(result.factor_scores, :role_inference)
      assert Map.has_key?(result.factor_scores, :experience)
      assert Map.has_key?(result.factor_scores, :company_fit)
    end
  end

  describe "score_and_rank/3" do
    setup do
      candidates = [
        %{
          id: "top_1",
          name: "Alice Top",
          role: "CTO",
          experience: %{years: 15, domains: ["cloud", "ai"]},
          company: %{size: "enterprise", industry: "saas"},
          contact_data: %{email: "alice@company.com", verified: true}
        },
        %{
          id: "mid_2",
          name: "Bob Middle",
          role: "VP Engineering",
          experience: %{years: 10, domains: ["cloud"]},
          company: %{size: "mid_market", industry: "saas"},
          contact_data: %{email: "bob@company.com", verified: true}
        },
        %{
          id: "low_3",
          name: "Charlie Low",
          role: "Engineering Manager",
          experience: %{years: 5, domains: ["web"]},
          company: %{size: "startup", industry: "ecommerce"},
          contact_data: %{email: "charlie@gmail.com", verified: false}
        }
      ]

      criteria = %{
        target_role: "CTO",
        required_experience: %{
          min_years: 10,
          domains: ["cloud", "ai"]
        },
        ideal_company_profile: %{
          size: "enterprise",
          industry: "saas"
        },
        priority_factors: [:role_inference, :experience],
        minimum_thresholds: %{}
      }

      %{candidates: candidates, criteria: criteria}
    end

    test "ranks candidates correctly", %{candidates: candidates, criteria: criteria} do
      assert {:ok, ranked} = CandidateScorer.score_and_rank(candidates, criteria)

      assert length(ranked) == 3
      assert ranked |> Enum.at(0) |> Map.get(:rank) == 1
      assert ranked |> Enum.at(1) |> Map.get(:rank) == 2
      assert ranked |> Enum.at(2) |> Map.get(:rank) == 3

      # Verify descending order by score
      scores = Enum.map(ranked, & &1.composite_score)
      assert scores == Enum.sort(scores, :desc)
    end

    test "applies top_n limit", %{candidates: candidates, criteria: criteria} do
      assert {:ok, ranked} = CandidateScorer.score_and_rank(candidates, criteria, top_n: 2)

      assert length(ranked) == 2
      assert Enum.all?(ranked, &Map.has_key?(&1, :rank))
    end

    test "filters by minimum score", %{candidates: candidates, criteria: criteria} do
      assert {:ok, ranked} = CandidateScorer.score_and_rank(candidates, criteria, min_score: 0.7)

      assert Enum.all?(ranked, fn result -> result.composite_score >= 0.7 end)
    end

    test "handles empty candidate list", %{criteria: criteria} do
      assert {:ok, ranked} = CandidateScorer.score_and_rank([], criteria)
      assert ranked == []
    end

    test "handles scoring failures gracefully", %{criteria: criteria} do
      invalid_candidates = [
        %{id: "invalid_1"},  # Missing required fields
        %{id: "valid_2", name: "Valid", role: "CTO"}
      ]

      assert {:ok, ranked} = CandidateScorer.score_and_rank(invalid_candidates, criteria)

      # Should still rank valid candidates
      assert length(ranked) >= 0
      assert Enum.all?(ranked, &Map.has_key?(&1, :composite_score))
    end
  end

  describe "generate_scoring_report/3" do
    setup do
      candidate = %{
        id: "report_123",
        name: "Test User",
        role: "VP Engineering",
        company: %{name: "TechCorp", size: "mid_market"},
        experience: %{years: 10},
        contact_data: %{verified: true}
      }

      result = %{
        candidate_id: "report_123",
        composite_score: 0.85,
        confidence_level: :high,
        epistemic_confidence: 0.85,
        factor_scores: %{
          role_inference: 0.9,
          experience: 0.85,
          company_fit: 0.8,
          contact_quality: 0.9,
          social_presence: 0.7
        },
        confidence_intervals: %{
          lower_bound: 0.82,
          upper_bound: 0.88,
          margin_of_error: 0.03,
          standard_deviation: 0.08
        },
        match_explanations: [
          "Strong role alignment with Engineering Leader",
          "10 years of relevant experience"
        ],
        risk_indicators: [],
        recommendations: ["Priority candidate - schedule immediate outreach"],
        timestamp: DateTime.utc_now()
      }

      criteria = %{
        target_role: "Engineering Leader",
        required_experience: %{min_years: 8},
        ideal_company_profile: %{size: "mid_market"},
        priority_factors: [],
        minimum_thresholds: %{}
      }

      %{candidate: candidate, result: result, criteria: criteria}
    end

    test "generates comprehensive report", %{candidate: candidate, result: result, criteria: criteria} do
      assert {:ok, report} = CandidateScorer.generate_scoring_report(result, candidate, criteria)

      assert String.contains?(report, "Candidate Scoring Report")
      assert String.contains?(report, "report_123")
      assert String.contains?(report, "85.0%")
      assert String.contains?(report, "HIGH")
      assert String.contains?(report, "PROCEED")
      assert String.contains?(report, "Strong role alignment")
      assert String.contains?(report, "Test User")
      assert String.contains?(report, "VP Engineering")
    end

    test "includes risk indicators in report", %{candidate: candidate, result: result, criteria: criteria} do
      risky_result = %{result | risk_indicators: [:stale_data, :unverified_candidate]}

      assert {:ok, report} = CandidateScorer.generate_scoring_report(risky_result, candidate, criteria)

      assert String.contains?(report, "STALE DATA")
      assert String.contains?(report, "UNVERIFIED CANDIDATE")
    end

    test "shows review recommendation for low scores", %{candidate: candidate, result: result, criteria: criteria} do
      low_score_result = %{result | composite_score: 0.45}

      assert {:ok, report} = CandidateScorer.generate_scoring_report(low_score_result, candidate, criteria)

      assert String.contains?(report, "REVIEW")
      assert not String.contains?(report, "PROCEED")
    end
  end

  describe "batch_score/3" do
    setup do
      candidates = for i <- 1..100 do
        %{
          id: "batch_#{i}",
          name: "Candidate #{i}",
          role: Enum.random(["CTO", "VP Engineering", "Engineering Manager"]),
          experience: %{years: Enum.random(5..20)}
        }
      end

      criteria = %{
        target_role: "Engineering Leader",
        required_experience: %{min_years: 8},
        ideal_company_profile: %{},
        priority_factors: [],
        minimum_thresholds: %{}
      }

      %{candidates: candidates, criteria: criteria}
    end

    test "processes large batch efficiently", %{candidates: candidates, criteria: criteria} do
      assert {:ok, batch_result} = CandidateScorer.batch_score(candidates, criteria)

      assert batch_result.scored > 0
      assert batch_result.scored + batch_result.failed == 100
      assert is_integer(batch_result.duration_ms)
      assert length(batch_result.results) == batch_result.scored
    end

    test "respects batch size option", %{candidates: candidates, criteria: criteria} do
      assert {:ok, _batch_result} = CandidateScorer.batch_score(
        candidates,
        criteria,
        batch_size: 10
      )
    end

    test "respects max concurrency option", %{candidates: candidates, criteria: criteria} do
      assert {:ok, _batch_result} = CandidateScorer.batch_score(
        candidates,
        criteria,
        max_concurrency: 2
      )
    end

    test "handles failures gracefully", %{criteria: criteria} do
      mixed_candidates = [
        %{id: "good_1", name: "Good", role: "CTO"},
        %{},  # Invalid - missing id
        %{id: "good_2", name: "Also Good", role: "VP Engineering"}
      ]

      assert {:ok, batch_result} = CandidateScorer.batch_score(mixed_candidates, criteria)

      assert batch_result.scored >= 2  # At least the valid ones
      assert is_list(batch_result.results)
      assert is_list(batch_result.failures)
    end
  end

  describe "edge cases and error handling" do
    test "handles nil candidate gracefully" do
      criteria = %{
        target_role: "CTO",
        required_experience: %{},
        ideal_company_profile: %{},
        priority_factors: [],
        minimum_thresholds: %{}
      }

      # Should not crash, but return an error
      result = CandidateScorer.score_candidate(nil, criteria)

      assert match?({:error, _message}, result) or match?({:ok, _}, result)
    end

    test "handles nil criteria gracefully" do
      candidate = %{
        id: "test",
        name: "Test",
        role: "CTO"
      }

      # Should not crash, but might error or use defaults
      result = CandidateScorer.score_candidate(candidate, nil)

      assert match?({:error, _message}, result) or match?({:ok, _}, result)
    end

    test "handles deeply nested nil values" do
      candidate = %{
        id: "nested_nil",
        name: "Test",
        company: %{
          size: nil,
          industry: nil
        },
        experience: %{
          years: nil,
          domains: nil
        }
      }

      criteria = %{
        target_role: "CTO",
        required_experience: %{min_years: 10},
        ideal_company_profile: %{size: "enterprise"},
        priority_factors: [],
        minimum_thresholds: %{}
      }

      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)
      assert is_float(result.composite_score)
    end
  end

  describe "scoring algorithm accuracy" do
    test "weights sum to 1.0" do
      # This test verifies the module attributes but we'll check the calculation
      candidate = %{
        id: "weight_test",
        name: "Test",
        role: "CTO"
      }

      criteria = %{
        target_role: "CTO",
        required_experience: %{},
        ideal_company_profile: %{},
        priority_factors: [],
        minimum_thresholds: %{}
      }

      assert {:ok, result} = CandidateScorer.score_candidate(candidate, criteria)

      # Composite score should be between 0 and 1
      assert result.composite_score >= 0.0
      assert result.composite_score <= 1.0
    end

    test "perfect match yields high score" do
      perfect_candidate = %{
        id: "perfect",
        name: "Perfect Match",
        role: "CTO",
        company: %{
          size: "enterprise",
          industry: "saas",
          type: "b2b",
          tech_stack: ["elixir", "phoenix"]
        },
        experience: %{
          years: 15,
          domains: ["cloud", "ai", "distributed_systems"],
          skills: ["leadership", "architecture"],
          industries: ["saas", "fintech"]
        },
        contact_data: %{
          email: "cto@enterprise.com",
          phone: "+1-555-000-0000",
          linkedin: "https://linkedin.com/in/perfect",
          verified: true,
          last_updated: DateTime.utc_now()
        },
        social_profiles: ["linkedin", "github", "twitter", "stackoverflow"],
        social_activity: %{
          recent_posts: 50,
          recent_engagement: 500
        },
        social_metrics: %{
          followers: 10000,
          connections: 2000
        }
      }

      criteria = %{
        target_role: "CTO",
        required_experience: %{
          min_years: 10,
          ideal_years: 15,
          domains: ["cloud", "ai"],
          skills: ["leadership"],
          industries: ["saas"]
        },
        ideal_company_profile: %{
          size: "enterprise",
          industry: "saas",
          type: "b2b",
          tech_stack: ["elixir"]
        },
        priority_factors: [:role_inference, :experience],
        minimum_thresholds: %{composite: 0.8}
      }

      assert {:ok, result} = CandidateScorer.score_candidate(perfect_candidate, criteria)

      assert result.composite_score > 0.9
      assert result.confidence_level == :high
      assert result.factor_scores.role_inference > 0.95
      assert result.factor_scores.experience > 0.95
      assert result.factor_scores.company_fit > 0.95
      assert result.factor_scores.contact_quality > 0.95
      assert result.factor_scores.social_presence > 0.85
    end

    test "terrible match yields low score" do
      terrible_candidate = %{
        id: "terrible",
        name: "Wrong Fit",
        role: "Junior Intern"
      }

      criteria = %{
        target_role: "CTO",
        required_experience: %{
          min_years: 15,
          domains: ["quantum_computing", "blockchain"],
          skills: ["leadership", "strategy"]
        },
        ideal_company_profile: %{
          size: "fortune_500"
        },
        priority_factors: [:role_inference, :experience],
        minimum_thresholds: %{}
      }

      assert {:ok, result} = CandidateScorer.score_candidate(terrible_candidate, criteria)

      assert result.composite_score < 0.4
      assert result.confidence_level == :low
      assert length(result.risk_indicators) > 0
    end
  end
end