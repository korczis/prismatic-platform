defmodule PrismaticVisitorIntelligence.CandidateScorerPropertyTest do
  @moduledoc """
  Property-based tests for the CandidateScorer module.
  Tests score bounds, composition, ordering, count bounds, and determinism.
  """

  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.CandidateScorer
  alias PrismaticVisitorIntelligence.PropertyGenerators, as: Gen

  describe "Candidate Scoring Properties" do
    property "all match scores are between 0.0 and 1.0" do
      check all(
        candidates <- Gen.candidates_generator(),
        primary_role <- Gen.role_generator(),
        secondary_roles <- list_of(Gen.role_generator(), max_length: 3)
      ) do
        role_inference = %{
          primary_role: primary_role,
          secondary_roles: secondary_roles
        }

        scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

        for candidate <- scored do
          assert candidate.match_score >= 0.0,
                 "Score #{candidate.match_score} is less than 0.0"
          assert candidate.match_score <= 1.0,
                 "Score #{candidate.match_score} is greater than 1.0"
        end
      end
    end

    property "score composition equals 100% (role 50% + seniority 30% + current 20%)" do
      check all(candidate <- Gen.candidate_generator()) do
        primary_role = %{role: :sales_leadership, role_key: "sales_leadership", confidence: 0.8}
        secondary_roles = []

        # Use module's private functions via a test helper
        role_match = calculate_role_match_score(candidate, primary_role, secondary_roles)
        seniority_score = calculate_seniority_score(candidate)
        current_bonus = calculate_current_role_bonus(candidate)

        # Calculate expected composite score
        expected_score = (role_match * 0.5) + (seniority_score * 0.3) + (current_bonus * 0.2)
        expected_score = Float.round(expected_score, 2)

        # Score using actual function
        scored = CandidateScorer.score_candidate_batch([candidate], %{
          primary_role: primary_role,
          secondary_roles: secondary_roles
        })

        actual_score = hd(scored).match_score

        # Allow small floating point difference
        assert_in_delta(actual_score, expected_score, 0.01,
                       "Score composition mismatch: #{actual_score} != #{expected_score}")
      end
    end

    property "candidates are always sorted by score descending" do
      check all(
        candidates <- Gen.candidates_generator(),
        role <- Gen.role_generator()
      ) do
        role_inference = %{primary_role: role, secondary_roles: []}
        scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

        if length(scored) > 1 do
          scores = Enum.map(scored, & &1.match_score)
          assert scores == Enum.sort(scores, :desc),
                 "Scores not sorted: #{inspect(scores)}"
        end
      end
    end

    property "batch scoring maintains determinism" do
      check all(
        candidates <- Gen.candidates_generator(),
        role <- Gen.role_generator()
      ) do
        role_inference = %{primary_role: role, secondary_roles: []}

        scored1 = CandidateScorer.score_candidate_batch(candidates, role_inference)
        scored2 = CandidateScorer.score_candidate_batch(candidates, role_inference)

        # Should get identical results
        assert length(scored1) == length(scored2)

        for {c1, c2} <- Enum.zip(scored1, scored2) do
          assert c1.match_score == c2.match_score
          assert c1.email == c2.email
        end
      end
    end

    property "exact title matches score higher than related matches" do
      check all(base_candidate <- Gen.candidate_generator()) do
        exact_candidate = Map.put(base_candidate, :title, "VP Sales")
        related_candidate = Map.put(base_candidate, :title, "Sales Manager")
        unrelated_candidate = Map.put(base_candidate, :title, "Software Engineer")

        candidates = [exact_candidate, related_candidate, unrelated_candidate]
        role_inference = %{
          primary_role: %{role: :sales_leadership, role_key: "sales_leadership"},
          secondary_roles: []
        }

        scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

        exact_score = Enum.find(scored, &(&1.title == "VP Sales")).match_score
        related_score = Enum.find(scored, &(&1.title == "Sales Manager")).match_score
        unrelated_score = Enum.find(scored, &(&1.title == "Software Engineer")).match_score

        assert exact_score > related_score,
               "Exact match #{exact_score} should be > related #{related_score}"
        assert related_score >= unrelated_score,
               "Related #{related_score} should be >= unrelated #{unrelated_score}"
      end
    end

    property "seniority levels score correctly" do
      check all(base_candidate <- Gen.candidate_generator()) do
        c_suite = Map.put(base_candidate, :title, "CEO")
        director = Map.put(base_candidate, :title, "Director of Sales")
        manager = Map.put(base_candidate, :title, "Sales Manager")
        junior = Map.put(base_candidate, :title, "Junior Sales Rep")

        candidates = [c_suite, director, manager, junior]
        role_inference = %{
          primary_role: %{role: :sales_leadership, role_key: "ceo_president"},
          secondary_roles: []
        }

        scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

        ceo_score = Enum.find(scored, &(&1.title == "CEO")).match_score
        director_score = Enum.find(scored, &(&1.title == "Director of Sales")).match_score
        manager_score = Enum.find(scored, &(&1.title == "Sales Manager")).match_score
        junior_score = Enum.find(scored, &(&1.title == "Junior Sales Rep")).match_score

        # C-suite should generally score highest
        assert ceo_score >= director_score,
               "CEO #{ceo_score} should be >= Director #{director_score}"
        assert director_score >= manager_score,
               "Director #{director_score} should be >= Manager #{manager_score}"
        assert manager_score >= junior_score,
               "Manager #{manager_score} should be >= Junior #{junior_score}"
      end
    end

    property "current employees score higher than former employees" do
      check all(base_candidate <- Gen.candidate_generator()) do
        current = Map.put(base_candidate, :metadata, %{"is_current_role" => true})
        recent_left = Map.put(base_candidate, :metadata, %{
          "is_current_role" => false,
          "employment_end_date" => DateTime.utc_now() |> DateTime.add(-90, :day) |> DateTime.to_iso8601()
        })
        old_left = Map.put(base_candidate, :metadata, %{
          "is_current_role" => false,
          "employment_end_date" => DateTime.utc_now() |> DateTime.add(-400, :day) |> DateTime.to_iso8601()
        })

        candidates = [current, recent_left, old_left]
        role_inference = %{
          primary_role: %{role: :sales_leadership, role_key: "sales_leadership"},
          secondary_roles: []
        }

        scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

        # Get scores based on metadata
        current_score = Enum.find(scored, &(&1.metadata["is_current_role"] == true)).match_score
        recent_score = Enum.find(scored, fn c ->
          c.metadata["is_current_role"] == false and c != old_left
        end).match_score

        # Current should score higher than recently left
        assert current_score >= recent_score,
               "Current employee #{current_score} should score >= recently left #{recent_score}"
      end
    end

    property "empty candidate list returns empty results" do
      check all(role <- Gen.role_generator()) do
        role_inference = %{primary_role: role, secondary_roles: []}
        scored = CandidateScorer.score_candidate_batch([], role_inference)

        assert scored == []
      end
    end

    property "nil role inference doesn't crash" do
      check all(candidates <- Gen.candidates_generator()) do
        # Test with various nil/empty role inferences
        test_cases = [
          %{primary_role: nil, secondary_roles: []},
          %{primary_role: nil, secondary_roles: nil},
          %{},
          nil
        ]

        for role_inference <- test_cases do
          # Should handle gracefully without crashing
          scored = CandidateScorer.score_candidate_batch(candidates, role_inference)
          assert is_list(scored)

          for candidate <- scored do
            assert Map.has_key?(candidate, :match_score)
            assert candidate.match_score >= 0.0 and candidate.match_score <= 1.0
          end
        end
      end
    end

    property "score calculation handles special characters in titles" do
      check all(
        base_candidate <- Gen.candidate_generator(),
        special_title <- member_of([
          "VP, Sales & Marketing",
          "CTO/Co-founder",
          "Director - Engineering",
          "Sales Rep (Enterprise)",
          "Sr. Software Engineer",
          "Lead Dev @ Tech"
        ])
      ) do
        candidate = Map.put(base_candidate, :title, special_title)
        role_inference = %{
          primary_role: %{role: :technical_leadership, role_key: "cto_vp_engineering"},
          secondary_roles: []
        }

        # Should not crash on special characters
        scored = CandidateScorer.score_candidate_batch([candidate], role_inference)

        assert length(scored) == 1
        assert hd(scored).match_score >= 0.0 and hd(scored).match_score <= 1.0
      end
    end
  end

  # Test helper functions to simulate private function behavior
  defp calculate_role_match_score(candidate, primary_role, secondary_roles) do
    title = String.downcase(candidate.title || "")

    # Simplified role matching logic
    cond do
      String.contains?(title, ["ceo", "cto", "cfo", "chief"]) and
        primary_role.role in [:c_suite, :technical_leadership] -> 1.0
      String.contains?(title, ["vp", "director"]) and
        primary_role.role == :sales_leadership -> 0.8
      String.contains?(title, ["manager"]) -> 0.6
      String.contains?(title, ["sales", "account"]) and
        primary_role.role == :sales_leadership -> 0.7
      String.contains?(title, ["engineer", "developer"]) and
        primary_role.role == :technical_leadership -> 0.7
      true -> 0.3
    end
  end

  defp calculate_seniority_score(candidate) do
    title = String.downcase(candidate.title || "")

    cond do
      String.contains?(title, ["ceo", "cto", "cfo", "chief", "president"]) -> 1.0
      String.contains?(title, ["vp", "vice president", "director"]) -> 0.8
      String.contains?(title, ["manager", "lead", "supervisor"]) -> 0.6
      String.contains?(title, ["senior", "sr", "staff", "principal"]) -> 0.4
      String.contains?(title, ["junior", "jr", "associate", "intern"]) -> 0.3
      true -> 0.3
    end
  end

  defp calculate_current_role_bonus(candidate) do
    metadata = candidate.metadata || %{}

    cond do
      metadata["is_current_role"] == true -> 1.0
      metadata["employment_end_date"] != nil ->
        # Parse date and calculate months since left
        case DateTime.from_iso8601(metadata["employment_end_date"]) do
          {:ok, end_date, _} ->
            months = div(DateTime.diff(DateTime.utc_now(), end_date, :day), 30)
            cond do
              months <= 6 -> 0.5
              months <= 12 -> 0.3
              true -> 0.0
            end
          _ -> 0.5
        end
      true -> 0.5
    end
  end
end