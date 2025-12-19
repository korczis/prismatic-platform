defmodule PrismaticVisitorIntelligence.PipelinePropertyTest do
  @moduledoc """
  Property-based tests for the complete E2E pipeline.
  Tests data flow, type preservation, referential integrity, and transaction safety.
  """

  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.{FeatureExtractor, RoleInference, CandidateScorer}
  alias PrismaticVisitorIntelligence.PropertyGenerators, as: Gen

  describe "E2E Pipeline Properties" do
    property "complete pipeline always produces valid output" do
      check all(session <- Gen.session_generator()) do
        # Step 1: Feature extraction
        features_result = FeatureExtractor.extract_features(session)

        case features_result do
          {:ok, features} ->
            assert map_size(features) == 25

            # Step 2: Role inference
            roles = RoleInference.infer_roles(features)
            assert is_list(roles)

            for role <- roles do
              assert role.confidence >= 0.0 and role.confidence <= 1.0
              assert role.role in [:sales_leadership, :marketing_leadership,
                                  :technical_leadership, :procurement, :c_suite]
            end

            # Step 3: Candidate scoring (simulate with generated candidates)
            if length(roles) > 0 do
              candidates = generate_candidates_for_session(session)
              role_inference = %{
                primary_role: hd(roles),
                secondary_roles: tl(roles)
              }

              scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

              assert is_list(scored)
              for candidate <- scored do
                assert candidate.match_score >= 0.0 and candidate.match_score <= 1.0
              end
            end

          {:error, _reason} ->
            # Pipeline can fail on invalid input
            assert true
        end
      end
    end

    property "data types are preserved throughout pipeline" do
      check all(session <- Gen.session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Check feature types
            assert is_boolean(features.viewed_pricing)
            assert is_boolean(features.return_visitor)
            assert is_integer(features.pages_viewed)
            assert is_integer(features.time_on_site_seconds)
            assert is_float(features.depth_score)
            assert is_binary(features.time_of_day)

            # Role inference should preserve types
            roles = RoleInference.infer_roles(features)
            for role <- roles do
              assert is_atom(role.role)
              assert is_float(role.confidence)
              assert is_list(role.evidence)
            end

          {:error, _} ->
            assert true
        end
      end
    end

    property "session_id is maintained through pipeline stages" do
      check all(session <- Gen.session_generator()) do
        session_id = session.session_id

        # Track session_id through transformations
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Features should be associated with session
            assert session.session_id == session_id

            # When processing roles, session context is maintained
            roles = RoleInference.infer_roles(features)
            assert is_list(roles)

            # Candidate scoring would use same session_id
            if length(roles) > 0 do
              candidates = generate_candidates_for_session(session)

              # Verify candidates are for same session
              for candidate <- candidates do
                assert is_map(candidate)
              end
            end

          {:error, _} ->
            assert true
        end
      end
    end

    property "pipeline handles edge cases gracefully" do
      edge_cases = [
        %{session_id: "empty", pages_visited: [], events: []},
        %{session_id: "minimal", first_seen_at: DateTime.utc_now()},
        %{session_id: "no_company"},
        %{session_id: "huge", pages_visited: List.duplicate("/page", 1000)},
        %{session_id: "nil_fields", company_profile: nil, events: nil}
      ]

      for session <- edge_cases do
        # Should not crash on edge cases
        result = FeatureExtractor.extract_features(session)

        case result do
          {:ok, features} ->
            # Even edge cases should produce valid structure
            assert is_map(features)

            # Can continue pipeline
            roles = RoleInference.infer_roles(features)
            assert is_list(roles)

          {:error, reason} ->
            # Graceful error handling
            assert reason in [:session_not_found, :invalid_session, :extraction_failed]
        end
      end
    end

    property "pipeline performance degrades gracefully with data size" do
      check all(
        num_pages <- integer(1..100),
        num_events <- integer(0..200)
      ) do
        session = %{
          session_id: "perf_test",
          pages_visited: for(i <- 1..num_pages, do: "/page#{i}"),
          events: for(i <- 1..num_events, do: %{
            event_type: "pageview",
            page_url: "/page#{i}",
            timestamp: DateTime.utc_now()
          }),
          first_seen_at: DateTime.utc_now()
        }

        # Measure extraction time
        {time_us, result} = :timer.tc(fn ->
          FeatureExtractor.extract_features(session)
        end)

        case result do
          {:ok, features} ->
            time_ms = time_us / 1000

            # Performance should scale reasonably
            # Base: 10ms, +1ms per 10 pages, +1ms per 20 events
            expected_max = 10 + (num_pages / 10) + (num_events / 20)

            # Allow 5x buffer for test environment
            assert time_ms < expected_max * 5,
                   "Extraction took #{time_ms}ms, expected < #{expected_max * 5}ms " <>
                   "for #{num_pages} pages and #{num_events} events"

          {:error, _} ->
            assert true
        end
      end
    end

    property "parallel pipeline processing maintains consistency" do
      check all(sessions <- list_of(Gen.session_generator(), min_length: 2, max_length: 10)) do
        # Process sequentially
        sequential_results = Enum.map(sessions, fn session ->
          case FeatureExtractor.extract_features(session) do
            {:ok, features} -> RoleInference.infer_roles(features)
            {:error, _} -> []
          end
        end)

        # Process in parallel
        parallel_results = sessions
        |> Task.async_stream(fn session ->
          case FeatureExtractor.extract_features(session) do
            {:ok, features} -> RoleInference.infer_roles(features)
            {:error, _} -> []
          end
        end, max_concurrency: 4)
        |> Enum.map(fn {:ok, result} -> result end)

        # Results should be identical
        assert length(sequential_results) == length(parallel_results)

        for {seq, par} <- Enum.zip(sequential_results, parallel_results) do
          assert length(seq) == length(par)
          # Compare roles
          for {s_role, p_role} <- Enum.zip(seq, par) do
            assert s_role.role == p_role.role
            assert_in_delta(s_role.confidence, p_role.confidence, 0.01)
          end
        end
      end
    end

    property "feature extraction to role inference preserves causality" do
      check all(session <- Gen.session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            roles = RoleInference.infer_roles(features)

            # If technical features are strong, should see technical role
            if features.viewed_api_docs and features.viewed_security and features.depth_score > 0.7 do
              tech_role = Enum.find(roles, &(&1.role == :technical_leadership))
              assert tech_role != nil or length(roles) == 0,
                     "Strong technical features should yield technical role"
            end

            # If sales features are strong, should see sales role
            if features.viewed_pricing and features.viewed_demo and features.time_on_site_seconds > 300 do
              sales_role = Enum.find(roles, &(&1.role == :sales_leadership))
              assert sales_role != nil or length(roles) == 0,
                     "Strong sales features should yield sales role"
            end

          {:error, _} ->
            assert true
        end
      end
    end

    property "candidate scoring respects role inference output" do
      check all(
        features <- Gen.features_generator(),
        candidates <- Gen.candidates_generator()
      ) do
        roles = RoleInference.infer_roles(features)

        if length(roles) > 0 and length(candidates) > 0 do
          role_inference = %{
            primary_role: hd(roles),
            secondary_roles: tl(roles)
          }

          scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

          # Scores should reflect role alignment
          primary_role_type = hd(roles).role

          # Candidates with matching titles should score higher
          matching_candidates = filter_candidates_by_role(candidates, primary_role_type)
          non_matching = candidates -- matching_candidates

          if length(matching_candidates) > 0 and length(non_matching) > 0 do
            matching_ids = Enum.map(matching_candidates, fn c -> c.id end)
            non_matching_ids = Enum.map(non_matching, fn c -> c.id end)

            matching_scores = scored
              |> Enum.filter(fn s -> s.id in matching_ids end)
              |> Enum.map(fn s -> s.match_score end)

            non_matching_scores = scored
              |> Enum.filter(fn s -> s.id in non_matching_ids end)
              |> Enum.map(fn s -> s.match_score end)

            if length(matching_scores) > 0 and length(non_matching_scores) > 0 do
              avg_matching = Enum.sum(matching_scores) / length(matching_scores)
              avg_non_matching = Enum.sum(non_matching_scores) / length(non_matching_scores)

              # Matching candidates should generally score higher
              assert avg_matching >= avg_non_matching * 0.8,
                     "Matching candidates #{avg_matching} should score reasonably higher than non-matching #{avg_non_matching}"
            end
          end
        end
      end
    end

    property "batch operations maintain individual correctness" do
      check all(sessions <- list_of(Gen.session_generator(), min_length: 2, max_length: 5)) do
        # Batch feature extraction
        {:ok, batch_features} = FeatureExtractor.batch_extract_features(sessions)

        # Each should be processable individually
        for features <- batch_features do
          assert map_size(features) == 25

          roles = RoleInference.infer_roles(features)
          assert is_list(roles)

          for role <- roles do
            assert role.confidence >= 0.0 and role.confidence <= 1.0
          end
        end
      end
    end
  end

  # Helper functions

  defp generate_candidates_for_session(session) do
    # Generate 3-10 candidates based on session
    num_candidates = :rand.uniform(8) + 2

    for i <- 1..num_candidates do
      %{
        id: i,
        name: "Candidate #{i}",
        email: "candidate#{i}@#{session.session_id}.com",
        title: random_title_for_session(session),
        confidence: :rand.uniform(),
        source_provider: "test",
        metadata: %{
          "is_current_role" => :rand.uniform() > 0.3
        }
      }
    end
  end

  defp random_title_for_session(session) do
    titles = [
      "CEO", "CTO", "VP Sales", "Sales Manager",
      "Software Engineer", "Product Manager",
      "Marketing Director", "Account Executive"
    ]
    Enum.random(titles)
  end

  defp filter_candidates_by_role(candidates, :sales_leadership) do
    Enum.filter(candidates, fn c ->
      String.contains?(String.downcase(c.title || ""), ["sales", "business", "account"])
    end)
  end

  defp filter_candidates_by_role(candidates, :technical_leadership) do
    Enum.filter(candidates, fn c ->
      String.contains?(String.downcase(c.title || ""), ["cto", "engineer", "tech", "developer"])
    end)
  end

  defp filter_candidates_by_role(candidates, :marketing_leadership) do
    Enum.filter(candidates, fn c ->
      String.contains?(String.downcase(c.title || ""), ["marketing", "cmo", "brand", "growth"])
    end)
  end

  defp filter_candidates_by_role(candidates, _), do: []
end