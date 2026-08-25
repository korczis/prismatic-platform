defmodule Knowledge.SourceTest do
  use ExUnit.Case, async: false

  alias Knowledge.Source

  @moduletag :tmp_dir

  defp init_git_repo(root) do
    {_out, 0} = System.cmd("git", ["init", "-q"], cd: root)
    {_out, 0} = System.cmd("git", ["config", "user.email", "test@example.com"], cd: root)
    {_out, 0} = System.cmd("git", ["config", "user.name", "Test"], cd: root)
  end

  defp write_and_commit(root, relative_path, content) do
    full = Path.join(root, relative_path)
    File.mkdir_p!(Path.dirname(full))
    File.write!(full, content)
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
    {_out, 0} = System.cmd("git", ["commit", "-q", "-m", "add #{relative_path}"], cd: root)
  end

  describe "discover/1 — happy path" do
    setup %{tmp_dir: tmp_dir} do
      init_git_repo(tmp_dir)
      write_and_commit(tmp_dir, "docs/foo.md", "# Foo\n")
      write_and_commit(tmp_dir, ".claude/session-context/2026-01-01-x.md", "# X\n")
      write_and_commit(tmp_dir, "not-markdown.txt", "hello\n")
      {:ok, root: tmp_dir}
    end

    test "classifies curated-core, session-context, and excluded paths", %{root: root} do
      results = Source.discover(root)
      by_path = Map.new(results, &{&1.path, &1.class})

      assert by_path["docs/foo.md"] == :curated_core
      assert by_path[".claude/session-context/2026-01-01-x.md"] == :session_context
      refute Map.has_key?(by_path, "not-markdown.txt")
    end

    test "curated_core/1 returns only in-scope, sorted paths", %{root: root} do
      assert Source.curated_core(root) == ["docs/foo.md"]
    end

    test "session_context/1 returns only session-context paths", %{root: root} do
      assert Source.session_context(root) == [".claude/session-context/2026-01-01-x.md"]
    end
  end

  describe "discover/1 — git failure must not silently produce an empty result" do
    test "raises Knowledge.Source.GitError when run outside any git repository", %{
      tmp_dir: tmp_dir
    } do
      # Deliberately NOT a git repo (init_git_repo/1 not called) — this is
      # the exact scenario an AI review flagged: a prior implementation
      # caught git's non-zero exit and returned [], indistinguishable from
      # "this repository genuinely has zero tracked Markdown files".
      assert_raise Knowledge.Source.GitError, fn ->
        Source.discover(tmp_dir)
      end
    end

    test "the raised error carries the git exit code and output for diagnosis", %{
      tmp_dir: tmp_dir
    } do
      error =
        assert_raise Knowledge.Source.GitError, fn ->
          Source.discover(tmp_dir)
        end

      assert error.root == tmp_dir
      assert error.exit_code != 0
      assert is_binary(error.output)
    end
  end

  describe "discover/1 — git hang must not block indefinitely (AI review finding)" do
    setup %{tmp_dir: tmp_dir} do
      init_git_repo(tmp_dir)
      write_and_commit(tmp_dir, "docs/foo.md", "# Foo\n")
      {:ok, root: tmp_dir}
    end

    test "raises GitTimeoutError instead of hanging when git does not respond in time", %{
      root: root
    } do
      # A short timeout override (see Knowledge.Source's git_timeout_ms/0)
      # lets this test exercise the timeout branch without a real 30s
      # wait. PATH is overridden to a fake "git" that never exits, so the
      # underlying System.cmd genuinely never returns on its own —
      # asserting only that yield/shutdown eventually gives up, not that
      # the child process happens to finish fast.
      fake_bin_dir = Path.join(root, "fake_bin")
      File.mkdir_p!(fake_bin_dir)
      fake_git = Path.join(fake_bin_dir, "git")
      File.write!(fake_git, "#!/bin/sh\nsleep 5\n")
      File.chmod!(fake_git, 0o755)

      Application.put_env(:knowledge, :git_timeout_ms, 50)
      original_path = System.get_env("PATH")
      System.put_env("PATH", "#{fake_bin_dir}:#{original_path}")

      try do
        assert_raise Knowledge.Source.GitTimeoutError, fn ->
          Source.discover(root)
        end
      after
        Application.delete_env(:knowledge, :git_timeout_ms)
        System.put_env("PATH", original_path)
      end
    end
  end

  describe "classify/1" do
    test "garden/ submodule paths are excluded regardless of extension" do
      assert Source.classify("garden/some-repo/README.md") == :excluded
    end

    test "nested module READMEs under apps/*/lib/ are excluded (too granular for a note)" do
      assert Source.classify("apps/foo/lib/foo/bar/README.md") == :excluded
    end

    test "docs/generated/** is excluded (tool output, not source of truth)" do
      assert Source.classify("docs/generated/api/index.md") == :excluded
    end

    test ".claude/skills/** is excluded (Claude Code skill defs, not knowledge prose)" do
      assert Source.classify(".claude/skills/foo/SKILL.md") == :excluded
    end
  end
end
