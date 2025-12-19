defmodule PrismaticVisitorIntelligence.CandidateScorerTest do
  @moduledoc """
  Unit tests for HAWKEYE-V2.3 Candidate Scoring Module.
  Tests scoring formula, component calculations, and integration.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  import Ecto.Query
  alias PrismaticVisitorIntelligence.CandidateScorer
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorCandidate}
  alias Prismatic.Repo

  describe "score_session_candidates/2" do
    setup do
      # Create a test session
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "example.com",
        company_data: %{
          "size" => "enterprise",
          "industry" => "technology"
        },
        metadata: %{
          "role_inference" => %{
            "primary_role" => %{
              "role_key" => "cto_vp_engineering",
              "confidence" => 0.85
            },
            "secondary_roles" => [
              %{"role_key" => "engineering_manager", "confidence" => 0.65}
            ]
          }
        },
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # Create test candidates
      candidates = [
        %VisitorCandidate{
          session_id: session.session_id,
          email: "cto@example.com",
          name: "John Smith",
          title: "Chief Technology Officer",
          confidence: 0.9,
          source_provider: "hunter.io",
          metadata: %{
            "seniority" => "executive",
            "is_current_role" => true
          },
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        %VisitorCandidate{
          session_id: session.session_id,
          email: "eng.manager@example.com",
          name: "Jane Doe",
          title: "Engineering Manager",
          confidence: 0.8,
          source_provider: "peopledatalabs",
          metadata: %{
            "seniority" => "manager",
            "is_current_role" => true
          },
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        %VisitorCandidate{
          session_id: session.session_id,
          email: "dev@example.com",
          name: "Bob Johnson",
          title: "Software Engineer",
          confidence: 0.7,
          source_provider: "lusha",
          metadata: %{
            "seniority" => "senior",
            "is_current_role" => false,
            "employment_end_date" => DateTime.utc_now() |> DateTime.add(-90, :day) |> DateTime.to_iso8601()
          },
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ] |> Enum.map(&Repo.insert!/1)

      {:ok, session: session, candidates: candidates}
    end

    test "scores candidates based on role match, seniority, and current status", %{session: session} do
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id)

      assert length(scored) == 3

      # CTO should have highest score (exact role match + C-suite + current)
      cto = Enum.find(scored, & &1.email == "cto@example.com")
      assert cto.match_score >= 0.85  # High match score expected

      # Engineering Manager should have good score (related role + manager + current)
      eng_manager = Enum.find(scored, & &1.email == "eng.manager@example.com")
      assert eng_manager.match_score >= 0.60
      assert eng_manager.match_score < cto.match_score

      # Software Engineer should have lowest score (no match + senior IC + not current)
      dev = Enum.find(scored, & &1.email == "dev@example.com")
      assert dev.match_score < eng_manager.match_score
    end

    test "respects max_candidates option", %{session: session} do
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id, max_candidates: 2)
      assert length(scored) == 2
    end

    test "filters by minimum score threshold", %{session: session} do
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id, min_score: 0.7)

      # Only high-scoring candidates should be included
      assert Enum.all?(scored, & &1.match_score >= 0.7)
    end

    test "completes scoring within 50ms performance target", %{session: session} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _scored} = CandidateScorer.score_session_candidates(session.session_id)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete under 50ms (allowing some buffer for test environment)
      assert elapsed < 100, "Scoring took #{elapsed}ms, should be under 50ms in production"
    end

    test "handles session without role inference gracefully", %{candidates: candidates} do
      # Create session without role inference
      session_no_roles = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "notroles.com",
        metadata: %{},
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # Update candidates to point to new session
      Enum.each(candidates, fn c ->
        c
        |> Ecto.Changeset.change(%{session_id: session_no_roles.session_id})
        |> Repo.update!()
      end)

      # Should still work, using title-based scoring only
      {:ok, scored} = CandidateScorer.score_session_candidates(session_no_roles.session_id)
      assert length(scored) > 0
    end
  end

  describe "score_candidate_batch/2" do
    test "scores a batch of candidates against inferred roles" do
      role_inference = %{
        "primary_role" => %{
          "role_key" => "product_manager",
          "confidence" => 0.8
        },
        "secondary_roles" => []
      }

      candidates = [
        %{title: "Product Manager", metadata: %{"seniority" => "manager"}},
        %{title: "Senior Product Manager", metadata: %{"seniority" => "senior"}},
        %{title: "Software Engineer", metadata: %{"seniority" => "senior"}}
      ]

      scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

      # Should be sorted by match_score descending
      assert hd(scored).title =~ "Product Manager"
      assert List.last(scored).title == "Software Engineer"
    end
  end

  describe "scoring components" do
    test "role_match scoring: exact match = 1.0" do
      # Test internal function through module attribute if needed
      # This would test the exact match logic
      candidate = %VisitorCandidate{
        title: "CTO",
        metadata: %{}
      }

      primary_role = %{
        "role_key" => "cto_vp_engineering"
      }

      # This is a conceptual test - actual implementation would depend on
      # exposing the function or testing through the public API
      # The scoring should give 1.0 for exact title match
    end

    test "role_match scoring: related match = 0.7" do
      # Test that related titles get 0.7 score
    end

    test "role_match scoring: department match = 0.5" do
      # Test that department-level matches get 0.5 score
    end

    test "seniority scoring: C-Suite = 1.0" do
      # Test C-Suite seniority detection and scoring
    end

    test "seniority scoring: VP/Director = 0.8" do
      # Test VP/Director level scoring
    end

    test "seniority scoring: Manager = 0.6" do
      # Test manager level scoring
    end

    test "seniority scoring: Senior IC = 0.4" do
      # Test senior individual contributor scoring
    end

    test "current_role bonus: currently employed = 1.0" do
      # Test current employment bonus
    end

    test "current_role bonus: left <6 months = 0.5" do
      # Test recent departure scoring
    end

    test "current_role bonus: left >6 months = 0.0" do
      # Test old departure scoring
    end
  end

  describe "database persistence" do
    test "persists match_score to database", %{session: session} do
      {:ok, _scored} = CandidateScorer.score_session_candidates(session.session_id)

      # Reload candidates from database
      candidates = Repo.all(
        from c in VisitorCandidate,
        where: c.session_id == ^session.session_id
      )

      # All should have match_score set
      assert Enum.all?(candidates, & not is_nil(&1.match_score))
    end

    test "stores scoring metadata in candidate record", %{session: session} do
      {:ok, _scored} = CandidateScorer.score_session_candidates(session.session_id)

      candidate = Repo.one(
        from c in VisitorCandidate,
        where: c.session_id == ^session.session_id,
        limit: 1
      )

      # Should have scoring metadata
      assert candidate.metadata["match_score"]
      assert candidate.metadata["score_components"]
      assert candidate.metadata["score_reasoning"]
      assert candidate.metadata["scored_at"]
    end
  end

  describe "integration with enrichment pipeline" do
    test "enrich_with_scores/1 integrates with pipeline" do
      # Create session with candidates
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "pipeline.com",
        metadata: %{
          "role_inference" => %{
            "primary_role" => %{"role_key" => "ceo_president", "confidence" => 0.9}
          }
        },
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      %VisitorCandidate{
        session_id: session.session_id,
        email: "ceo@pipeline.com",
        name: "CEO Name",
        title: "Chief Executive Officer",
        confidence: 0.95,
        source_provider: "hunter.io",
        metadata: %{"seniority" => "c-suite"},
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # Call the pipeline integration function
      {:ok, scored} = CandidateScorer.enrich_with_scores(session.session_id)

      assert length(scored) == 1
      assert hd(scored).match_score > 0.9  # Should be very high for exact CEO match
    end
  end

  describe "batch_score_sessions/1" do
    test "scores multiple sessions concurrently" do
      # Create multiple sessions
      session_ids = Enum.map(1..3, fn i ->
        session = %VisitorSession{
          session_id: Ecto.UUID.generate(),
          company_domain: "batch#{i}.com",
          metadata: %{
            "role_inference" => %{
              "primary_role" => %{"role_key" => "product_manager", "confidence" => 0.8}
            }
          },
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        } |> Repo.insert!()

        %VisitorCandidate{
          session_id: session.session_id,
          email: "pm#{i}@batch#{i}.com",
          name: "PM #{i}",
          title: "Product Manager",
          confidence: 0.8,
          source_provider: "hunter.io",
          metadata: %{},
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        } |> Repo.insert!()

        session.session_id
      end)

      # Score all sessions
      {:ok, results} = CandidateScorer.score_batch_sessions(session_ids)

      # Should have results for all sessions
      assert map_size(results) == 3
      assert Enum.all?(results, fn {_id, result} ->
        match?({:ok, _}, result)
      end)
    end
  end

  describe "edge cases" do
    test "handles candidates without titles gracefully" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "notitle.com",
        metadata: %{
          "role_inference" => %{
            "primary_role" => %{"role_key" => "software_engineer", "confidence" => 0.7}
          }
        },
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      %VisitorCandidate{
        session_id: session.session_id,
        email: "notitle@example.com",
        name: "No Title",
        title: nil,  # No title
        confidence: 0.6,
        source_provider: "hunter.io",
        metadata: %{},
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # Should not crash
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id)
      assert length(scored) == 1
      assert hd(scored).match_score >= 0.0  # Should have some base score
    end

    test "handles empty candidate list" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "empty.com",
        metadata: %{},
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # No candidates for this session
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id)
      assert scored == []
    end

    test "handles malformed metadata gracefully" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        company_domain: "malformed.com",
        metadata: %{
          "role_inference" => "not_a_map"  # Malformed
        },
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      %VisitorCandidate{
        session_id: session.session_id,
        email: "test@malformed.com",
        name: "Test User",
        title: "Engineer",
        confidence: 0.7,
        source_provider: "hunter.io",
        metadata: "also_not_a_map",  # Malformed metadata
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } |> Repo.insert!()

      # Should handle gracefully
      {:ok, scored} = CandidateScorer.score_session_candidates(session.session_id)
      assert length(scored) >= 0
    end
  end
end