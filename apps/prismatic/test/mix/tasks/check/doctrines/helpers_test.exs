# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Helpers

  @moduletag :unit

  doctest Helpers, only: [line_scoped_skip?: 3, excluded?: 1]

  describe "line_scoped_skip?/3" do
    test "false on empty line list" do
      refute Helpers.line_scoped_skip?([], 1, "# ZERO:BARE_RESCUE_OK")
    end

    test "false on negative line number" do
      refute Helpers.line_scoped_skip?(["foo"], -1, "# ZERO:BARE_RESCUE_OK")
    end

    test "matches marker on the same line as the violation" do
      lines = ["a", "rescue _ -> :ok # ZERO:BARE_RESCUE_OK", "b"]
      assert Helpers.line_scoped_skip?(lines, 2, "# ZERO:BARE_RESCUE_OK")
    end

    test "matches marker up to 3 lines after the violation (multi-line rescue)" do
      lines = ["rescue", "  # ZERO:BARE_RESCUE_OK", "  _ -> :ok"]
      assert Helpers.line_scoped_skip?(lines, 1, "# ZERO:BARE_RESCUE_OK")
    end

    test "does not match marker more than 3 lines away" do
      lines = ["# ZERO:BARE_RESCUE_OK"] ++ List.duplicate("body", 5) ++ ["rescue _ -> :ok"]
      # marker at line 1, violation at line 7 → distance 6 → no match
      refute Helpers.line_scoped_skip?(lines, 7, "# ZERO:BARE_RESCUE_OK")
    end
  end

  # 🇨🇿 Tohle je aritmetika, kvůli které vznikl `scannable_lines/2`: v --changed
  # režimu se dřív skenoval proud jen s přidanými řádky, číslovaný od jedničky,
  # takže hlášená pozice ani dohled na sousední řádek neodpovídaly souboru.
  describe "parse_added_line_numbers/1" do
    test "records added lines at their position in the new file" do
      diff = """
      diff --git a/foo.ex b/foo.ex
      --- a/foo.ex
      +++ b/foo.ex
      @@ -10,0 +11,2 @@
      +added at eleven
      +added at twelve
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([11, 12])
    end

    test "tracks positions across several hunks" do
      diff = """
      +++ b/foo.ex
      @@ -1,0 +2,1 @@
      +second line
      @@ -40,0 +100,2 @@
      +line one hundred
      +line one hundred and one
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([2, 100, 101])
    end

    test "removals do not advance the new-file counter" do
      diff = """
      +++ b/foo.ex
      @@ -5,3 +5,2 @@
      -gone
      -also gone
      +replacement
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([5])
    end

    test "context lines advance the counter" do
      diff = """
      +++ b/foo.ex
      @@ -1,3 +1,4 @@
       context
       more context
      +added at four
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([3])
    end

    test "the +++ header is not counted as an added line" do
      diff = """
      --- a/foo.ex
      +++ b/foo.ex
      @@ -1,0 +1,1 @@
      +only real addition
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([1])
    end

    test "a diff without hunks means there is nothing staged to narrow by" do
      assert Helpers.parse_added_line_numbers("") == nil
      assert Helpers.parse_added_line_numbers("diff --git a/foo.ex b/foo.ex\n") == nil
    end

    test "a single-line hunk header without a count is handled" do
      diff = """
      +++ b/foo.ex
      @@ -7 +7 @@
      +replaced line seven
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([7])
    end

    test "an added line whose content starts with ++ is not mistaken for a header" do
      # `+++ b/path` only appears in the preamble, before any hunk. Once a hunk
      # has started, `+++i;` is an added line beginning with `++` — dropping it
      # as a header would shift every position after it.
      diff = """
      --- a/foo.c
      +++ b/foo.c
      @@ -1,0 +1,3 @@
      +int i = 0;
      +++i;
      +return i;
      """

      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([1, 2, 3])
    end

    test "the no-newline marker annotates a line rather than being one" do
      diff = """
      +++ b/foo.ex
      @@ -1,1 +1,2 @@
      -old last line
      \\ No newline at end of file
      +new line one
      +new line two
      """

      # Counting the marker would push both additions down to 2 and 3.
      assert Helpers.parse_added_line_numbers(diff) == MapSet.new([1, 2])
    end
  end

  # #2117: "/tmp/" was an excluded segment matched anywhere in the path. System.tmp_dir!()
  # is /tmp on Linux, so a pillar test that wrote its fixture there had the fixture dropped by
  # lib_files_only/1 and passed every `:ok` assertion on zero scanned files.
  describe "excluded?/1 and the /tmp/ segment (#2117)" do
    test "a repository-local tmp dir on a relative path is still excluded" do
      path = "apps/x/tmp/y/lib/z.ex"

      assert Helpers.excluded?(path)
      assert Helpers.lib_files_only([path]) == []
    end

    # Fixed absolute paths, none under the current directory: whether a scratch dir is
    # excluded must not depend on the cwd, which is the app dir under an app-level mix test.
    test "a repository-local tmp dir on an absolute path is still excluded, whatever the cwd" do
      for path <- [
            "/srv/repo/apps/x/tmp/y/lib/z.ex",
            "/srv/repo/apps/prismatic/tmp/y/lib/z.ex",
            "/tmp/build/repo/apps/x/tmp/y/lib/z.ex",
            Path.join(System.tmp_dir!(), "build/repo/apps/x/tmp/y/lib/z.ex")
          ] do
        assert Helpers.excluded?(path), "#{path} must stay excluded"
        assert Helpers.lib_files_only([path]) == []
      end
    end

    test "an absolute path under the system temp dir is kept" do
      for path <- [
            "/tmp/abc/lib/z.ex",
            "/private/tmp/abc/lib/z.ex",
            "/var/folders/ab/cd/T/abc/lib/z.ex",
            Path.join(System.tmp_dir!(), "abc/lib/z.ex")
          ] do
        refute Helpers.excluded?(path), "#{path} must not be excluded"
        assert Helpers.lib_files_only([path]) == [path]
      end
    end

    test "an absolute path is still judged on the other excluded segments" do
      for path <- ["/tmp/abc/deps/x/lib/z.ex", "/tmp/abc/_build/dev/lib/z.ex"] do
        assert Helpers.excluded?(path), "#{path} must stay excluded"
      end
    end
  end
end
