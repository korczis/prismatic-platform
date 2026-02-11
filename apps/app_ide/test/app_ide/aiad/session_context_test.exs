defmodule AppIde.AIAD.SessionContextTest do
  use ExUnit.Case, async: true

  alias AppIde.AIAD.SessionContext

  @fixture_root Path.join([
                  System.tmp_dir!(),
                  "app_ide_session_ctx_test_#{:rand.uniform(100_000)}"
                ])

  setup do
    session_dir = Path.join(@fixture_root, ".claude/session-context")
    File.mkdir_p!(session_dir)

    # Create sample session files with different timestamps
    File.write!(
      Path.join(session_dir, "2026-02-09-feature-work-session.md"),
      """
      # Feature Work Session

      ## Objectives

      Implement feature X.

      ## Actions

      - Created module A
      - Updated module B
      """
    )

    File.write!(
      Path.join(session_dir, "2026-02-10-bug-fix-session.md"),
      """
      # Bug Fix Session

      ## Objectives

      Fix critical bug in module C.

      ## Actions

      - Identified root cause
      - Applied fix
      - Added regression test
      """
    )

    File.write!(
      Path.join(session_dir, "2026-02-11-refactor-session.md"),
      """
      # Refactor Session

      ## Objectives

      Refactor module D for performance.

      ## Actions

      - Profiled hot paths
      - Optimized queries
      """
    )

    # Also create a README that should appear
    File.write!(
      Path.join(session_dir, "README.md"),
      "# Session Context Directory\n\nStores session context files.\n"
    )

    on_exit(fn ->
      File.rm_rf!(@fixture_root)
    end)

    :ok
  end

  describe "list_all/1" do
    test "lists all session files sorted by modification time" do
      sessions = SessionContext.list_all(@fixture_root)

      assert length(sessions) >= 4
      assert Enum.all?(sessions, &is_map/1)
      assert Enum.all?(sessions, &Map.has_key?(&1, :name))
      assert Enum.all?(sessions, &Map.has_key?(&1, :path))
      assert Enum.all?(sessions, &Map.has_key?(&1, :size))
      assert Enum.all?(sessions, &Map.has_key?(&1, :modified_at))
      assert Enum.all?(sessions, &Map.has_key?(&1, :preview))
    end

    test "returns empty list for non-existent directory" do
      sessions = SessionContext.list_all("/non/existent/path")
      assert sessions == []
    end
  end

  describe "list_recent/2" do
    test "returns N most recent sessions" do
      sessions = SessionContext.list_recent(2, @fixture_root)
      assert length(sessions) <= 2
    end

    test "returns all sessions when count exceeds total" do
      sessions = SessionContext.list_recent(100, @fixture_root)
      assert length(sessions) >= 4
    end
  end

  describe "load/2" do
    test "loads session content by name" do
      {:ok, content} =
        SessionContext.load("2026-02-11-refactor-session", @fixture_root)

      assert content =~ "Refactor Session"
      assert content =~ "Profiled hot paths"
    end

    test "returns error for non-existent session" do
      {:error, reason} = SessionContext.load("non-existent-session", @fixture_root)
      assert reason == :enoent
    end
  end

  describe "save/3" do
    test "saves session content with date prefix" do
      content = """
      # Test Save Session

      ## Objectives

      Test saving session context.
      """

      {:ok, path} = SessionContext.save("test-save", content, @fixture_root)

      assert File.exists?(path)
      assert String.contains?(path, "test-save-session.md")

      {:ok, saved_content} = File.read(path)
      assert saved_content == content
    end

    test "sanitizes filename" do
      {:ok, path} =
        SessionContext.save(
          "This Has Spaces & Special!Chars",
          "content",
          @fixture_root
        )

      filename = Path.basename(path)
      refute String.contains?(filename, " ")
      refute String.contains?(filename, "&")
      refute String.contains?(filename, "!")
      assert String.contains?(filename, "this-has-spaces")
    end

    test "creates directory if it does not exist" do
      empty_root = Path.join(System.tmp_dir!(), "empty_session_#{:rand.uniform(100_000)}")

      {:ok, path} = SessionContext.save("test", "content", empty_root)
      assert File.exists?(path)

      File.rm_rf!(empty_root)
    end
  end

  describe "latest/1" do
    test "returns the latest session" do
      {:ok, session} = SessionContext.latest(@fixture_root)

      assert is_map(session)
      assert Map.has_key?(session, :name)
      assert Map.has_key?(session, :path)
    end

    test "returns error when no sessions exist" do
      empty_root = Path.join(System.tmp_dir!(), "no_sessions_#{:rand.uniform(100_000)}")
      File.mkdir_p!(Path.join(empty_root, ".claude/session-context"))

      assert {:error, :no_sessions} = SessionContext.latest(empty_root)

      File.rm_rf!(empty_root)
    end
  end

  describe "search/2" do
    test "finds sessions by name" do
      results = SessionContext.search("bug-fix", @fixture_root)

      assert length(results) >= 1
      assert Enum.any?(results, &String.contains?(&1.name, "bug-fix"))
    end

    test "finds sessions by content preview" do
      results = SessionContext.search("regression", @fixture_root)

      assert length(results) >= 1
    end

    test "case-insensitive search" do
      lower_results = SessionContext.search("refactor", @fixture_root)
      upper_results = SessionContext.search("REFACTOR", @fixture_root)

      assert length(lower_results) == length(upper_results)
    end

    test "returns empty list for no matches" do
      results = SessionContext.search("zzz_nonexistent_xyz", @fixture_root)
      assert results == []
    end
  end
end
