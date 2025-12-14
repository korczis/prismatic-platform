defmodule Prismatic.Intelligence.PatternExtractorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Intelligence.PatternExtractor
  alias Prismatic.SessionContext

  describe "extract_patterns/2" do
    test "extracts workflow patterns from historical sessions" do
      sessions = create_test_sessions(5, :email, :completed)

      {:ok, patterns} = PatternExtractor.extract_patterns(sessions)

      assert Map.has_key?(patterns, :workflow)
      assert Map.has_key?(patterns, :entity_network)
      assert Map.has_key?(patterns, :success_correlation)
      assert Map.has_key?(patterns, :timing)
      assert Map.has_key?(patterns, :source_effectiveness)
    end

    test "filters patterns by minimum confidence" do
      sessions = create_test_sessions(2, :email, :completed)

      {:ok, patterns} = PatternExtractor.extract_patterns(sessions, min_confidence: 0.9)

      # With only 2 sessions, some patterns may not meet high confidence threshold
      assert is_map(patterns)
    end

    test "filters patterns by minimum frequency" do
      sessions = create_test_sessions(10, :email, :completed)

      {:ok, patterns} =
        PatternExtractor.extract_patterns(sessions,
          min_frequency: 5,
          pattern_types: [:workflow]
        )

      workflow_patterns = Map.get(patterns, :workflow, [])

      # All patterns should have frequency >= 5
      Enum.each(workflow_patterns, fn pattern ->
        assert pattern.frequency >= 5
      end)
    end

    test "handles empty session list gracefully" do
      {:ok, patterns} = PatternExtractor.extract_patterns([])

      assert is_map(patterns)
      assert map_size(patterns) > 0
    end
  end

  describe "extract_investigation_workflow/2" do
    test "extracts workflow pattern from session" do
      session = create_test_session(:email, "test@example.com", :completed)

      {:ok, workflow} = PatternExtractor.extract_investigation_workflow(session)

      assert is_list(workflow.phases)
      assert is_map(workflow.phase_timing_ms)
      assert is_list(workflow.sources_used)
      assert workflow.investigation_type == :email
      assert workflow.success == true
    end

    test "includes phase timing when enabled" do
      session = create_test_session(:email, "test@example.com", :completed)

      {:ok, workflow} =
        PatternExtractor.extract_investigation_workflow(session, include_timing: true)

      assert is_map(workflow.phase_timing_ms)
    end

    test "excludes phase timing when disabled" do
      session = create_test_session(:email, "test@example.com", :completed)

      {:ok, workflow} =
        PatternExtractor.extract_investigation_workflow(session, include_timing: false)

      assert workflow.phase_timing_ms == %{}
    end

    test "extracts sources from artifacts" do
      session = create_test_session_with_artifacts(:email, "test@example.com", :completed)

      {:ok, workflow} =
        PatternExtractor.extract_investigation_workflow(session, include_sources: true)

      assert !Enum.empty?(workflow.sources_used)
    end
  end

  describe "build_entity_network/2" do
    test "builds entity network from sessions" do
      sessions = create_test_sessions(3, :email, :completed)

      {:ok, network} = PatternExtractor.build_entity_network(sessions)

      assert is_map(network.entities)
      assert is_list(network.relationships)
      assert is_list(network.communities)
      assert is_map(network.metadata)
    end

    test "discovers entity relationships" do
      sessions = create_related_test_sessions()

      {:ok, network} = PatternExtractor.build_entity_network(sessions)

      # Should have at least one relationship between co-occurring entities
      assert !Enum.empty?(network.relationships)
    end

    test "detects entity communities" do
      sessions = create_community_test_sessions()

      {:ok, network} = PatternExtractor.build_entity_network(sessions)

      # Should detect at least one community
      assert !Enum.empty?(network.communities)
    end

    test "filters relationships by threshold" do
      sessions = create_test_sessions(5, :email, :completed)

      {:ok, network} =
        PatternExtractor.build_entity_network(sessions, relationship_threshold: 0.8)

      # All relationships should meet threshold
      Enum.each(network.relationships, fn rel ->
        assert rel.confidence >= 0.8
      end)
    end
  end

  describe "extract_success_correlations/2" do
    test "identifies success factors" do
      successful = create_test_sessions(10, :email, :completed)
      failed = create_test_sessions(2, :email, :failed)

      {:ok, correlations} = PatternExtractor.extract_success_correlations(successful ++ failed)

      assert is_list(correlations.success_factors)
      assert is_list(correlations.failure_modes)
      assert is_map(correlations.success_rate_by_type)
      assert is_map(correlations.metadata)
    end

    test "calculates success rate by investigation type" do
      mixed_sessions =
        create_test_sessions(5, :email, :completed) ++
          create_test_sessions(5, :domain, :completed) ++
          create_test_sessions(2, :email, :failed)

      {:ok, correlations} = PatternExtractor.extract_success_correlations(mixed_sessions)

      assert Map.has_key?(correlations.success_rate_by_type, :email)
      assert Map.has_key?(correlations.success_rate_by_type, :domain)

      # Email should have lower success rate due to failures
      assert correlations.success_rate_by_type.email < 1.0
      # Domain should have 100% success rate
      assert correlations.success_rate_by_type.domain == 1.0
    end

    test "extracts failure modes from failed sessions" do
      failed = create_test_sessions_with_errors()

      {:ok, correlations} = PatternExtractor.extract_success_correlations(failed)

      assert !Enum.empty?(correlations.failure_modes)

      # Should categorize failure modes
      mode_types = Enum.map(correlations.failure_modes, fn mode -> mode.mode end)
      assert :timeout in mode_types or :validation_error in mode_types
    end
  end

  ## ============================================================================
  ## TEST HELPERS
  ## ============================================================================

  defp create_test_session(type, identifier, status) do
    {:ok, ctx} = SessionContext.create(type, identifier)

    updated_ctx = %{
      ctx
      | status: status,
        progress_percentage: if(status == :completed, do: 100, else: 50),
        duration_ms: :rand.uniform(10_000),
        detection_state: %{
          "artifacts" => [
            %{"source" => "haveibeenpwned", "type" => "breach", "data" => %{}},
            %{"source" => "whois", "type" => "domain", "data" => %{}}
          ],
          "signals" => []
        }
    }

    {:ok, saved} = SessionContext.save(updated_ctx)
    saved
  end

  defp create_test_sessions(count, type, status) do
    Enum.map(1..count, fn i ->
      create_test_session(type, "test#{i}@example.com", status)
    end)
  end

  defp create_test_session_with_artifacts(type, identifier, status) do
    session = create_test_session(type, identifier, status)

    %{
      session
      | detection_state: %{
          "artifacts" => [
            %{"source" => "haveibeenpwned", "type" => "breach"},
            %{"source" => "whois", "type" => "whois"},
            %{"source" => "virustotal", "type" => "threat"}
          ],
          "signals" => []
        }
    }
  end

  defp create_related_test_sessions do
    # Create sessions that share entities
    [
      create_test_session(:email, "john@example.com", :completed),
      create_test_session(:domain, "example.com", :completed),
      create_test_session(:email, "jane@example.com", :completed)
    ]
  end

  defp create_community_test_sessions do
    # Create sessions with overlapping entities that should form a community
    Enum.map(1..5, fn i ->
      create_test_session(:email, "user#{i}@community.com", :completed)
    end)
  end

  defp create_test_sessions_with_errors do
    [
      %{
        create_test_session(:email, "timeout@example.com", :failed)
        | error_message: "Request timeout after 30 seconds"
      },
      %{
        create_test_session(:email, "invalid@example.com", :failed)
        | error_message: "Validation error: invalid email format"
      },
      %{
        create_test_session(:email, "api@example.com", :failed)
        | error_message: "API error: rate limit exceeded"
      }
    ]
  end
end
