defmodule Mix.Tasks.GitTreesEnforcementTest do
  @moduledoc """
  Enforcement tests for Git Trees protocol.

  Verifies that:
  1. Protocol documentation exists
  2. CLAUDE.md contains enforcement section
  3. AGENTS.md contains enforcement section
  4. AIAD command spec exists
  5. Forbidden patterns are not used in lib/ directories
  """

  use ExUnit.Case, async: true

  @forbidden_patterns [
    # O(n) filesystem traversal patterns
    ~r/Path\.wildcard\s*\(/,
    ~r/File\.ls!\s*\(/,
    ~r/System\.cmd\s*\(\s*"find"/,
    ~r/System\.cmd\s*\(\s*"ls"\s*,\s*\["-R"/
  ]

  @whitelisted_paths [
    # Test files are allowed
    ~r/test\//,
    # The git_trees implementation itself
    ~r/git_trees\.ex$/,
    # Benchmark files
    ~r/benchmark\//,
    # Demo files
    ~r/demo\//,
    # Scripts (shell, not Elixir)
    ~r/scripts\//
  ]

  describe "protocol documentation" do
    test "GIT-TREES-EFFICIENCY-PROTOCOL.md exists" do
      path = Path.join([File.cwd!(), ".claude", "protocols", "GIT-TREES-EFFICIENCY-PROTOCOL.md"])
      assert File.exists?(path), "Protocol file missing: #{path}"
    end

    test "protocol contains mandatory enforcement" do
      path = Path.join([File.cwd!(), ".claude", "protocols", "GIT-TREES-EFFICIENCY-PROTOCOL.md"])
      {:ok, content} = File.read(path)

      assert content =~ "MANDATORY",
             "Protocol must contain MANDATORY enforcement"

      assert content =~ "P0",
             "Protocol must be P0 priority"

      assert content =~ "FORBIDDEN",
             "Protocol must list FORBIDDEN patterns"
    end
  end

  describe "CLAUDE.md enforcement" do
    test "CLAUDE.md contains Git Trees section" do
      path = Path.join([File.cwd!(), "CLAUDE.md"])
      {:ok, content} = File.read(path)

      assert content =~ "Git Trees",
             "CLAUDE.md must contain Git Trees section"

      assert content =~ "mix git_trees",
             "CLAUDE.md must reference mix git_trees command"
    end
  end

  describe "AGENTS.md enforcement" do
    test "AGENTS.md contains Git Trees section" do
      path = Path.join([File.cwd!(), "AGENTS.md"])
      {:ok, content} = File.read(path)

      assert content =~ "Git Trees",
             "AGENTS.md must contain Git Trees section"

      assert content =~ "ENFORCEMENT",
             "AGENTS.md must contain enforcement directive"
    end
  end

  describe "AIAD command specification" do
    test "git-trees.cmd.md exists" do
      path = Path.join([File.cwd!(), ".aiad", "commands", "git-trees.cmd.md"])
      assert File.exists?(path), "AIAD command spec missing: #{path}"
    end

    test "command spec contains proper structure" do
      path = Path.join([File.cwd!(), ".aiad", "commands", "git-trees.cmd.md"])
      {:ok, content} = File.read(path)

      assert content =~ "command-spec",
             "Command spec must contain command-spec block"

      assert content =~ "git-trees.v1",
             "Command spec must have proper ID"
    end
  end

  describe "forbidden pattern detection" do
    test "no Path.wildcard in lib/ directories (except whitelisted)" do
      violations = scan_for_forbidden_patterns()

      if violations != [] do
        violation_report =
          violations
          |> Enum.map(fn {file, line, pattern} ->
            "  #{file}:#{line} - #{pattern}"
          end)
          |> Enum.join("\n")

        flunk("""
        Found forbidden patterns in lib/ directories:
        #{violation_report}

        Use `mix git_trees` or `git ls-tree` instead.
        See: .claude/protocols/GIT-TREES-EFFICIENCY-PROTOCOL.md
        """)
      end
    end

    test "scan correctly identifies violations in test fixtures" do
      # This test verifies our scanner works
      test_content = """
      defmodule Test do
        def bad do
          Path.wildcard("**/*.ex")
        end
      end
      """

      violations = scan_content_for_patterns(test_content, "test_file.ex")
      assert length(violations) > 0, "Scanner should detect Path.wildcard"
    end

    test "scan ignores whitelisted paths" do
      # Test files should be ignored
      test_content = """
      defmodule TestHelper do
        def files, do: Path.wildcard("**/*.ex")
      end
      """

      violations = scan_content_for_patterns(test_content, "test/support/helper.ex")
      assert violations == [], "Test files should be whitelisted"
    end
  end

  describe "mix git_trees functionality" do
    test "mix git_trees command exists" do
      # Verify the task is available
      tasks = Mix.Task.load_all()
      task_names = Enum.map(tasks, & &1.task_name())

      assert "git_trees" in task_names,
             "mix git_trees task must be available"
    end

    test "mix git_trees returns valid statistics" do
      import ExUnit.CaptureIO

      output = capture_io(fn -> Mix.Tasks.GitTrees.run(["--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_integer(data["total_files"])
      assert data["total_files"] > 0
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp scan_for_forbidden_patterns do
    # Get all Elixir files in apps/*/lib using git ls-tree
    {output, 0} =
      System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", "apps/"])

    output
    |> String.split("\n")
    |> Enum.filter(&String.match?(&1, ~r/lib\/.*\.ex$/))
    |> Enum.reject(&whitelisted?/1)
    |> Enum.flat_map(&scan_file_for_patterns/1)
  end

  defp scan_file_for_patterns(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        scan_content_for_patterns(content, file_path)

      {:error, _} ->
        []
    end
  end

  defp scan_content_for_patterns(content, file_path) do
    if whitelisted?(file_path) do
      []
    else
      content
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_num} ->
        Enum.filter(@forbidden_patterns, fn pattern ->
          Regex.match?(pattern, line)
        end)
        |> Enum.map(fn pattern ->
          {file_path, line_num, inspect(pattern)}
        end)
      end)
    end
  end

  defp whitelisted?(path) do
    Enum.any?(@whitelisted_paths, &Regex.match?(&1, path))
  end
end
