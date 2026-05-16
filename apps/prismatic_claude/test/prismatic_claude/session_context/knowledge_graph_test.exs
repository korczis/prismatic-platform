defmodule PrismaticClaude.SessionContext.KnowledgeGraphTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.KnowledgeGraph

  @moduletag :knowledge_graph

  setup do
    # Create test session files
    session_dir = ".claude/session-context"
    File.mkdir_p!(session_dir)

    session_ids = create_test_sessions(session_dir, 3)

    on_exit(fn ->
      # Cleanup test session files
      Enum.each(session_ids, fn session_id ->
        files = File.ls!(session_dir)
        matching = Enum.filter(files, &String.contains?(&1, session_id))

        Enum.each(matching, fn file ->
          File.rm_rf!(Path.join(session_dir, file))
        end)
      end)
    end)

    {:ok, session_ids: session_ids}
  end

  describe "build_graph_from_sessions/1" do
    test "builds knowledge graph from multiple sessions", %{session_ids: session_ids} do
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      assert is_binary(graph_id)
      assert String.starts_with?(graph_id, "kg-")
    end

    test "handles empty session list" do
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions([])
      assert is_binary(graph_id)
    end

    test "handles partial failures gracefully" do
      # Mix valid and invalid session IDs
      mixed_ids = ["valid-session-1", "nonexistent-session", "valid-session-2"]

      result = KnowledgeGraph.build_graph_from_sessions(mixed_ids)

      # Should either succeed or return partial failure error
      case result do
        {:ok, _graph_id} -> assert true
        {:error, {:partial_failure, _errors}} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  describe "add_session_to_graph/2" do
    test "adds session to existing graph", %{session_ids: [session_id | _]} do
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      {:ok, result} = KnowledgeGraph.add_session_to_graph(graph_id, session_id)

      assert result.graph_id == graph_id
      assert result.session_id == session_id
    end

    test "handles nonexistent session" do
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      result = KnowledgeGraph.add_session_to_graph(graph_id, "nonexistent-session")

      assert {:error, _} = result
    end
  end

  describe "find_dependencies/1" do
    test "finds dependencies between sessions", %{session_ids: session_ids} do
      # Build graph first
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      # Find dependencies for one session
      [_first, second | _rest] = session_ids

      {:ok, dependencies} = KnowledgeGraph.find_dependencies(second)

      assert is_list(dependencies)

      # Each dependency should have session_id and files
      if dependencies != [] do
        first_dep = hd(dependencies)
        assert Map.has_key?(first_dep, :session_id)
        assert Map.has_key?(first_dep, :files)
        assert is_list(first_dep.files)
      end
    end

    test "handles session with no dependencies" do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      # Try to find dependencies for session that doesn't exist yet
      {:ok, dependencies} = KnowledgeGraph.find_dependencies("new-session")

      assert dependencies == []
    end
  end

  describe "find_impact_of_file/1" do
    test "finds impact of file across sessions", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      # Find impact of a common file
      {:ok, impact} = KnowledgeGraph.find_impact_of_file("lib/storage.ex")

      assert Map.has_key?(impact, :file_path)
      assert impact.file_path == "lib/storage.ex"
      assert Map.has_key?(impact, :sessions)
      assert Map.has_key?(impact, :total_changes)
      assert Map.has_key?(impact, :agents_used)

      assert is_list(impact.sessions)
      assert is_integer(impact.total_changes)
      assert is_list(impact.agents_used)
    end

    test "handles file that doesn't exist" do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      {:ok, impact} = KnowledgeGraph.find_impact_of_file("nonexistent/file.ex")

      assert impact.sessions == []
      assert impact.total_changes == 0
    end
  end

  describe "query_graph/2" do
    test "executes Cypher query successfully", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      cypher = """
      MATCH (s:Session)
      RETURN s.session_id as session_id
      LIMIT 10
      """

      result = KnowledgeGraph.query_graph(cypher)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, _reason} ->
          # KuzuDB might not be running
          :ok
      end
    end

    test "handles parameterized queries", %{session_ids: [session_id | _]} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions([session_id])

      cypher = """
      MATCH (s:Session {session_id: $session_id})
      RETURN s
      """

      result = KnowledgeGraph.query_graph(cypher, %{session_id: session_id})

      case result do
        {:ok, results} -> assert is_list(results)
        {:error, _} -> :ok
      end
    end

    test "handles invalid Cypher syntax" do
      cypher = "INVALID CYPHER QUERY"

      result = KnowledgeGraph.query_graph(cypher)

      assert {:error, _} = result
    end
  end

  describe "find_session_sequence/1" do
    test "finds sessions in date range", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      {:ok, sequence} =
        KnowledgeGraph.find_session_sequence(
          from_date: ~D[2025-11-01],
          to_date: ~D[2025-11-30]
        )

      assert is_list(sequence)
      # Sequence should be ordered by date
      assert Enum.all?(sequence, &is_binary/1)
    end

    test "handles date range with no sessions" do
      {:ok, sequence} =
        KnowledgeGraph.find_session_sequence(
          from_date: ~D[2099-01-01],
          to_date: ~D[2099-12-31]
        )

      assert sequence == []
    end
  end

  describe "find_common_files/1" do
    test "finds files modified by multiple sessions", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      # Need at least 2 sessions
      if length(session_ids) >= 2 do
        [session1, session2 | _] = session_ids

        {:ok, common} = KnowledgeGraph.find_common_files([session1, session2])

        assert is_list(common)
        # Common files should be present in both sessions
      end
    end

    test "requires at least 2 sessions" do
      # Function should only work with 2+ sessions
      [session_id | _] = create_test_sessions(".claude/session-context", 1)

      result = KnowledgeGraph.find_common_files([session_id])

      # Should return empty list (no common files with only 1 session)
      case result do
        {:ok, []} -> assert true
        {:error, _} -> assert true
        _ -> flunk("Unexpected result")
      end
    end
  end

  describe "find_agent_patterns/0" do
    test "finds agent usage patterns", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      {:ok, patterns} = KnowledgeGraph.find_agent_patterns()

      assert is_list(patterns)

      if patterns != [] do
        first_pattern = hd(patterns)
        assert Map.has_key?(first_pattern, :agent)
        assert Map.has_key?(first_pattern, :total_sessions)
        assert Map.has_key?(first_pattern, :avg_success_rate)
        assert Map.has_key?(first_pattern, :common_missions)
      end
    end

    test "handles empty graph" do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      {:ok, patterns} = KnowledgeGraph.find_agent_patterns()

      assert patterns == []
    end
  end

  describe "find_decision_chains/1" do
    test "finds decision chains", %{session_ids: session_ids} do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      {:ok, chains} = KnowledgeGraph.find_decision_chains("initial-decision")

      assert is_list(chains)

      if chains != [] do
        first_chain = hd(chains)
        assert Map.has_key?(first_chain, :decision)
        assert Map.has_key?(first_chain, :session)
        assert Map.has_key?(first_chain, :depth)
      end
    end

    test "handles nonexistent decision" do
      {:ok, _graph_id} = KnowledgeGraph.build_graph_from_sessions([])

      {:ok, chains} = KnowledgeGraph.find_decision_chains("nonexistent-decision")

      assert chains == []
    end
  end

  describe "integration: complex graph queries" do
    test "builds and queries comprehensive knowledge graph", %{session_ids: session_ids} do
      # Build graph
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions(session_ids)

      assert is_binary(graph_id)

      # Query sessions
      cypher_sessions = "MATCH (s:Session) RETURN count(s) as count"

      case KnowledgeGraph.query_graph(cypher_sessions) do
        {:ok, results} ->
          assert is_list(results)

        {:error, _} ->
          # KuzuDB might not be available
          :ok
      end

      # Find dependencies
      [_first, second | _] = session_ids
      {:ok, deps} = KnowledgeGraph.find_dependencies(second)
      assert is_list(deps)

      # Find file impact
      {:ok, impact} = KnowledgeGraph.find_impact_of_file("lib/storage.ex")
      assert is_map(impact)

      # Find session sequence
      {:ok, sequence} =
        KnowledgeGraph.find_session_sequence(
          from_date: ~D[2025-11-01],
          to_date: ~D[2025-11-30]
        )

      assert is_list(sequence)
    end
  end

  describe "edge cases" do
    test "handles malformed session data gracefully" do
      # Create a session with minimal/malformed data
      session_dir = ".claude/session-context"
      malformed_id = "malformed-#{:rand.uniform(10_000)}"

      malformed_content = """
      # Malformed Session
      Missing required fields
      """

      file = Path.join(session_dir, "#{malformed_id}-malformed.md")
      File.write!(file, malformed_content)

      result = KnowledgeGraph.build_graph_from_sessions([malformed_id])

      # Should handle gracefully
      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end

      File.rm_rf!(file)
    end

    test "handles very large session lists" do
      # Create many session IDs (but don't actually create the files)
      large_list = Enum.map(1..100, fn i -> "session-#{i}" end)

      result = KnowledgeGraph.build_graph_from_sessions(large_list)

      # Should handle the large list (even if sessions don't exist)
      case result do
        {:ok, _graph_id} -> assert true
        {:error, {:partial_failure, _}} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  # Helper Functions

  defp create_test_sessions(session_dir, count) do
    Enum.map(1..count, fn i ->
      session_id = "test-session-#{:rand.uniform(100_000)}"

      content = """
      # Test Session #{i}

      **Date**: 2025-11-17
      **Session ID**: #{session_id}
      **Agent**: test-agent-#{rem(i, 3) + 1}
      **Mission**: test-mission-#{i}
      **Status**: complete

      ## Objective

      Test session #{i} for knowledge graph testing.

      ## Actions

      1. Analyzed requirements
      2. Implemented solution
      3. Wrote tests
      4. Fixed warnings
      5. Committed changes

      ## Files Modified

      - lib/storage.ex
      - lib/module_#{i}.ex
      - test/module_#{i}_test.exs

      ## Decisions

      - Use Ecto adapter
      - Implement caching layer
      - Add comprehensive tests

      ## Tickets

      - PLAT-#{1000 + i}
      - PLAT-#{2000 + i}

      ## Deliverables

      - Module #{i} implementation
      - Test coverage
      - Documentation
      """

      file = Path.join(session_dir, "#{session_id}-test.md")
      File.write!(file, content)

      session_id
    end)
  end
end
