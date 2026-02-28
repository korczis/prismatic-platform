defmodule Mix.Tasks.SessionContext.CompressTest do
  @moduledoc """
  Tests for Mix.Tasks.SessionContext.Compress.

  Validates the session context compression functionality including:
  - Compression of old sessions
  - Single file compression
  - Restoration from archive
  - Validation of archive integrity
  - Statistics generation
  - Edge cases and error handling
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  @moduletag :session_context

  @session_dir ".claude/session-context"
  @archive_dir ".claude/session-context-archive"

  setup do
    # Create temporary directory structure for testing
    test_dir = Path.join(System.tmp_dir!(), "session_context_test_#{:rand.uniform(1_000_000)}")
    session_dir = Path.join(test_dir, @session_dir)
    archive_dir = Path.join(test_dir, @archive_dir)

    File.mkdir_p!(session_dir)
    File.mkdir_p!(archive_dir)

    # Store original cwd
    original_cwd = File.cwd!()

    # Change to test directory
    File.cd!(test_dir)

    on_exit(fn ->
      # Restore original cwd
      File.cd!(original_cwd)
      # Cleanup test directory
      File.rm_rf!(test_dir)
    end)

    %{
      test_dir: test_dir,
      session_dir: session_dir,
      archive_dir: archive_dir
    }
  end

  describe "run/1 with --stats" do
    test "displays statistics for empty directory", %{session_dir: session_dir} do
      # Ensure empty directory
      Path.join(session_dir, "*.md")
      |> Path.wildcard()
      |> Enum.each(&File.rm!/1)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--stats"])
        end)

      assert output =~ "Session Context Statistics"
      assert output =~ "Total files:"
    end

    test "displays statistics with sessions", %{session_dir: session_dir} do
      # Create sample session files
      create_sample_session(session_dir, "2025-01-01-test-session.md", old: true)
      create_sample_session(session_dir, "2025-12-01-recent-session.md", old: false)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--stats"])
        end)

      assert output =~ "Session Context Statistics"
      assert output =~ "Total files:"
      assert output =~ "Total size:"
    end
  end

  describe "run/1 with --dry-run" do
    test "previews compression without making changes", %{session_dir: session_dir} do
      session_file = create_sample_session(session_dir, "2025-01-01-old-session.md", old: true)
      original_content = File.read!(session_file)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--dry-run", "--days", "1"])
        end)

      assert output =~ "DRY RUN"
      # File should be unchanged
      assert File.read!(session_file) == original_content
    end

    test "shows estimated savings", %{session_dir: session_dir} do
      create_sample_session(session_dir, "2025-01-01-old-session.md", old: true)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--dry-run", "--days", "1"])
        end)

      assert output =~ "Compression Preview"
      assert output =~ "Estimated savings"
    end
  end

  describe "run/1 compression" do
    test "compresses old sessions with --force", %{
      session_dir: session_dir,
      archive_dir: archive_dir
    } do
      session_file = create_sample_session(session_dir, "2025-01-01-old-session.md", old: true)
      original_size = File.stat!(session_file).size

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
        end)

      assert output =~ "Compression Summary"
      assert output =~ "Compressed:"

      # Check archive was created
      archive_file = Path.join(archive_dir, "2025-01-01-old-session.md")
      assert File.exists?(archive_file)
      assert File.stat!(archive_file).size == original_size

      # Check session file was compressed
      compressed_content = File.read!(session_file)
      assert compressed_content =~ "COMPRESSED"
      assert compressed_content =~ "session-context-archive"
    end

    test "skips recent sessions", %{session_dir: session_dir, archive_dir: archive_dir} do
      # Create a recent session (not old)
      session_file =
        create_sample_session(session_dir, "2025-12-10-recent-session.md", old: false)

      original_content = File.read!(session_file)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "7"])
        end)

      # Should report no sessions to compress
      assert output =~ "No sessions older than 7 days"

      # File should be unchanged
      assert File.read!(session_file) == original_content

      # No archive should be created
      refute File.exists?(Path.join(archive_dir, "2025-12-10-recent-session.md"))
    end

    test "excludes LATEST_SESSION.md by default", %{session_dir: session_dir} do
      latest_file = Path.join(session_dir, "LATEST_SESSION.md")
      File.write!(latest_file, "# Latest Session\n\nThis should not be compressed.")
      # Make it old
      make_file_old(latest_file)

      _output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
        end)

      # LATEST_SESSION.md should not be compressed
      refute File.read!(latest_file) =~ "COMPRESSED"
    end
  end

  describe "run/1 with --file" do
    test "compresses single file", %{session_dir: session_dir, archive_dir: archive_dir} do
      session_file =
        create_sample_session(session_dir, "2025-06-15-specific-session.md", old: false)

      original_size = File.stat!(session_file).size

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--file", session_file, "--force"])
        end)

      assert output =~ "Compression successful"

      # Check archive was created
      archive_file = Path.join(archive_dir, "2025-06-15-specific-session.md")
      assert File.exists?(archive_file)
      assert File.stat!(archive_file).size == original_size
    end

    test "reports error for non-existent file" do
      assert_raise Mix.Error, fn ->
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--file", "nonexistent.md", "--force"])
        end)
      end
    end
  end

  describe "run/1 with --restore" do
    test "restores compressed session", %{session_dir: session_dir, archive_dir: _archive_dir} do
      # Create and compress a session
      session_file =
        create_sample_session(session_dir, "2025-03-01-archived-session.md", old: true)

      original_content = File.read!(session_file)

      capture_io(fn ->
        Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
      end)

      # Session should now be compressed
      assert File.read!(session_file) =~ "COMPRESSED"

      # Restore
      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--restore", session_file])
        end)

      assert output =~ "Session restored successfully"

      # Content should be restored
      assert File.read!(session_file) == original_content
    end

    test "reports error when archive not found", %{session_dir: session_dir} do
      session_file = Path.join(session_dir, "never-archived.md")
      File.write!(session_file, "# Test")

      assert_raise Mix.Error, fn ->
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--restore", session_file])
        end)
      end
    end
  end

  describe "run/1 with --validate" do
    test "validates archive integrity", %{session_dir: session_dir, archive_dir: _archive_dir} do
      # Create and compress a session
      create_sample_session(session_dir, "2025-02-01-validated-session.md", old: true)

      capture_io(fn ->
        Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
      end)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--validate"])
        end)

      assert output =~ "Validation Results"
      assert output =~ "Valid archives:"
    end

    test "handles empty archive gracefully" do
      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--validate"])
        end)

      assert output =~ "No archives found" or output =~ "Archive directory not found"
    end
  end

  describe "run/1 with --verbose" do
    test "shows detailed progress", %{session_dir: session_dir} do
      create_sample_session(session_dir, "2025-01-15-verbose-session.md", old: true)

      output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run(["--force", "--verbose", "--days", "1"])
        end)

      assert output =~ "Compressing:"
      assert output =~ "Done"
    end
  end

  describe "run/1 with --exclude" do
    test "excludes files matching pattern", %{session_dir: session_dir} do
      # Create sessions with different patterns
      excluded =
        create_sample_session(session_dir, "2025-01-01-excluded-pattern-session.md", old: true)

      included = create_sample_session(session_dir, "2025-01-02-included-session.md", old: true)

      _output =
        capture_io(fn ->
          Mix.Tasks.SessionContext.Compress.run([
            "--force",
            "--days",
            "1",
            "--exclude",
            "excluded-pattern"
          ])
        end)

      # Excluded file should not be compressed
      refute File.read!(excluded) =~ "COMPRESSED"

      # Included file should be compressed
      assert File.read!(included) =~ "COMPRESSED"
    end
  end

  describe "compressed summary content" do
    test "includes restoration instructions", %{session_dir: session_dir} do
      create_sample_session(session_dir, "2025-01-20-restore-test.md", old: true)

      capture_io(fn ->
        Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
      end)

      session_file = Path.join(session_dir, "2025-01-20-restore-test.md")
      content = File.read!(session_file)

      assert content =~ "## Restoration"
      assert content =~ "mix session_context.compress --restore"
      assert content =~ "session-context-archive"
    end

    test "extracts key sections from original", %{session_dir: session_dir} do
      session_file = Path.join(session_dir, "2025-01-25-sections-test.md")

      File.write!(session_file, """
      # Session Title

      **Mission**: Test mission

      ## Key Achievements

      - Achievement 1
      - Achievement 2

      ## Deliverables

      - Deliverable 1
      - Deliverable 2

      ## Files Modified

      - `lib/test.ex`
      - `test/test_test.exs`

      ## Other Content

      This is other content that may be truncated.
      """)

      make_file_old(session_file)

      capture_io(fn ->
        Mix.Tasks.SessionContext.Compress.run(["--force", "--days", "1"])
      end)

      compressed_content = File.read!(session_file)

      assert compressed_content =~ "Key Achievements"
      assert compressed_content =~ "Deliverables"
      assert compressed_content =~ "Files Modified"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_sample_session(session_dir, filename, opts) do
    filepath = Path.join(session_dir, filename)

    content = """
    # #{filename}

    **Status**: ACTIVE
    **Mission**: Test session for compression testing

    ## Key Achievements

    - Created comprehensive test suite
    - Implemented compression logic
    - Added restoration capability

    ## Deliverables

    - Mix task: `mix session_context.compress`
    - Test file: `compress_test.exs`
    - Documentation updates

    ## Files Modified

    - `lib/mix/tasks/session_context/compress.ex`
    - `test/mix/tasks/session_context/compress_test.exs`

    ## Detailed Notes

    #{String.duplicate("This is detailed content that will be compressed. ", 50)}

    ## Additional Section

    #{String.duplicate("More content here to make the file larger. ", 50)}
    """

    File.write!(filepath, content)

    if Keyword.get(opts, :old, false) do
      make_file_old(filepath)
    end

    filepath
  end

  defp make_file_old(filepath) do
    # Set modification time to 30 days ago
    old_time =
      :calendar.universal_time()
      |> NaiveDateTime.from_erl!()
      |> NaiveDateTime.add(-30 * 24 * 60 * 60, :second)
      |> NaiveDateTime.to_erl()

    File.touch!(filepath, old_time)
  end
end
