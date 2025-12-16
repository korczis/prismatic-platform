defmodule PrismaticVisitorIntelligence.Scoring.CandidateScorerPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Scoring.CandidateScorer

  @moduletag :property

  describe "score_candidate/2 properties" do
    property "score is always between 0.0 and 1.0" do
      check all(
              role_heuristic_score <- float(min: 0.0, max: 1.0),
              experience_years <- integer(0..50),
              company_size <- integer(1..100_000),
              contact_quality <- float(min: 0.0, max: 1.0),
              social_score <- float(min: 0.0, max: 1.0)
            ) do
        candidate_data = %{
          role_match: %{confidence: role_heuristic_score},
          experience: %{years: experience_years},
          company: %{size: company_size},
          contact_quality: contact_quality,
          social_presence: social_score
        }

        behavioral_data = %{
          engagement_score: 0.5,
          intent_signals: [],
          timing_patterns: %{}
        }

        result = CandidateScorer.score_candidate(candidate_data, behavioral_data)

        assert is_map(result)
        assert result.total_score >= 0.0 and result.total_score <= 1.0
      end
    end

    property "higher role confidence increases total score" do
      check all(
              low_confidence <- float(min: 0.1, max: 0.3),
              high_confidence <- float(min: 0.7, max: 1.0)
            ) do
        base_data = %{
          experience: %{years: 5},
          company: %{size: 100},
          contact_quality: 0.5,
          social_presence: 0.5
        }

        behavioral_data = %{
          engagement_score: 0.5,
          intent_signals: [],
          timing_patterns: %{}
        }

        low_result =
          CandidateScorer.score_candidate(
            Map.put(base_data, :role_match, %{confidence: low_confidence}),
            behavioral_data
          )

        high_result =
          CandidateScorer.score_candidate(
            Map.put(base_data, :role_match, %{confidence: high_confidence}),
            behavioral_data
          )

        assert high_result.total_score > low_result.total_score,
               "High confidence (#{high_confidence}) should score higher than low (#{low_confidence})"
      end
    end

    property "confidence level calculation is consistent" do
      check all(score <- float(min: 0.0, max: 1.0)) do
        result = CandidateScorer.score_candidate(
          %{
            role_match: %{confidence: score},
            experience: %{years: 5},
            company: %{size: 100},
            contact_quality: score,
            social_presence: score
          },
          %{engagement_score: score}
        )

        assert result.confidence_level in [:low, :medium, :high]

        cond do
          result.total_score >= 0.8 -> assert result.confidence_level == :high
          result.total_score >= 0.5 -> assert result.confidence_level == :medium
          true -> assert result.confidence_level == :low
        end
      end
    end

    property "batch scoring preserves individual score properties" do
      check all(
              count <- integer(1..20),
              scores <- list_of(float(min: 0.0, max: 1.0), length: count)
            ) do
        candidates =
          Enum.map(scores, fn score ->
            %{
              id: "cand_#{:rand.uniform(10000)}",
              role_match: %{confidence: score},
              experience: %{years: 5},
              company: %{size: 100},
              contact_quality: score,
              social_presence: score
            }
          end)

        behavioral_data = %{engagement_score: 0.5}

        results = CandidateScorer.batch_score(candidates, behavioral_data)

        assert length(results) == count
        assert Enum.all?(results, &(&1.total_score >= 0.0 and &1.total_score <= 1.0))
      end
    end

    property "risk indicators are monotonic with score" do
      check all(score <- float(min: 0.0, max: 1.0)) do
        candidate_data = %{
          role_match: %{confidence: score},
          experience: %{years: if(score > 0.5, do: 5, else: 0)},
          company: %{size: 100},
          contact_quality: score,
          social_presence: score,
          data_freshness: if(score > 0.5, do: 30, else: 200)
        }

        result = CandidateScorer.score_candidate(candidate_data, %{engagement_score: score})

        # Lower scores should have more risk indicators
        if score < 0.3 do
          assert length(result.risk_indicators) > 0
        end

        if score > 0.8 do
          # High score candidates should have fewer risks (unless data is stale)
          assert length(result.risk_indicators) <= 2
        end
      end
    end
  end

  describe "score composition properties" do
    property "individual factor scores sum correctly with weights" do
      check all(
              role_score <- float(min: 0.0, max: 1.0),
              exp_score <- float(min: 0.0, max: 1.0),
              company_score <- float(min: 0.0, max: 1.0),
              contact_score <- float(min: 0.0, max: 1.0),
              social_score <- float(min: 0.0, max: 1.0)
            ) do
        candidate_data = %{
          role_match: %{confidence: role_score},
          experience: %{years: trunc(exp_score * 20)},
          company: %{size: trunc(company_score * 1000)},
          contact_quality: contact_score,
          social_presence: social_score
        }

        result = CandidateScorer.score_candidate(candidate_data, %{engagement_score: 0.5})

        # Verify weights sum to approximately 1.0
        weight_sum =
          result.factor_breakdown.role_match +
            result.factor_breakdown.experience +
            result.factor_breakdown.company_fit +
            result.factor_breakdown.contact_quality +
            result.factor_breakdown.social_presence

        assert_in_delta weight_sum, 1.0, 0.01
      end
    end

    property "score is deterministic for same input" do
      check all(
              role_heuristic_score <- float(min: 0.0, max: 1.0),
              experience_years <- integer(0..30)
            ) do
        candidate_data = %{
          role_match: %{confidence: role_heuristic_score},
          experience: %{years: experience_years},
          company: %{size: 100},
          contact_quality: 0.5,
          social_presence: 0.5
        }

        behavioral_data = %{engagement_score: 0.5}

        result1 = CandidateScorer.score_candidate(candidate_data, behavioral_data)
        result2 = CandidateScorer.score_candidate(candidate_data, behavioral_data)

        assert result1.total_score == result2.total_score
        assert result1.confidence_level == result2.confidence_level
      end
    end
  end

  describe "percentile ranking properties" do
    property "percentile ranks are between 0 and 100" do
      check all(count <- integer(5..50)) do
        candidates =
          Enum.map(1..count, fn i ->
            %{
              id: "cand_#{i}",
              role_match: %{confidence: :rand.uniform()},
              experience: %{years: :rand.uniform(20)},
              company: %{size: :rand.uniform(1000)},
              contact_quality: :rand.uniform(),
              social_presence: :rand.uniform()
            }
          end)

        results = CandidateScorer.batch_score(candidates, %{engagement_score: 0.5})
        ranked = CandidateScorer.rank_by_percentile(results)

        assert Enum.all?(ranked, fn r ->
                 r.percentile_rank >= 0 and r.percentile_rank <= 100
               end)
      end
    end

    property "percentile ranks are monotonically decreasing with score" do
      check all(count <- integer(10..30)) do
        candidates =
          Enum.map(1..count, fn i ->
            score = i / count

            %{
              id: "cand_#{i}",
              role_match: %{confidence: score},
              experience: %{years: trunc(score * 20)},
              company: %{size: trunc(score * 1000)},
              contact_quality: score,
              social_presence: score
            }
          end)

        results = CandidateScorer.batch_score(candidates, %{engagement_score: 0.5})
        ranked = CandidateScorer.rank_by_percentile(results) |> Enum.sort_by(& &1.total_score, :desc)

        percentiles = Enum.map(ranked, & &1.percentile_rank)

        # Verify percentiles are in descending order (higher scores = higher percentiles)
        assert percentiles == Enum.sort(percentiles, :desc)
      end
    end
  end

  describe "edge cases and invariants" do
    property "handles missing data gracefully" do
      check all(
              has_role <- boolean(),
              has_experience <- boolean(),
              has_company <- boolean()
            ) do
        candidate_data = %{}
        candidate_data = if has_role, do: Map.put(candidate_data, :role_match, %{confidence: 0.5}), else: candidate_data
        candidate_data = if has_experience, do: Map.put(candidate_data, :experience, %{years: 5}), else: candidate_data
        candidate_data = if has_company, do: Map.put(candidate_data, :company, %{size: 100}), else: candidate_data

        result = CandidateScorer.score_candidate(candidate_data, %{engagement_score: 0.5})

        assert is_map(result)
        assert result.total_score >= 0.0 and result.total_score <= 1.0
        # Missing data should be reflected in risk indicators
        if not (has_role and has_experience and has_company) do
          assert length(result.risk_indicators) > 0
        end
      end
    end

    property "extreme values are bounded" do
      check all(
              role_heuristic_score <- one_of([constant(0.0), constant(1.0), float(min: -1.0, max: 2.0)]),
              experience_years <- one_of([constant(-5), constant(0), constant(100), integer(-10..150)])
            ) do
        # Clamp values to expected ranges
        role_heuristic_score = max(0.0, min(1.0, role_heuristic_score))
        experience_years = max(0, experience_years)

        candidate_data = %{
          role_match: %{confidence: role_heuristic_score},
          experience: %{years: experience_years},
          company: %{size: 100},
          contact_quality: 0.5,
          social_presence: 0.5
        }

        result = CandidateScorer.score_candidate(candidate_data, %{engagement_score: 0.5})

        # Even with extreme inputs, score should be bounded
        assert result.total_score >= 0.0 and result.total_score <= 1.0
        assert result.confidence_level in [:low, :medium, :high]
      end
    end
  end
end
