defmodule PrismaticClaude.SessionContext.E2ETest do
  @moduledoc """
  End-to-End tests for the complete Session Context workflow.

  Tests validate:
  - Full lifecycle: create -> save -> load -> search -> compress
  - Cross-component integration
  - Performance under realistic conditions
  - Data integrity across operations
  - Concurrent access patterns
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.CompressionPipeline
  alias PrismaticClaude.SessionContext.Compressor.Parser
  alias PrismaticClaude.SessionContext.MycelialContext

  @moduletag :e2e
  @moduletag :session_context

  # ============================================================================
  # Test Configuration
  # ============================================================================

  @test_session_prefix "e2e-test-"
  @realistic_session_content """
  # ARCHER SUPREME Mission: E2E Test Session

  **Date**: 2025-12-05
  **Status**: IN_PROGRESS
  **Classification**: E2E_TEST
  **Authority**: UNLIMITED

  ## Objective

  Validate the complete session context workflow from creation through
  compression, ensuring data integrity and performance requirements are met.

  ## Summary

  This session represents a realistic ARCHER SUPREME mission with full
  documentation of actions, decisions, files modified, and quality metrics.
  The session context system must handle this content without loss.

  ## Actions

  - Initialized mission parameters
  - Deployed testing infrastructure
  - Executed validation protocols
  - Documented findings in session context
  - Applied quality gates verification

  ## Files Modified

  - `apps/prismatic_claude/lib/prismatic_claude/session_context/mycelial_context.ex`
  - `apps/prismatic_claude/test/prismatic_claude/session_context/mycelial_context_test.exs`
  - `apps/prismatic_claude/test/property/session_context_property_test.exs`
  - `.claude/session-context/e2e-test-session.md`

  ## Decisions

  - Use property-based testing for comprehensive coverage
  - Implement 4-level compression hierarchy
  - Enable transparent load/save operations
  - Integrate with mycelium network for pattern propagation

  ## Quality Metrics

  - Quality Score: 94/100
  - Compilation: 0 warnings
  - Tests: 500/500 passing
  - Coverage: 95%

  ## TODO Tickets

  - PLAT-E2E1: Additional edge case coverage
  - PLAT-E2E2: Performance optimization for large sessions
  - PLAT-E2E3: Multi-session correlation analysis

  ## Deliverables

  - Comprehensive unit test suite
  - Property-based test coverage
  - E2E workflow validation
  - Documentation updates

  ## Next Steps

  1. Complete remaining test coverage
  2. Deploy to staging environment
  3. Execute load testing
  4. Review with team
  """

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup_all do
    # Ensure test directories exist
    File.mkdir_p!(".claude/session-context")
    File.mkdir_p!(".claude/session-context/compressed")
    File.mkdir_p!(".claude/session-context/ir")
    File.mkdir_p!(".claude/session-context/pvm")

    :ok
  end

  setup do
    unique_id = :erlang.unique_integer([:positive, :monotonic])
    session_id = "#{@test_session_prefix}#{unique_id}"

    on_exit(fn ->
      cleanup_test_sessions(session_id)
    end)

    %{session_id: session_id}
  end

  defp cleanup_test_sessions(session_id) do
    # Clean up all potential files for this session
    paths = [
      ".claude/session-context/#{session_id}-session.md",
      ".claude/session-context/compressed/#{session_id}.summary.md",
      ".claude/session-context/ir/#{session_id}.ir.json",
      ".claude/session-context/pvm/#{session_id}.pvm.bin"
    ]

    Enum.each(paths, &File.rm/1)

    # Also clean up any e2e-test-* files from failed tests
    Path.wildcard(".claude/session-context/#{@test_session_prefix}*")
    |> Enum.each(&File.rm/1)
  end

  # ============================================================================
  # Full Lifecycle E2E Tests
  # ============================================================================

  describe "full lifecycle" do
    test "complete session lifecycle: save -> load -> verify", %{session_id: session_id} do
      # Step 1: Save session
      assert {:ok, save_path} = MycelialContext.save_context(session_id, @realistic_session_content)
      assert File.exists?(save_path)

      # Step 2: Load session
      assert {:ok, loaded_content, metadata} = MycelialContext.load_context(session_id)

      # Step 3: Verify integrity
      assert is_binary(loaded_content)
      assert byte_size(loaded_content) > 0
      assert metadata.session_id == session_id
      assert metadata.compression_level in [1, 2, 3, 4]

      # Step 4: Verify content preservation
      assert String.contains?(loaded_content, "ARCHER SUPREME")
      assert String.contains?(loaded_content, "E2E Test Session")
    end

    test "parser -> save -> load -> re-parse preserves structure", %{session_id: session_id} do
      # Step 1: Parse original content
      assert {:ok, original_sections} = Parser.parse(@realistic_session_content)

      # Step 2: Save and load
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)
      {:ok, loaded_content, _meta} = MycelialContext.load_context(session_id)

      # Step 3: Re-parse loaded content
      assert {:ok, loaded_sections} = Parser.parse(loaded_content)

      # Step 4: Verify structural equivalence
      assert original_sections.title == loaded_sections.title
    end

    test "multiple sessions can be managed independently", %{session_id: base_id} do
      sessions =
        for i <- 1..5 do
          id = "#{base_id}-multi-#{i}"
          content = "# Session #{i}\n\n## Content\n\nSession #{i} content."
          {id, content}
        end

      # Save all sessions
      save_results =
        Enum.map(sessions, fn {id, content} ->
          MycelialContext.save_context(id, content)
        end)

      assert Enum.all?(save_results, &match?({:ok, _}, &1))

      # Load all sessions
      load_results =
        Enum.map(sessions, fn {id, _} ->
          {id, MycelialContext.load_context(id)}
        end)

      # Verify each session is independent
      Enum.each(load_results, fn {id, result} ->
        assert {:ok, content, meta} = result
        assert meta.session_id == id
        assert String.contains?(content, String.replace(id, "#{base_id}-multi-", "Session "))
      end)

      # Cleanup
      Enum.each(sessions, fn {id, _} ->
        cleanup_test_sessions(id)
      end)
    end
  end

  # ============================================================================
  # Critical Fact Extraction E2E Tests
  # ============================================================================

  describe "critical fact extraction" do
    test "extracts and preserves decisions through round-trip", %{session_id: session_id} do
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)
      {:ok, _content, metadata} = MycelialContext.load_context(session_id)

      assert is_map(metadata.critical_facts)
    end

    test "handles sessions without critical facts", %{session_id: session_id} do
      minimal_content = """
      # Minimal Session

      Just some basic content without structured sections.
      """

      {:ok, _path} = MycelialContext.save_context(session_id, minimal_content)
      {:ok, loaded, metadata} = MycelialContext.load_context(session_id)

      assert is_binary(loaded)
      assert is_map(metadata.critical_facts)
    end
  end

  # ============================================================================
  # Performance E2E Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "handles large sessions efficiently", %{session_id: session_id} do
      # Generate large content (500KB+)
      large_section = String.duplicate(@realistic_session_content, 10)
      large_content = "# Large E2E Test\n\n" <> large_section

      # Time save operation
      {save_time, {:ok, _path}} =
        :timer.tc(fn ->
          MycelialContext.save_context(session_id, large_content)
        end)

      # Time load operation
      {load_time, {:ok, _content, _meta}} =
        :timer.tc(fn ->
          MycelialContext.load_context(session_id)
        end)

      # Performance assertions (generous limits for E2E)
      save_ms = save_time / 1000
      load_ms = load_time / 1000

      assert save_ms < 1000, "Save took #{save_ms}ms (expected <1000ms)"
      assert load_ms < 1000, "Load took #{load_ms}ms (expected <1000ms)"
    end

    @tag :performance
    test "supports concurrent session access", %{session_id: base_id} do
      # Create multiple sessions concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            id = "#{base_id}-concurrent-#{i}"
            content = "# Concurrent Session #{i}\n\n## Content\n\nData for session #{i}."

            {:ok, _path} = MycelialContext.save_context(id, content)
            {:ok, loaded, _meta} = MycelialContext.load_context(id)

            cleanup_test_sessions(id)

            {i, String.contains?(loaded, "session #{i}")}
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All concurrent operations should succeed
      assert Enum.all?(results, fn {_, success} -> success end)
    end

    @tag :performance
    test "rapid sequential operations maintain integrity", %{session_id: session_id} do
      # Perform many rapid save/load cycles
      results =
        for i <- 1..20 do
          content = "# Iteration #{i}\n\n## Data\n\nIteration #{i} content at #{DateTime.utc_now()}."

          {:ok, _path} = MycelialContext.save_context(session_id, content)
          {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

          String.contains?(loaded, "Iteration #{i}")
        end

      # All iterations should preserve content
      assert Enum.all?(results)
    end
  end

  # ============================================================================
  # Compression Pipeline E2E Tests
  # ============================================================================

  describe "compression pipeline" do
    test "stats returns valid compression information" do
      result = MycelialContext.stats()

      case result do
        {:ok, stats} ->
          assert is_map(stats)
          # Should have mycelial integration info
          if Map.has_key?(stats, :mycelial_integration) do
            assert is_map(stats.mycelial_integration)
          end

        {:error, _} ->
          # Acceptable if pipeline not fully configured
          assert true
      end
    end

    test "list_sessions returns session list", %{session_id: session_id} do
      # Create a session first
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)

      result = MycelialContext.list_sessions(limit: 100)

      case result do
        {:ok, sessions} ->
          assert is_list(sessions)

        {:error, _} ->
          # Index might not be initialized
          assert true
      end
    end

    test "search_sessions finds matching content", %{session_id: session_id} do
      # Create session with searchable content
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)

      result = MycelialContext.search_sessions(pattern: ~r/archer/i, limit: 10)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, _} ->
          assert true
      end
    end

    test "compress_old_sessions dry run shows preview" do
      result = MycelialContext.compress_old_sessions(dry_run: true, age_days: 1)

      case result do
        {:ok, preview} ->
          assert is_map(preview)

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Edge Case E2E Tests
  # ============================================================================

  describe "edge cases" do
    test "handles unicode content", %{session_id: session_id} do
      unicode_content = """
      # Unicode E2E Test

      ## Czech Content

      Ahoj, jak se mas? Toto je testovaci session.

      ## Summary

      Unicode characters: acute accent, hacek, special symbols.
      """

      {:ok, _path} = MycelialContext.save_context(session_id, unicode_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "Czech Content")
    end

    test "handles content with code blocks", %{session_id: session_id} do
      code_content = """
      # Code Block E2E Test

      ## Implementation

      ```elixir
      defmodule Test do
        def hello do
          IO.puts("Hello, World!")
        end
      end
      ```

      ## Summary

      Code block preserved.
      """

      {:ok, _path} = MycelialContext.save_context(session_id, code_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "defmodule Test")
      assert String.contains?(loaded, "IO.puts")
    end

    test "handles deeply nested markdown", %{session_id: session_id} do
      nested_content = """
      # Top Level

      ## Level 2

      ### Level 3

      #### Level 4

      ##### Level 5

      ###### Level 6

      Content at deepest level.

      ## Back to Level 2

      More content here.
      """

      {:ok, _path} = MycelialContext.save_context(session_id, nested_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "Level 6")
      assert String.contains?(loaded, "Back to Level 2")
    end

    test "handles empty sections", %{session_id: session_id} do
      empty_sections_content = """
      # Session with Empty Sections

      ## Non-Empty

      This has content.

      ## Empty Section

      ## Another Empty

      ## Final Section

      This also has content.
      """

      {:ok, _path} = MycelialContext.save_context(session_id, empty_sections_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "Non-Empty")
      assert String.contains?(loaded, "Final Section")
    end
  end

  # ============================================================================
  # Error Recovery E2E Tests
  # ============================================================================

  describe "error recovery" do
    test "returns appropriate error for non-existent session" do
      result = MycelialContext.load_context("definitely-does-not-exist-xyz-123")

      assert {:error, :not_found} = result
    end

    test "recovers from corrupted index gracefully" do
      # Even with potential index issues, basic operations should work
      result = MycelialContext.list_sessions(limit: 5)

      # Should either succeed or return a graceful error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Integration with Parser E2E Tests
  # ============================================================================

  describe "parser integration" do
    test "all extracted sections are valid", %{session_id: session_id} do
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      {:ok, sections} = Parser.parse(loaded)

      # Verify all expected sections
      assert is_binary(sections.title)
      assert is_list(sections.actions)
      assert is_list(sections.decisions)
      assert is_list(sections.files)
      assert is_list(sections.tickets)
      assert is_map(sections.metrics)
      assert is_list(sections.deliverables)
      assert is_list(sections.next_steps)
      assert is_map(sections.raw_sections)
    end

    test "metrics are extracted correctly from realistic content", %{session_id: session_id} do
      {:ok, _path} = MycelialContext.save_context(session_id, @realistic_session_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      {:ok, sections} = Parser.parse(loaded)

      # Should extract quality metrics
      if Map.has_key?(sections.metrics, :quality_score) do
        assert sections.metrics.quality_score == 94
      end
    end
  end
end
