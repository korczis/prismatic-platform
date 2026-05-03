defmodule Mix.Tasks.Promo.Passes.RawHtmlBlankLineTest do
  @moduledoc """
  Tests for the raw-HTML / blank-line detector + auto-fixer pass.

  Bug class: CommonMark closes an inline HTML block at the first
  blank line. Subsequent ≥4-space-indented continuation lines then
  render as an indented code block instead of HTML — silently breaking
  any interactive widget that relied on the wrapper staying open.

  See `Mix.Tasks.Promo.Passes.RawHtmlBlankLine` for the full root-cause
  writeup.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.RawHtmlBlankLine

  setup do
    tmp = Path.join(System.tmp_dir!(), "raw_html_blank_line_#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "id and name", _ do
    assert RawHtmlBlankLine.id() == :raw_html_blank_line
    assert RawHtmlBlankLine.name() == "RAW_HTML_BLANK_LINE"
  end

  test "find_html_blocks identifies a column-0 div block", _ do
    lines = [
      "Some prose.",
      "",
      "<div class=\"x\">",
      "    inner",
      "</div>",
      "",
      "More prose."
    ]

    assert RawHtmlBlankLine.find_html_blocks(lines) == [{2, 4}]
  end

  test "find_html_blocks handles nested same-tag divs", _ do
    lines = [
      "<div class=\"outer\">",
      "    <div class=\"inner\">",
      "        x",
      "    </div>",
      "</div>"
    ]

    # Inner </div> is indented (not at column 0) so it doesn't decrement
    # depth in our heuristic — only the column-0 close ends the block.
    assert RawHtmlBlankLine.find_html_blocks(lines) == [{0, 4}]
  end

  test "find_html_blocks ignores inline HTML that is not at column 0", _ do
    lines = [
      "Inline <div>nope</div> mid-prose.",
      "Plain text."
    ]

    assert RawHtmlBlankLine.find_html_blocks(lines) == []
  end

  test "process_file leaves a clean widget block alone", %{content_root: root} do
    file = Path.join(root, "ok.md")

    contents = """
    # Title

    <div class="widget" x-data="w()">
        <button>A</button>
        <button>B</button>
    </div>
    """

    File.write!(file, contents)
    {new_text, count, viols} = RawHtmlBlankLine.process_file(contents, file, root)
    assert count == 0
    assert viols == []
    assert new_text == contents
  end

  test "process_file detects + removes the bug-pattern blank line", %{content_root: root} do
    file = Path.join(root, "buggy.md")

    contents = """
    # Title

    <div class="widget" x-data="w()">
        <div class="row">
            <button>A</button>
        </div>

        <div class="row">
            <button>B</button>
        </div>
    </div>

    Trailing prose.
    """

    File.write!(file, contents)
    {new_text, count, viols} = RawHtmlBlankLine.process_file(contents, file, root)

    assert count == 1
    # process_file always reports the bug as a violation — orchestrator
    # discards it in autofix mode and surfaces it in check mode.
    assert length(viols) == 1
    refute new_text =~ "</div>\n\n    <div class=\"row\">"
    assert new_text =~ "</div>\n    <div class=\"row\">"
    # Trailing prose's blank line is OUTSIDE the block — must be preserved.
    assert new_text =~ "</div>\n\nTrailing prose."

    # End-to-end through the public API: write the fixed text and re-check.
    File.write!(file, new_text)
    assert {:ok, 0} = RawHtmlBlankLine.run([file], content_root: root, check: true)
  end

  test "process_file leaves blank lines OUTSIDE HTML blocks untouched", %{content_root: root} do
    file = Path.join(root, "outside.md")

    contents = """
    # Title

    Paragraph one.

    Paragraph two.

    <div>
        <p>x</p>
    </div>

    Paragraph three.
    """

    File.write!(file, contents)
    {new_text, count, _} = RawHtmlBlankLine.process_file(contents, file, root)
    assert count == 0
    assert new_text == contents
  end

  test "exempt marker disables the pass for that file", %{content_root: root} do
    file = Path.join(root, "exempt.md")

    contents = """
    <!-- NLLB:HTML_BLANK_OK -->

    <div>
        x

        y
    </div>
    """

    File.write!(file, contents)
    {:ok, count} = RawHtmlBlankLine.run([file], content_root: root)
    assert count == 0
    # File is unchanged
    assert File.read!(file) == contents
  end

  test "check mode reports violations without writing", %{content_root: root} do
    file = Path.join(root, "buggy_check.md")

    contents = """
    <div class="x">
        <p>a</p>

        <p>b</p>
    </div>
    """

    File.write!(file, contents)

    {:violations, viols} = RawHtmlBlankLine.run([file], content_root: root, check: true)

    assert length(viols) == 1
    [v] = viols
    assert v.pass == :raw_html_blank_line
    assert v.check == "RAW_HTML_BLANK_LINE"
    assert v.file == "buggy_check.md"
    assert v.message =~ "1 bug-prone blank line"

    # File must NOT have been modified in check mode
    assert File.read!(file) == contents
  end

  test "regression: window-of-tolerance widget pattern", %{content_root: root} do
    file = Path.join(root, "wot.md")

    # Simplified replica of the real bug from the deployed glossary page.
    contents = """
    ## Interactive: The Window

    <div class="bg-gray-800 my-8 p-6" x-data="windowOfTolerance()">
        <div class="mb-6">
            <input type="range" min="0" max="100" />
        </div>

        <div class="flex flex-wrap gap-2 mb-6">
            <button @click="arousal = 50">Optimal</button>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <svg viewBox="0 0 600 300"></svg>
        </div>
    </div>
    """

    File.write!(file, contents)

    {:violations, viols} = RawHtmlBlankLine.run([file], content_root: root, check: true)
    assert length(viols) == 1
    [v] = viols
    assert v.message =~ "2 bug-prone blank line"

    # Now run in autofix mode and re-check — must be clean.
    {:ok, fixed_count} = RawHtmlBlankLine.run([file], content_root: root)
    assert fixed_count == 2

    re_text = File.read!(file)
    refute re_text =~ "</div>\n\n    <div"
    assert {:ok, 0} = RawHtmlBlankLine.run([file], content_root: root, check: true)
  end

  test "no false positive when next line is at column 0 (new HTML block)", %{content_root: root} do
    file = Path.join(root, "two_blocks.md")

    contents = """
    <div>
        a
    </div>

    <div>
        b
    </div>
    """

    File.write!(file, contents)
    {:ok, 0} = RawHtmlBlankLine.run([file], content_root: root)
  end
end
