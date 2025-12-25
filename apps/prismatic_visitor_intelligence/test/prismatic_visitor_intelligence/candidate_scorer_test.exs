defmodule PrismaticVisitorIntelligence.CandidateScorerTest do
  @moduledoc """
  Comprehensive tests for the HAWKEYE Candidate Scorer module.

  Tests the scoring formula:
    match_score = role_match(50%) + seniority_score(30%) + current_role_bonus(20%)
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.CandidateScorer

  describe "score_candidate_batch/2" do
    test "scores candidates against primary role" do
      candidates = [
        %{title: "Chief Technology Officer", metadata: %{}},
        %{title: "Software Engineer", metadata: %{}},
        %{title: "VP of Engineering", metadata: %{}}
      ]

      role_inference = %{
        primary_role: %{role_key: "cto_vp_engineering", confidence: 0.9}
      }

      scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

      assert length(scored) == 3
      assert Enum.all?(scored, &Map.has_key?(&1, :match_score))

      # CTO should score highest
      [first | _] = scored
      assert first.title == "Chief Technology Officer"
    end

    test "handles empty candidate list" do
      scored = CandidateScorer.score_candidate_batch([], %{})
      assert scored == []
    end

    test "handles missing role inference" do
      candidates = [%{title: "Engineer", metadata: %{}}]
      scored = CandidateScorer.score_candidate_batch(candidates, %{})

      assert length(scored) == 1
      [first] = scored
      # Without role inference, score should be based on seniority and current role
      assert is_float(first.match_score)
    end
  end

  describe "role matching (50% weight)" do
    test "exact role match scores 1.0" do
      candidates = [%{title: "Chief Technology Officer", metadata: %{}}]
      role_inference = %{primary_role: %{role_key: "cto_vp_engineering"}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)

      # 1.0 * 0.5 (role) + seniority + current = high score
      assert scored.match_score >= 0.5
    end

    test "related role match scores 0.7" do
      candidates = [%{title: "Tech Lead", metadata: %{}}]
      role_inference = %{primary_role: %{role_key: "cto_vp_engineering"}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      assert scored.match_score >= 0.35  # 0.7 * 0.5 = 0.35
    end

    test "department match scores 0.5" do
      candidates = [%{title: "Engineering Coordinator", metadata: %{}}]
      role_inference = %{primary_role: %{role_key: "cto_vp_engineering"}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      assert scored.match_score >= 0.25  # 0.5 * 0.5 = 0.25
    end

    test "no match scores 0.0 for role component" do
      candidates = [%{title: "Sales Manager", metadata: %{}}]
      role_inference = %{primary_role: %{role_key: "cto_vp_engineering"}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      # Only seniority and current role contribute
      assert scored.match_score < 0.5
    end

    test "secondary roles are considered" do
      candidates = [%{title: "Marketing Manager", metadata: %{}}]
      role_inference = %{
        primary_role: %{role_key: "cto_vp_engineering"},
        secondary_roles: [%{role_key: "cmo_vp_marketing"}]
      }

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      # Should match secondary role
      assert scored.match_score >= 0.3
    end
  end

  describe "seniority scoring (30% weight)" do
    test "C-suite scores 1.0" do
      candidates = [%{title: "CEO", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      # 0.0 (no role) + 1.0 * 0.3 (c-suite) + 0.5 * 0.2 (current) = 0.4
      assert scored.match_score >= 0.4
    end

    test "VP/Director scores 0.8" do
      candidates = [%{title: "VP of Product", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      # 0.0 (no role) + 0.8 * 0.3 (vp) + bonus = ~0.34
      assert scored.match_score >= 0.3
    end

    test "Manager scores 0.6" do
      candidates = [%{title: "Engineering Manager", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      assert scored.match_score >= 0.2
    end

    test "Senior IC scores 0.4" do
      candidates = [%{title: "Senior Software Engineer", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      assert scored.match_score >= 0.15
    end

    test "Junior IC scores 0.3" do
      candidates = [%{title: "Junior Analyst", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      assert scored.match_score >= 0.1
    end

    test "metadata seniority is used when available" do
      candidates = [
        %{title: "Associate", metadata: %{"seniority" => "executive"}}
      ]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      # Should use executive seniority from metadata
      assert scored.match_score >= 0.3
    end
  end

  describe "current role bonus (20% weight)" do
    test "currently employed scores 1.0" do
      candidates = [
        %{title: "Engineer", metadata: %{"is_current_role" => true}}
      ]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      assert scored.match_score >= 0.2  # current role contributes 0.2
    end

    test "no end date assumes current (1.0)" do
      candidates = [%{title: "Engineer", metadata: %{}}]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      # No end date = current role bonus
      assert is_float(scored.match_score)
    end

    test "left within 6 months scores 0.5" do
      # 3 months ago
      end_date = DateTime.utc_now()
      |> DateTime.add(-90, :day)
      |> DateTime.to_iso8601()

      candidates = [
        %{title: "Engineer", metadata: %{"employment_end_date" => end_date}}
      ]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      assert scored.match_score >= 0.1  # reduced current role bonus
    end

    test "left over 12 months ago scores 0.0" do
      # 18 months ago
      end_date = DateTime.utc_now()
      |> DateTime.add(-540, :day)
      |> DateTime.to_iso8601()

      candidates = [
        %{title: "Engineer", metadata: %{"employment_end_date" => end_date}}
      ]
      [scored] = CandidateScorer.score_candidate_batch(candidates, %{})

      # Should have minimal current role bonus
      assert scored.match_score <= 0.3
    end
  end

  describe "role pattern matching" do
    @role_tests [
      # CEO/President
      {"ceo_president", "CEO", :exact},
      {"ceo_president", "President", :exact},
      {"ceo_president", "Founder CEO", :exact},
      {"ceo_president", "Executive Director", :related},

      # CTO/VP Engineering
      {"cto_vp_engineering", "CTO", :exact},
      {"cto_vp_engineering", "Chief Technology Officer", :exact},
      {"cto_vp_engineering", "VP Engineering", :exact},
      {"cto_vp_engineering", "Principal Engineer", :related},
      {"cto_vp_engineering", "Tech Lead", :related},

      # CFO/VP Finance
      {"cfo_vp_finance", "CFO", :exact},
      {"cfo_vp_finance", "Chief Financial Officer", :exact},
      {"cfo_vp_finance", "Controller", :related},

      # CMO/VP Marketing
      {"cmo_vp_marketing", "CMO", :exact},
      {"cmo_vp_marketing", "Chief Marketing Officer", :exact},
      {"cmo_vp_marketing", "Brand Manager", :related},

      # Product Manager
      {"product_manager", "Product Manager", :exact},
      {"product_manager", "Product Owner", :exact},
      {"product_manager", "Product Analyst", :related},

      # Engineering Manager
      {"engineering_manager", "Engineering Manager", :exact},
      {"engineering_manager", "Dev Manager", :exact},
      {"engineering_manager", "Staff Engineer", :related},

      # Software Engineer
      {"software_engineer", "Software Engineer", :exact},
      {"software_engineer", "Developer", :exact},
      {"software_engineer", "Full Stack Engineer", :related},

      # Sales
      {"sales_representative", "Sales Rep", :exact},
      {"sales_representative", "Account Executive", :exact},
      {"sales_representative", "BDR", :exact},

      # Procurement
      {"procurement_specialist", "Procurement Manager", :exact},
      {"procurement_specialist", "Purchasing Specialist", :exact},

      # IT/Security
      {"it_security_admin", "Security Engineer", :exact},
      {"it_security_admin", "IT Admin", :exact},
      {"it_security_admin", "System Admin", :exact}
    ]

    for {role_key, title, match_type} <- @role_tests do
      test "#{role_key} matches #{title} as #{match_type}" do
        candidates = [%{title: unquote(title), metadata: %{}}]
        role_inference = %{primary_role: %{role_key: unquote(role_key)}}

        [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)

        case unquote(match_type) do
          :exact -> assert scored.match_score >= 0.5
          :related -> assert scored.match_score >= 0.35
          :department -> assert scored.match_score >= 0.25
        end
      end
    end
  end

  describe "sorting and ranking" do
    test "candidates are sorted by score descending" do
      candidates = [
        %{title: "Junior Analyst", metadata: %{}},
        %{title: "CEO", metadata: %{}},
        %{title: "Manager", metadata: %{}}
      ]

      role_inference = %{primary_role: %{role_key: "ceo_president"}}
      scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

      # CEO should be first
      [first, second, third] = scored
      assert first.match_score >= second.match_score
      assert second.match_score >= third.match_score
    end
  end

  describe "score_session_candidates/2" do
    test "returns error when session not found" do
      result = CandidateScorer.score_session_candidates("nonexistent_session")
      assert {:error, :session_not_found} = result
    end
  end

  describe "enrich_with_scores/1" do
    test "returns error for database lookup" do
      result = CandidateScorer.enrich_with_scores("session_123")
      assert {:error, :session_not_found} = result
    end
  end

  describe "score_batch_sessions/1" do
    test "handles empty list" do
      {:ok, results} = CandidateScorer.score_batch_sessions([])
      assert results == %{}
    end

    test "returns errors for sessions not found" do
      {:ok, results} = CandidateScorer.score_batch_sessions(["sess1", "sess2"])

      # All sessions will error since database is stubbed
      assert Enum.all?(Map.values(results), fn
        {:error, :session_not_found} -> true
        _ -> false
      end)
    end
  end

  describe "edge cases" do
    test "handles nil title" do
      candidates = [%{title: nil, metadata: %{}}]
      scored = CandidateScorer.score_candidate_batch(candidates, %{})

      assert length(scored) == 1
      [first] = scored
      assert is_float(first.match_score)
    end

    test "handles empty title" do
      candidates = [%{title: "", metadata: %{}}]
      scored = CandidateScorer.score_candidate_batch(candidates, %{})

      assert length(scored) == 1
    end

    test "handles nil metadata" do
      candidates = [%{title: "Engineer", metadata: nil}]
      scored = CandidateScorer.score_candidate_batch(candidates, %{})

      assert length(scored) == 1
    end

    test "handles role_key as atom" do
      candidates = [%{title: "CTO", metadata: %{}}]
      role_inference = %{primary_role: %{role_key: :cto_vp_engineering}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      assert scored.match_score >= 0.5
    end

    test "handles role_key as string" do
      candidates = [%{title: "CTO", metadata: %{}}]
      role_inference = %{"primary_role" => %{"role_key" => "cto_vp_engineering"}}

      [scored] = CandidateScorer.score_candidate_batch(candidates, role_inference)
      assert scored.match_score >= 0.5
    end
  end

  describe "performance" do
    test "scores 100 candidates quickly" do
      candidates = for i <- 1..100 do
        %{title: "Engineer #{i}", metadata: %{}}
      end

      role_inference = %{primary_role: %{role_key: "software_engineer"}}

      start_time = System.monotonic_time(:millisecond)
      scored = CandidateScorer.score_candidate_batch(candidates, role_inference)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(scored) == 100
      # Should complete in under 100ms
      assert elapsed < 100, "Scoring 100 candidates took #{elapsed}ms"
    end
  end
end
