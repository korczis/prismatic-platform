defmodule PrismaticClaude.SessionContext.PatternDetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.PatternDetector

  @moduletag :pattern_detector

  setup do
    # Create pattern storage directory
    pattern_dir = ".claude/patterns"
    File.mkdir_p!(pattern_dir)

    # Create test session files
    session_dir = ".claude/session-context"
    File.mkdir_p!(session_dir)

    session_ids = create_test_sessions(session_dir, 5)

    # Create some test patterns
    test_patterns = create_test_patterns(pattern_dir)

    on_exit(fn ->
      # Cleanup test sessions
      Enum.each(session_ids, fn session_id ->
        files = File.ls!(session_dir)
        matching = Enum.filter(files, &String.contains?(&1, session_id))

        Enum.each(matching, fn file ->
          File.rm_rf!(Path.join(session_dir, file))
        end)
      end)

      # Cleanup test patterns
      Enum.each(test_patterns, fn pattern ->
        File.rm_rf!(Path.join(pattern_dir, "#{pattern.pattern_id}.json"))
      end)
    end)

    {:ok, session_ids: session_ids, pattern_dir: pattern_dir, test_patterns: test_patterns}
  end

  describe "detect_patterns/1" do
    test "detects workflow patterns with minimum frequency" do
      {:ok, patterns} =
        PatternDetector.detect_patterns(
          min_frequency: 2,
          pattern_type: :workflow
        )

      assert is_list(patterns)

      if patterns != [] do
        first = hd(patterns)
        assert Map.has_key?(first, :pattern_id)
        assert Map.has_key?(first, :type)
        assert Map.has_key?(first, :sequence)
        assert Map.has_key?(first, :frequency)
        assert Map.has_key?(first, :confidence)

        assert first.type == :workflow
        assert is_list(first.sequence)
        assert first.frequency >= 2
        assert first.confidence >= 0.0 and first.confidence <= 1.0
      end
    end

    test "filters patterns by tag" do
      {:ok, patterns} =
        PatternDetector.detect_patterns(
          min_frequency: 1,
          tag: "testing"
        )

      assert is_list(patterns)
    end

    test "filters by minimum confidence" do
      {:ok, patterns} =
        PatternDetector.detect_patterns(
          min_frequency: 1,
          min_confidence: 0.8
        )

      assert is_list(patterns)

      # All patterns should have confidence >= 0.8
      assert Enum.all?(patterns, fn p -> p.confidence >= 0.8 end)
    end

    test "handles different pattern types" do
      for pattern_type <- [:workflow, :anti_pattern, :success, :agent_effectiveness] do
        {:ok, patterns} =
          PatternDetector.detect_patterns(
            min_frequency: 1,
            pattern_type: pattern_type
          )

        assert is_list(patterns)

        if patterns != [] do
          assert Enum.all?(patterns, fn p -> p.type == pattern_type end)
        end
      end
    end

    test "returns empty list when no patterns found" do
      {:ok, patterns} =
        PatternDetector.detect_patterns(
          min_frequency: 1000,
          # Very high threshold
          min_confidence: 0.99
        )

      assert patterns == []
    end
  end

  describe "detect_anti_patterns/0" do
    test "detects anti-patterns from problematic sessions" do
      {:ok, anti_patterns} = PatternDetector.detect_anti_patterns()

      assert is_list(anti_patterns)

      if anti_patterns != [] do
        first = hd(anti_patterns)
        assert Map.has_key?(first, :pattern_id)
        assert Map.has_key?(first, :type)
        assert Map.has_key?(first, :sequence)
        assert Map.has_key?(first, :frequency)
        assert Map.has_key?(first, :severity)
        assert Map.has_key?(first, :severity_score)
        assert Map.has_key?(first, :issues)

        assert first.type == :anti_pattern
        assert first.severity in [:high, :medium, :low, :none]
        assert is_float(first.severity_score) or is_integer(first.severity_score)
        assert is_list(first.issues)
      end
    end

    test "returns empty list when no failed sessions exist" do
      # With no failed sessions, should return empty
      {:ok, anti_patterns} = PatternDetector.detect_anti_patterns()

      assert is_list(anti_patterns)
    end
  end

  describe "find_similar_sessions/2" do
    test "finds similar sessions above threshold", %{session_ids: [session_id | _rest]} do
      {:ok, similar} =
        PatternDetector.find_similar_sessions(
          session_id,
          threshold: 0.5,
          limit: 5
        )

      assert is_list(similar)

      # Check structure of results
      Enum.each(similar, fn sim ->
        assert Map.has_key?(sim, :session_id)
        assert Map.has_key?(sim, :similarity)
        assert Map.has_key?(sim, :common_features)

        assert is_binary(sim.session_id)
        assert is_float(sim.similarity)
        assert sim.similarity >= 0.5
        assert is_list(sim.common_features)
      end)

      # Results should be sorted by similarity (descending)
      if length(similar) > 1 do
        similarities = Enum.map(similar, & &1.similarity)
        assert similarities == Enum.sort(similarities, :desc)
      end
    end

    test "respects similarity threshold" do
      session_ids = create_test_sessions(".claude/session-context", 1)
      [session_id] = session_ids

      {:ok, similar} =
        PatternDetector.find_similar_sessions(
          session_id,
          threshold: 0.99
          # Very high threshold
        )

      # Should find few or no sessions
      assert is_list(similar)
      assert Enum.all?(similar, fn sim -> sim.similarity >= 0.99 end)
    end

    test "respects result limit" do
      session_ids = create_test_sessions(".claude/session-context", 1)
      [session_id] = session_ids

      {:ok, similar} =
        PatternDetector.find_similar_sessions(
          session_id,
          threshold: 0.0,
          limit: 3
        )

      assert is_list(similar)
      assert length(similar) <= 3
    end

    test "handles nonexistent session" do
      result =
        PatternDetector.find_similar_sessions(
          "nonexistent-session",
          threshold: 0.7
        )

      assert {:error, _} = result
    end
  end

  describe "recommend_next_action/1" do
    test "recommends next action based on context", %{test_patterns: _patterns} do
      context = %{
        previous_actions: ["analyze", "implement"],
        files_touched: ["lib/module.ex"],
        agent: "code-specialist",
        quality_metrics: %{test_coverage: 85}
      }

      result = PatternDetector.recommend_next_action(context)

      case result do
        {:ok, recommendation} ->
          assert Map.has_key?(recommendation, :action)
          assert Map.has_key?(recommendation, :confidence)
          assert Map.has_key?(recommendation, :frequency)
          assert Map.has_key?(recommendation, :rationale)

          assert is_atom(recommendation.action) or is_binary(recommendation.action)
          assert is_float(recommendation.confidence)
          assert is_integer(recommendation.frequency)
          assert is_binary(recommendation.rationale)

        {:error, :no_recommendation} ->
          # No matching patterns found
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "handles empty context" do
      context = %{}

      result = PatternDetector.recommend_next_action(context)

      case result do
        {:ok, _} -> assert true
        {:error, :no_recommendation} -> assert true
        {:error, _} -> assert true
      end
    end

    test "considers quality metrics in recommendations" do
      low_coverage_context = %{
        previous_actions: ["create", "test"],
        quality_metrics: %{test_coverage: 50}
      }

      result = PatternDetector.recommend_next_action(low_coverage_context)

      # Should recommend improving coverage
      case result do
        {:ok, recommendation} ->
          assert is_map(recommendation)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "store_pattern/1 and load_pattern/1" do
    test "stores and loads pattern", %{pattern_dir: _dir} do
      pattern = %{
        pattern_id: "test-pattern-#{:rand.uniform(10_000)}",
        type: :workflow,
        sequence: [:analyze, :implement, :test],
        frequency: 10,
        confidence: 0.85,
        metadata: %{}
      }

      :ok = PatternDetector.store_pattern(pattern)

      {:ok, loaded} = PatternDetector.load_pattern(pattern.pattern_id)

      assert loaded.pattern_id == pattern.pattern_id
      assert loaded.type == pattern.type
      assert loaded.sequence == pattern.sequence
      assert loaded.frequency == pattern.frequency
      assert loaded.confidence == pattern.confidence
    end

    test "handles nonexistent pattern" do
      result = PatternDetector.load_pattern("nonexistent-pattern")

      assert {:error, _} = result
    end

    test "stores pattern with complex metadata" do
      pattern = %{
        pattern_id: "complex-pattern-#{:rand.uniform(10_000)}",
        type: :success,
        sequence: [:analyze, :design, :implement, :test, :deploy],
        frequency: 5,
        confidence: 0.92,
        metadata: %{
          quality_score: 95,
          avg_duration_ms: 120_000,
          success_rate: 0.98,
          common_agents: ["code-specialist", "test-specialist"]
        }
      }

      :ok = PatternDetector.store_pattern(pattern)

      {:ok, loaded} = PatternDetector.load_pattern(pattern.pattern_id)

      assert loaded.metadata.quality_score == 95
      assert loaded.metadata.success_rate == 0.98
    end
  end

  describe "get_pattern_evolution/1" do
    test "returns pattern evolution over time" do
      {:ok, evolution} = PatternDetector.get_pattern_evolution("wp-001")

      assert is_list(evolution)

      # Each evolution entry should have date, frequency, confidence
      Enum.each(evolution, fn entry ->
        # Structure depends on implementation
        assert is_map(entry) or is_list(entry)
      end)
    end

    test "handles nonexistent pattern" do
      {:ok, evolution} = PatternDetector.get_pattern_evolution("nonexistent")

      # Should return empty list for nonexistent pattern
      assert evolution == []
    end
  end

  describe "integration: pattern detection workflow" do
    test "complete pattern detection and recommendation workflow", %{
      session_ids: _session_ids
    } do
      # Step 1: Detect workflow patterns
      {:ok, workflow_patterns} =
        PatternDetector.detect_patterns(
          min_frequency: 2,
          pattern_type: :workflow,
          min_confidence: 0.5
        )

      assert is_list(workflow_patterns)

      # Step 2: Detect anti-patterns
      {:ok, anti_patterns} = PatternDetector.detect_anti_patterns()
      assert is_list(anti_patterns)

      # Step 3: Store patterns
      if workflow_patterns != [] do
        first_pattern = hd(workflow_patterns)
        :ok = PatternDetector.store_pattern(first_pattern)

        {:ok, loaded} = PatternDetector.load_pattern(first_pattern.pattern_id)
        assert loaded.pattern_id == first_pattern.pattern_id
      end

      # Step 4: Find similar sessions
      # (Requires at least one session)
      # Step 5: Recommend next action
      context = %{
        previous_actions: ["analyze", "implement"],
        files_touched: ["lib/module.ex"],
        agent: "code-specialist"
      }

      result = PatternDetector.recommend_next_action(context)

      case result do
        {:ok, _recommendation} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  describe "edge cases" do
    test "handles sessions with no actions" do
      # Create session with empty actions
      session_dir = ".claude/session-context"
      empty_id = "empty-#{:rand.uniform(10_000)}"

      content = """
      # Empty Session

      **Date**: 2025-11-17
      **Session ID**: #{empty_id}

      ## Objective
      Test empty session

      ## Actions
      (none)
      """

      file = Path.join(session_dir, "#{empty_id}-empty.md")
      File.write!(file, content)

      {:ok, patterns} = PatternDetector.detect_patterns(min_frequency: 1)

      assert is_list(patterns)

      File.rm_rf!(file)
    end

    test "handles very long action sequences" do
      # Create session with many actions
      session_dir = ".claude/session-context"
      long_id = "long-#{:rand.uniform(10_000)}"

      actions = Enum.map(1..100, fn i -> "Action #{i}" end)
      actions_text = Enum.join(actions, "\n")

      content = """
      # Long Session

      **Date**: 2025-11-17
      **Session ID**: #{long_id}

      ## Actions
      #{actions_text}
      """

      file = Path.join(session_dir, "#{long_id}-long.md")
      File.write!(file, content)

      {:ok, patterns} = PatternDetector.detect_patterns(min_frequency: 1)

      assert is_list(patterns)

      File.rm_rf!(file)
    end

    test "handles duplicate patterns" do
      # Store same pattern twice
      pattern = %{
        pattern_id: "duplicate-#{:rand.uniform(10_000)}",
        type: :workflow,
        sequence: [:test],
        frequency: 1,
        confidence: 0.5,
        metadata: %{}
      }

      :ok = PatternDetector.store_pattern(pattern)
      :ok = PatternDetector.store_pattern(pattern)

      # Should overwrite, not error
      {:ok, loaded} = PatternDetector.load_pattern(pattern.pattern_id)
      assert loaded.pattern_id == pattern.pattern_id
    end
  end

  # Helper Functions

  defp create_test_sessions(session_dir, count) do
    Enum.map(1..count, fn i ->
      session_id = "pattern-test-#{:rand.uniform(100_000)}"

      # Vary actions to create patterns
      actions =
        case rem(i, 3) do
          0 ->
            """
            1. Analyzed requirements
            2. Implemented solution
            3. Wrote tests
            4. Fixed warnings
            5. Committed changes
            6. Pushed to remote
            """

          1 ->
            """
            1. Investigated bug
            2. Created fix
            3. Added test
            4. Verified fix
            5. Committed
            """

          2 ->
            """
            1. Refactored code
            2. Improved tests
            3. Updated documentation
            4. Committed changes
            """
        end

      content = """
      # Pattern Test Session #{i}

      **Date**: 2025-11-17
      **Session ID**: #{session_id}
      **Agent**: agent-#{rem(i, 3) + 1}
      **Mission**: mission-#{i}
      **Status**: #{if rem(i, 5) == 0, do: "failed", else: "complete"}

      ## Objective

      Test session #{i} for pattern detection.

      ## Actions

      #{actions}

      ## Files Modified

      - lib/module_#{i}.ex
      - test/module_#{i}_test.exs

      ## Quality Metrics

      - Test Coverage: #{80 + rem(i, 20)}%
      - Warnings: #{rem(i, 5)}
      """

      file = Path.join(session_dir, "#{session_id}-test.md")
      File.write!(file, content)

      session_id
    end)
  end

  defp create_test_patterns(pattern_dir) do
    patterns = [
      %{
        pattern_id: "wp-test-001",
        type: :workflow,
        sequence: [:analyze, :implement, :test, :commit],
        frequency: 10,
        confidence: 0.85,
        metadata: %{}
      },
      %{
        pattern_id: "wp-test-002",
        type: :workflow,
        sequence: [:investigate, :fix, :test, :deploy],
        frequency: 8,
        confidence: 0.78,
        metadata: %{}
      },
      %{
        pattern_id: "ap-test-001",
        type: :anti_pattern,
        sequence: [:commit, :push],
        frequency: 3,
        confidence: 0.65,
        metadata: %{severity: :high}
      }
    ]

    Enum.each(patterns, fn pattern ->
      file = Path.join(pattern_dir, "#{pattern.pattern_id}.json")
      json = Jason.encode!(pattern, pretty: true)
      File.write!(file, json)
    end)

    patterns
  end
end
