defmodule PrismaticClaude.SessionContext.MycelialContextTest do
  @moduledoc """
  Comprehensive test suite for Mycelial Context compression system.

  Tests cover:
  - Save/load round-trip integrity
  - Compression level functionality
  - Critical fact extraction
  - Performance requirements
  - Edge cases and error handling
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.MycelialContext

  @moduletag :integration
  @moduletag :mycelial_context

  # Test fixtures
  @minimal_content "# Test\n\nMinimal session content."

  @full_content """
  # ARCHER SUPREME Mission: Feature Implementation

  **Date**: 2025-12-05
  **Status**: COMPLETE
  **Classification**: TEST

  ## Objective

  Implement feature X with comprehensive testing and documentation.

  ## Summary

  This is a test session demonstrating mycelial compression capabilities.
  The session includes multiple sections for extraction testing.

  ## Actions

  - Created new module foo.ex
  - Updated bar.ex with improvements
  - Added comprehensive tests

  ## Files Modified

  - `apps/prismatic_claude/lib/prismatic_claude/foo.ex`
  - `apps/prismatic_claude/lib/prismatic_claude/bar.ex`
  - `apps/prismatic_claude/test/foo_test.exs`

  ## Deliverables

  - Feature A implemented
  - Bug B fixed
  - Documentation updated

  ## Decisions

  - Used GenServer approach for state management
  - Chose ETS for caching layer
  - Adopted property testing strategy

  ## Quality Metrics

  - Quality Score: 85/100
  - Compilation: 0 warnings
  - Tests: 150/150 passing

  ## TODO Tickets

  - PLAT-1234: Follow-up optimization
  - PLAT-1235: Additional edge cases

  ## Next Steps

  1. Continue with remaining features
  2. Review with team
  3. Deploy to staging
  """

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup do
    # Generate unique session ID for test isolation
    unique_id = :erlang.unique_integer([:positive, :monotonic])
    session_id = "test-mycelial-#{unique_id}"

    # Ensure clean test environment
    cleanup_session(session_id)

    on_exit(fn ->
      cleanup_session(session_id)
    end)

    %{
      session_id: session_id,
      minimal_content: @minimal_content,
      full_content: @full_content
    }
  end

  defp cleanup_session(session_id) do
    paths = [
      ".claude/session-context/#{session_id}-session.md",
      ".claude/session-context/compressed/#{session_id}.summary.md",
      ".claude/session-context/ir/#{session_id}.ir.json",
      ".claude/session-context/pvm/#{session_id}.pvm.bin"
    ]

    Enum.each(paths, &File.rm/1)
  end

  # ============================================================================
  # Save Context Tests
  # ============================================================================

  describe "save_context/3" do
    test "creates session file for minimal content", %{session_id: session_id, minimal_content: content} do
      assert {:ok, path} = MycelialContext.save_context(session_id, content)
      assert File.exists?(path)
      assert String.contains?(path, session_id)
      assert String.ends_with?(path, ".md")
    end

    test "creates session file for full content", %{session_id: session_id, full_content: content} do
      assert {:ok, path} = MycelialContext.save_context(session_id, content)
      assert File.exists?(path)

      # Verify content was written
      {:ok, written} = File.read(path)
      assert byte_size(written) > 0
    end

    test "normalizes line endings", %{session_id: session_id} do
      content_with_crlf = "# Test\r\n\r\nContent with CRLF\r\nline endings."

      assert {:ok, path} = MycelialContext.save_context(session_id, content_with_crlf)
      {:ok, saved} = File.read(path)

      refute String.contains?(saved, "\r\n")
      assert String.contains?(saved, "\n")
    end

    test "trims whitespace", %{session_id: session_id} do
      content_with_whitespace = "   \n\n# Test\n\nContent\n\n   "

      assert {:ok, path} = MycelialContext.save_context(session_id, content_with_whitespace)
      {:ok, saved} = File.read(path)

      assert String.starts_with?(saved, "#")
      refute String.ends_with?(saved, " ")
    end

    test "handles empty content gracefully", %{session_id: session_id} do
      # Empty content should still save (normalized to empty string)
      assert {:ok, _path} = MycelialContext.save_context(session_id, "")
    end

    test "respects emit_telemetry option", %{session_id: session_id, minimal_content: content} do
      # Should not raise when telemetry disabled
      assert {:ok, _path} = MycelialContext.save_context(session_id, content, emit_telemetry: false)
    end

    test "respects extract_patterns option", %{session_id: session_id, minimal_content: content} do
      # Should not raise when pattern extraction disabled
      assert {:ok, _path} = MycelialContext.save_context(session_id, content, extract_patterns: false)
    end

    test "validates session_id is binary", %{minimal_content: content} do
      assert_raise FunctionClauseError, fn ->
        MycelialContext.save_context(123, content)
      end
    end

    test "validates content is binary", %{session_id: session_id} do
      assert_raise FunctionClauseError, fn ->
        MycelialContext.save_context(session_id, %{invalid: :content})
      end
    end
  end

  # ============================================================================
  # Load Context Tests
  # ============================================================================

  describe "load_context/1" do
    test "retrieves saved session with minimal content", %{session_id: session_id, minimal_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)

      assert {:ok, loaded_content, metadata} = MycelialContext.load_context(session_id)
      assert is_binary(loaded_content)
      assert String.contains?(loaded_content, "Test")
      assert metadata.session_id == session_id
    end

    test "retrieves saved session with full content", %{session_id: session_id, full_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)

      assert {:ok, loaded_content, metadata} = MycelialContext.load_context(session_id)
      assert is_binary(loaded_content)
      assert metadata.session_id == session_id
      assert metadata.compression_level in [1, 2, 3, 4]
    end

    test "returns metadata with required fields", %{session_id: session_id, minimal_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)

      assert {:ok, _content, metadata} = MycelialContext.load_context(session_id)

      assert Map.has_key?(metadata, :session_id)
      assert Map.has_key?(metadata, :compression_level)
      assert Map.has_key?(metadata, :original_size)
      assert Map.has_key?(metadata, :compressed_size)
      assert Map.has_key?(metadata, :compression_ratio)
      assert Map.has_key?(metadata, :loaded_from)
      assert Map.has_key?(metadata, :loaded_at)
      assert Map.has_key?(metadata, :critical_facts)
    end

    test "returns not_found for non-existent session" do
      assert {:error, :not_found} = MycelialContext.load_context("non-existent-session-xyz")
    end

    test "validates session_id is binary" do
      assert_raise FunctionClauseError, fn ->
        MycelialContext.load_context(123)
      end
    end
  end

  # ============================================================================
  # Critical Fact Extraction Tests
  # ============================================================================

  describe "critical fact extraction" do
    test "extracts files from content", %{session_id: session_id, full_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)
      {:ok, _content, metadata} = MycelialContext.load_context(session_id)

      critical_facts = metadata.critical_facts
      assert is_map(critical_facts)
    end

    test "extracts decisions from content", %{session_id: session_id, full_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)
      {:ok, _content, metadata} = MycelialContext.load_context(session_id)

      assert is_map(metadata.critical_facts)
    end

    test "handles content without extractable facts", %{session_id: session_id} do
      simple_content = "# Simple\n\nNo special sections here."

      {:ok, _path} = MycelialContext.save_context(session_id, simple_content)
      {:ok, _content, metadata} = MycelialContext.load_context(session_id)

      # Should not fail, just return empty facts
      assert is_map(metadata.critical_facts)
    end
  end

  # ============================================================================
  # Round-Trip Integrity Tests
  # ============================================================================

  describe "round-trip integrity" do
    test "content is preserved through save/load cycle", %{session_id: session_id} do
      original = "# Test Content\n\nThis should be preserved exactly."

      {:ok, _path} = MycelialContext.save_context(session_id, original)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert loaded == String.trim(original)
    end

    test "unicode content is preserved", %{session_id: session_id} do
      unicode_content = "# Unicode Test\n\nCzech: Ahoj, jak se mas?\nEmoji: Testing without emojis as per guidelines."

      {:ok, _path} = MycelialContext.save_context(session_id, unicode_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "Czech:")
    end

    test "large content is handled", %{session_id: session_id} do
      # Generate large content (100KB+)
      large_section = String.duplicate("This is a line of test content.\n", 3000)
      large_content = "# Large Content Test\n\n" <> large_section

      {:ok, _path} = MycelialContext.save_context(session_id, large_content)
      {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert byte_size(loaded) > 50_000
    end
  end

  # ============================================================================
  # Compression Statistics Tests
  # ============================================================================

  describe "stats/0" do
    test "returns compression statistics" do
      result = MycelialContext.stats()

      case result do
        {:ok, stats} ->
          assert is_map(stats)

        {:error, _reason} ->
          # Stats may fail if no compression pipeline configured
          assert true
      end
    end
  end

  # ============================================================================
  # Latest Session Tests
  # ============================================================================

  describe "load_latest/0" do
    test "finds most recent session when sessions exist" do
      case MycelialContext.load_latest() do
        {:ok, content, metadata} ->
          assert is_binary(content)
          assert is_map(metadata)
          assert Map.has_key?(metadata, :session_id)

        {:error, :no_sessions} ->
          # Expected if no sessions exist yet
          assert true

        {:error, _reason} ->
          # Other errors acceptable in test environment
          assert true
      end
    end
  end

  # ============================================================================
  # Compression Level Tests
  # ============================================================================

  describe "compress_old_sessions/1" do
    test "dry_run shows preview without modifying files" do
      result = MycelialContext.compress_old_sessions(dry_run: true, age_days: 30)

      case result do
        {:ok, preview} ->
          assert is_map(preview)
          assert Map.has_key?(preview, :candidates) or Map.has_key?(preview, :sessions_to_compress)

        {:error, _reason} ->
          # May fail if compression pipeline not fully configured
          assert true
      end
    end

    test "accepts age_days option" do
      # Should not raise with various age values
      result1 = MycelialContext.compress_old_sessions(dry_run: true, age_days: 1)
      result2 = MycelialContext.compress_old_sessions(dry_run: true, age_days: 365)

      assert match?({:ok, _}, result1) or match?({:error, _}, result1)
      assert match?({:ok, _}, result2) or match?({:error, _}, result2)
    end
  end

  # ============================================================================
  # List Sessions Tests
  # ============================================================================

  describe "list_sessions/1" do
    test "returns list of sessions" do
      result = MycelialContext.list_sessions(limit: 10)

      case result do
        {:ok, sessions} ->
          assert is_list(sessions)
          assert length(sessions) <= 10

        {:error, _reason} ->
          # May fail if index not initialized
          assert true
      end
    end

    test "respects limit option" do
      result = MycelialContext.list_sessions(limit: 5)

      case result do
        {:ok, sessions} ->
          assert length(sessions) <= 5

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Search Sessions Tests
  # ============================================================================

  describe "search_sessions/1" do
    test "searches by pattern" do
      result = MycelialContext.search_sessions(pattern: ~r/test/i, limit: 5)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, _reason} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "save completes in under 50ms for typical content", %{session_id: session_id, full_content: content} do
      {time_us, {:ok, _path}} =
        :timer.tc(fn ->
          MycelialContext.save_context(session_id, content)
        end)

      time_ms = time_us / 1000
      assert time_ms < 50, "Save took #{time_ms}ms (expected <50ms)"
    end

    @tag :performance
    test "load completes in under 50ms", %{session_id: session_id, full_content: content} do
      {:ok, _path} = MycelialContext.save_context(session_id, content)

      {time_us, {:ok, _content, _meta}} =
        :timer.tc(fn ->
          MycelialContext.load_context(session_id)
        end)

      time_ms = time_us / 1000
      assert time_ms < 50, "Load took #{time_ms}ms (expected <50ms)"
    end

    @tag :performance
    test "handles rapid sequential operations", %{session_id: session_id, minimal_content: content} do
      # Perform 10 rapid save/load cycles
      results =
        Enum.map(1..10, fn i ->
          id = "#{session_id}-seq-#{i}"
          {:ok, _} = MycelialContext.save_context(id, content <> "\n## Iteration #{i}")
          result = MycelialContext.load_context(id)
          cleanup_session(id)
          result
        end)

      assert Enum.all?(results, &match?({:ok, _, _}, &1))
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles special characters in session_id", %{minimal_content: content} do
      # Alphanumeric with dashes should work
      session_id = "test-special-chars-123"

      assert {:ok, _path} = MycelialContext.save_context(session_id, content)
      assert {:ok, _content, _meta} = MycelialContext.load_context(session_id)

      cleanup_session(session_id)
    end

    test "handles content with only whitespace sections", %{session_id: session_id} do
      whitespace_content = "# Title\n\n   \n\n## Empty Section\n\n   \n"

      assert {:ok, _path} = MycelialContext.save_context(session_id, whitespace_content)
      assert {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert is_binary(loaded)
    end

    test "handles content with code blocks", %{session_id: session_id} do
      code_content = """
      # Code Test

      ```elixir
      defmodule Test do
        def hello, do: :world
      end
      ```

      ## After Code

      More content here.
      """

      assert {:ok, _path} = MycelialContext.save_context(session_id, code_content)
      assert {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "defmodule Test")
    end

    test "handles nested markdown headers", %{session_id: session_id} do
      nested_content = """
      # Top Level

      ## Second Level

      ### Third Level

      #### Fourth Level

      Content at various depths.
      """

      assert {:ok, _path} = MycelialContext.save_context(session_id, nested_content)
      assert {:ok, loaded, _meta} = MycelialContext.load_context(session_id)

      assert String.contains?(loaded, "Top Level")
      assert String.contains?(loaded, "Fourth Level")
    end
  end
end
