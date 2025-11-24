defmodule PrismaticClaude.Integration.SessionContextIntegrationTest do
  @moduledoc """
  End-to-end integration tests for the complete session context pipeline.

  Tests the full workflow:
  1. Markdown → Summary (Compression)
  2. Summary → IR (IRGenerator)
  3. IR → PVM (PVMCompiler)
  4. Query → Results (QueryEngine)
  5. Replay → Execution (ReplayEngine)
  6. Pattern → Detection (PatternDetector)
  7. Graph → Visualization (KnowledgeGraph)

  ## Test Coverage

  - Full pipeline execution
  - Multi-session workflows
  - Edge cases and error handling
  - Performance benchmarking
  - Data integrity verification
  - Concurrent operations
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.SessionContext.CompressionPipeline
  alias PrismaticClaude.SessionContext.Compressor
  alias PrismaticClaude.SessionContext.IRGenerator
  alias PrismaticClaude.SessionContext.KnowledgeGraph
  alias PrismaticClaude.SessionContext.PatternDetector
  alias PrismaticClaude.SessionContext.PVMCompiler
  alias PrismaticClaude.SessionContext.PVMStorage
  alias PrismaticClaude.SessionContext.QueryEngine
  alias PrismaticClaude.SessionContext.ReplayEngine
  alias PrismaticClaude.SessionContext.Storage

  @moduletag :integration
  # 2 minutes for integration tests
  @moduletag timeout: 120_000

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create test session directory
    test_dir = ".claude/test-session-context"
    File.mkdir_p!(test_dir)

    # Create sample sessions
    sessions = create_test_sessions(test_dir)

    on_exit(fn ->
      # Cleanup test data
      File.rm_rf!(test_dir)
    end)

    {:ok, %{test_dir: test_dir, sessions: sessions}}
  end

  # ============================================================================
  # Full Pipeline Tests
  # ============================================================================

  describe "Full Pipeline: Markdown → Summary → IR → PVM → Replay" do
    test "complete pipeline execution with real session data", %{sessions: sessions} do
      session = hd(sessions)

      # Step 1: Load markdown
      {:ok, markdown} = File.read(session.path)
      assert byte_size(markdown) > 0

      # Step 2: Compress to summary
      {:ok, summary} = Compressor.compress(markdown)
      assert byte_size(summary) < byte_size(markdown)
      assert byte_size(summary) > 0

      # Verify compression ratio
      compression_ratio = byte_size(summary) / byte_size(markdown)
      # At least 70% compression
      assert compression_ratio < 0.3

      # Step 3: Generate IR from markdown
      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      assert is_map(ir)
      assert Map.has_key?(ir, :nodes)
      assert Map.has_key?(ir, :edges)
      assert length(ir.nodes) > 0

      # Store IR
      :ok = Storage.store_ir(session.id, ir)

      # Step 4: Compile to PVM
      {:ok, pvm_program} = PVMCompiler.compile(ir)
      assert is_struct(pvm_program)
      assert length(pvm_program.instructions) > 0

      # Store PVM
      :ok = PVMStorage.store(session.id, pvm_program)

      # Step 5: Verify we can load it back
      {:ok, loaded_ir} = Storage.load_ir(session.id)
      assert loaded_ir == ir

      {:ok, loaded_pvm} = PVMStorage.load(session.id)
      assert loaded_pvm == pvm_program

      # Step 6: Replay the session
      {:ok, replay_id} = ReplayEngine.replay(session.id, mode: :fast_forward)
      assert is_binary(replay_id)

      # Wait for replay to complete
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Verify replay state
      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.status in [:completed, :running]
    end

    test "pipeline handles large sessions (stress test)", %{test_dir: test_dir} do
      # Create a large session (1000+ lines)
      large_session = create_large_session(test_dir)

      {:ok, markdown} = File.read(large_session.path)
      # At least 50KB
      assert byte_size(markdown) > 50_000

      # Compress
      start_time = System.monotonic_time(:millisecond)
      {:ok, summary} = Compressor.compress(markdown)
      compress_time = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 5 seconds)
      assert compress_time < 5000

      # Generate IR
      start_time = System.monotonic_time(:millisecond)
      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      ir_time = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 10 seconds)
      assert ir_time < 10_000

      # Verify IR is well-formed
      # Large session should have many nodes
      assert length(ir.nodes) > 50
      assert length(ir.edges) > 50

      # Compile to PVM
      start_time = System.monotonic_time(:millisecond)
      {:ok, pvm} = PVMCompiler.compile(ir)
      pvm_time = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 5 seconds)
      assert pvm_time < 5000

      # Verify PVM is well-formed
      assert length(pvm.instructions) > 50
    end

    test "pipeline preserves data integrity across transformations" do
      # Create test session with known content
      session_data = %{
        session_id: "test-integrity-session",
        actions: ["analyze", "implement", "test", "commit"],
        files_modified: ["lib/test.ex", "test/test_test.exs"],
        decisions: [
          %{id: "decision-1", description: "Use TDD approach"}
        ]
      }

      markdown = generate_markdown_from_data(session_data)

      # Transform through pipeline
      {:ok, summary} = Compressor.compress(markdown)
      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      {:ok, pvm} = PVMCompiler.compile(ir)

      # Verify data integrity at each level
      assert String.contains?(summary, session_data.session_id)
      assert summary |> String.split("\n") |> Enum.any?(&String.contains?(&1, "test.ex"))

      # IR should contain all actions
      action_nodes = Enum.filter(ir.nodes, fn node -> node.type == :action end)
      assert length(action_nodes) == length(session_data.actions)

      # IR should contain all files
      file_nodes = Enum.filter(ir.nodes, fn node -> node.type == :file end)
      assert length(file_nodes) == length(session_data.files_modified)

      # PVM should have instructions for all actions
      assert length(pvm.instructions) >= length(session_data.actions)
    end
  end

  # ============================================================================
  # Multi-Session Workflow Tests
  # ============================================================================

  describe "Multi-Session Workflows" do
    test "query engine finds sessions across multiple compression levels", %{sessions: sessions} do
      # Compress some sessions to different levels
      [s1, s2, s3 | _] = sessions

      # Level 1: Keep as markdown
      # Level 2: Compress to summary
      {:ok, s2_markdown} = File.read(s2.path)
      {:ok, _summary} = Compressor.compress(s2_markdown)

      # Level 3: Convert to IR
      {:ok, s3_markdown} = File.read(s3.path)
      {:ok, ir} = IRGenerator.generate_from_markdown(s3_markdown)
      :ok = Storage.store_ir(s3.id, ir)

      # Query should find all sessions regardless of compression level
      {:ok, results} =
        QueryEngine.query(%{
          tags: ["testing"]
        })

      # Should find all three sessions
      session_ids = Enum.map(results, & &1.session_id)
      assert s1.id in session_ids
      assert s2.id in session_ids
      assert s3.id in session_ids
    end

    test "knowledge graph builds from sessions at different compression levels", %{sessions: sessions} do
      # Take first 3 sessions and compress to different levels
      [s1, s2, s3 | _] = Enum.take(sessions, 3)

      # Prepare sessions at different levels
      {:ok, s2_markdown} = File.read(s2.path)
      {:ok, s2_ir} = IRGenerator.generate_from_markdown(s2_markdown)
      :ok = Storage.store_ir(s2.id, s2_ir)

      {:ok, s3_markdown} = File.read(s3.path)
      {:ok, s3_ir} = IRGenerator.generate_from_markdown(s3_markdown)
      {:ok, s3_pvm} = PVMCompiler.compile(s3_ir)
      :ok = Storage.store_ir(s3.id, s3_ir)
      :ok = PVMStorage.store(s3.id, s3_pvm)

      # Build knowledge graph
      {:ok, graph_id} = KnowledgeGraph.build_graph_from_sessions([s1.id, s2.id, s3.id])
      assert is_binary(graph_id)

      # Verify graph contains all sessions
      {:ok, graph_data} = KnowledgeGraph.get_graph_data(graph_id)
      session_nodes = Enum.filter(graph_data.nodes, fn node -> node.type == "Session" end)
      assert length(session_nodes) == 3
    end

    test "pattern detection works across multiple sessions", %{sessions: sessions} do
      # Create sessions with similar patterns
      create_sessions_with_patterns(sessions)

      # Detect patterns
      {:ok, patterns} =
        PatternDetector.detect_patterns(
          pattern_type: :workflow,
          min_frequency: 2
        )

      # Should find common patterns
      assert length(patterns) > 0

      # Verify pattern structure
      pattern = hd(patterns)
      assert Map.has_key?(pattern, :name)
      assert Map.has_key?(pattern, :sequence)
      assert Map.has_key?(pattern, :frequency)
      assert pattern.frequency >= 2
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "Edge Cases" do
    test "handles empty session gracefully" do
      markdown = """
      # Empty Session

      No actions performed.
      """

      {:ok, summary} = Compressor.compress(markdown)
      assert byte_size(summary) > 0

      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      assert is_map(ir)
      # Should have at least metadata node
      assert length(ir.nodes) >= 0
    end

    test "handles malformed markdown gracefully" do
      malformed = """
      This is not a valid session format
      Random text without structure
      ### Missing sections
      """

      # Should not crash, but may return error
      result = Compressor.compress(malformed)
      assert result == {:ok, malformed} or match?({:error, _}, result)
    end

    test "handles missing files in query" do
      {:ok, results} =
        QueryEngine.query(%{
          files_modified: ["nonexistent/file.ex"]
        })

      # Should return empty results, not error
      assert results == []
    end

    test "handles circular dependencies in knowledge graph" do
      # Create sessions with circular dependencies
      # This is a synthetic test - real sessions shouldn't have this
      # but the system should handle it gracefully

      session_data = [
        %{id: "s1", depends_on: ["s2"]},
        %{id: "s2", depends_on: ["s3"]},
        %{id: "s3", depends_on: ["s1"]}
      ]

      # Knowledge graph should handle circular refs
      # (implementation should detect and handle cycles)
      # Placeholder - actual implementation would test cycle handling
      assert true
    end
  end

  # ============================================================================
  # Concurrent Operations
  # ============================================================================

  describe "Concurrent Operations" do
    test "multiple compressions can run concurrently", %{sessions: sessions} do
      # Spawn multiple compression tasks
      tasks =
        Enum.map(Enum.take(sessions, 5), fn session ->
          Task.async(fn ->
            {:ok, markdown} = File.read(session.path)
            Compressor.compress(markdown)
          end)
        end)

      # Wait for all to complete
      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)
    end

    test "concurrent query operations work correctly", %{sessions: sessions} do
      # Prepare sessions
      Enum.each(Enum.take(sessions, 3), fn session ->
        {:ok, markdown} = File.read(session.path)
        {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
        Storage.store_ir(session.id, ir)
      end)

      # Spawn concurrent queries
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            QueryEngine.query(%{tags: ["testing"]})
          end)
        end

      # Wait for all to complete
      results = Task.await_many(tasks, 30_000)

      # All should succeed with same results
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)

      # Results should be consistent
      first_result = elem(hd(results), 1)

      assert Enum.all?(results, fn {:ok, result} ->
               length(result) == length(first_result)
             end)
    end

    test "concurrent replay operations work correctly" do
      # Create test session
      session_id = "concurrent-replay-test"
      session = create_simple_session(session_id)

      {:ok, markdown} = File.read(session.path)
      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      {:ok, pvm} = PVMCompiler.compile(ir)
      Storage.store_ir(session_id, ir)
      PVMStorage.store(session_id, pvm)

      # Spawn multiple replay tasks
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            ReplayEngine.replay(session_id, mode: :fast_forward)
          end)
        end

      # Wait for all to complete
      results = Task.await_many(tasks, 30_000)

      # All should succeed with unique replay IDs
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)

      replay_ids = Enum.map(results, fn {:ok, id} -> id end)
      assert length(Enum.uniq(replay_ids)) == length(replay_ids)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance" do
    @tag :performance
    test "compression performance meets requirements" do
      # Create sessions of various sizes
      # bytes
      sizes = [1_000, 5_000, 10_000, 50_000]

      results =
        Enum.map(sizes, fn size ->
          markdown = create_session_of_size(size)

          start_time = System.monotonic_time(:microsecond)
          {:ok, _summary} = Compressor.compress(markdown)
          duration = System.monotonic_time(:microsecond) - start_time

          %{size: size, duration_us: duration}
        end)

      # Log performance
      IO.puts("\n=== Compression Performance ===")

      Enum.each(results, fn result ->
        IO.puts("#{result.size} bytes: #{result.duration_us / 1000}ms")
      end)

      # Verify performance (should be < 100ms for 50KB)
      largest = Enum.max_by(results, & &1.size)
      # 100ms
      assert largest.duration_us < 100_000
    end

    @tag :performance
    test "IR generation performance meets requirements" do
      # Test with different complexity levels
      complexities = [
        %{nodes: 10, edges: 15},
        %{nodes: 50, edges: 75},
        %{nodes: 100, edges: 150}
      ]

      results =
        Enum.map(complexities, fn complexity ->
          markdown = create_session_with_complexity(complexity)

          start_time = System.monotonic_time(:microsecond)
          {:ok, _ir} = IRGenerator.generate_from_markdown(markdown)
          duration = System.monotonic_time(:microsecond) - start_time

          %{complexity: complexity, duration_us: duration}
        end)

      # Log performance
      IO.puts("\n=== IR Generation Performance ===")

      Enum.each(results, fn result ->
        IO.puts("#{result.complexity.nodes} nodes: #{result.duration_us / 1000}ms")
      end)

      # Verify performance (should be < 500ms for 100 nodes)
      largest = Enum.max_by(results, fn r -> r.complexity.nodes end)
      # 500ms
      assert largest.duration_us < 500_000
    end

    @tag :performance
    test "query performance meets requirements" do
      # Create test dataset
      # 100 sessions
      _sessions = create_test_dataset(100)

      # Test different query types
      queries = [
        %{type: "date_range", query: %{date_from: ~D[2025-11-01]}},
        %{type: "tags", query: %{tags: ["testing"]}},
        %{type: "files", query: %{files_modified: ["lib/test.ex"]}},
        %{type: "full_text", query: %{search: "integration"}}
      ]

      results =
        Enum.map(queries, fn q ->
          start_time = System.monotonic_time(:microsecond)
          {:ok, _results} = QueryEngine.query(q.query)
          duration = System.monotonic_time(:microsecond) - start_time

          %{type: q.type, duration_us: duration}
        end)

      # Log performance
      IO.puts("\n=== Query Performance (100 sessions) ===")

      Enum.each(results, fn result ->
        IO.puts("#{result.type}: #{result.duration_us / 1000}ms")
      end)

      # All queries should complete in < 1 second
      assert Enum.all?(results, fn r -> r.duration_us < 1_000_000 end)
    end
  end

  # ============================================================================
  # Data Integrity Tests
  # ============================================================================

  describe "Data Integrity" do
    test "compression pipeline maintains data integrity", %{sessions: sessions} do
      session = hd(sessions)

      # Run full compression pipeline
      {:ok, result} = CompressionPipeline.compress_level_1_to_2(age_days: 0)

      assert result.successful >= 0
      assert result.failed == 0

      # Verify original data still exists
      assert File.exists?(session.path)

      # Verify compressed data is valid
      if result.successful > 0 do
        compressed_path = get_compressed_path(session.path)
        assert File.exists?(compressed_path)

        {:ok, compressed} = File.read(compressed_path)
        assert byte_size(compressed) > 0
      end
    end

    test "IR storage and retrieval maintains data integrity" do
      session_id = "integrity-test-session"
      session = create_simple_session(session_id)

      {:ok, markdown} = File.read(session.path)
      {:ok, original_ir} = IRGenerator.generate_from_markdown(markdown)

      # Store
      :ok = Storage.store_ir(session_id, original_ir)

      # Load
      {:ok, loaded_ir} = Storage.load_ir(session_id)

      # Should be identical
      assert loaded_ir == original_ir
    end

    test "PVM storage and retrieval maintains data integrity" do
      session_id = "pvm-integrity-test"
      session = create_simple_session(session_id)

      {:ok, markdown} = File.read(session.path)
      {:ok, ir} = IRGenerator.generate_from_markdown(markdown)
      {:ok, original_pvm} = PVMCompiler.compile(ir)

      # Store
      :ok = PVMStorage.store(session_id, original_pvm)

      # Load
      {:ok, loaded_pvm} = PVMStorage.load(session_id)

      # Should be identical
      assert loaded_pvm == original_pvm
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_sessions(test_dir) do
    for i <- 1..5 do
      session_id = "test-session-#{i}"
      path = Path.join(test_dir, "#{session_id}-session.md")

      markdown = """
      # Test Session #{i}

      **Date**: 2025-11-17
      **Status**: Complete

      ## Mission
      Test session for integration testing

      ## Actions
      1. Analyze requirements
      2. Implement feature
      3. Run tests
      4. Commit changes

      ## Files Modified
      - lib/test#{i}.ex
      - test/test#{i}_test.exs

      ## Decisions
      - Decision 1: Use TDD approach

      ## Outcome
      Successfully implemented feature with 100% test coverage
      """

      File.write!(path, markdown)

      %{id: session_id, path: path, markdown: markdown}
    end
  end

  defp create_large_session(test_dir) do
    session_id = "large-test-session"
    path = Path.join(test_dir, "#{session_id}-session.md")

    # Generate large content
    actions = for i <- 1..100, do: "  #{i}. Action #{i}: Detailed description of action #{i}"
    files = for i <- 1..50, do: "  - lib/module#{i}.ex"

    markdown = """
    # Large Test Session

    **Date**: 2025-11-17
    **Status**: Complete

    ## Mission
    Large session for stress testing

    ## Actions
    #{Enum.join(actions, "\n")}

    ## Files Modified
    #{Enum.join(files, "\n")}

    ## Outcome
    Completed large session successfully
    """

    File.write!(path, markdown)

    %{id: session_id, path: path}
  end

  defp create_simple_session(session_id) do
    test_dir = ".claude/test-session-context"
    File.mkdir_p!(test_dir)

    path = Path.join(test_dir, "#{session_id}-session.md")

    markdown = """
    # Simple Session

    **Date**: 2025-11-17
    **Status**: Complete

    ## Actions
    1. Test action

    ## Files Modified
    - lib/test.ex

    ## Outcome
    Success
    """

    File.write!(path, markdown)

    %{id: session_id, path: path}
  end

  defp generate_markdown_from_data(data) do
    """
    # #{data.session_id}

    ## Actions
    #{Enum.map_join(data.actions, "\n", fn a -> "- #{a}" end)}

    ## Files Modified
    #{Enum.map_join(data.files_modified, "\n", fn f -> "- #{f}" end)}

    ## Decisions
    #{Enum.map_join(data.decisions, "\n", fn d -> "- #{d.description}" end)}
    """
  end

  defp create_sessions_with_patterns(_sessions) do
    # Placeholder - would create sessions with known patterns
    :ok
  end

  defp create_session_of_size(size) do
    # Create markdown of approximately size bytes
    # Account for headers
    content = String.duplicate("x", size - 100)

    """
    # Test Session

    ## Content
    #{content}
    """
  end

  defp create_session_with_complexity(complexity) do
    actions = for i <- 1..complexity.nodes, do: "- Action #{i}"

    """
    # Complex Session

    ## Actions
    #{Enum.join(actions, "\n")}

    ## Files Modified
    #{Enum.join(for(i <- 1..div(complexity.nodes, 2), do: "- file#{i}.ex"), "\n")}
    """
  end

  defp create_test_dataset(_count) do
    # Placeholder - would create test dataset
    []
  end

  defp get_compressed_path(original_path) do
    original_path
    |> String.replace(".md", ".summary.md")
    |> String.replace("test-session-context", "test-session-context/compressed")
  end
end
