# TACH:EXEMPT - Tests for enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.NllbTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Nllb

  @tmp_dir "test/tmp/nllb_test"

  setup do
    File.rm_rf!(@tmp_dir)
    File.mkdir_p!(@tmp_dir)

    on_exit(fn -> File.rm_rf!(@tmp_dir) end)

    :ok
  end

  describe "check/2" do
    test "passes for file with no links" do
      md_path = Path.join(@tmp_dir, "clean.md")
      File.write!(md_path, "# Title\n\nNo links here.\n")

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "passes for file with valid internal links" do
      target_path = Path.join(@tmp_dir, "target.md")
      File.write!(target_path, "# Target\n")

      md_path = Path.join(@tmp_dir, "source.md")
      File.write!(md_path, "# Source\n\nSee [target](target.md) for details.\n")

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "flags broken internal link" do
      md_path = Path.join(@tmp_dir, "broken.md")
      File.write!(md_path, "# Broken\n\nSee [missing](nonexistent.md) file.\n")

      violations = check_single_file(md_path)
      assert length(violations) == 1

      [violation] = violations
      assert violation.check == "BROKEN_LINK"
      assert violation.pillar == :nllb
      assert violation.line == 3
      assert violation.file == md_path
      assert String.contains?(violation.message, "nonexistent.md")
    end

    test "ignores external URLs" do
      md_path = Path.join(@tmp_dir, "external.md")

      content = """
      # External Links

      - [Google](https://google.com)
      - [HTTP](http://example.com)
      - [Email](mailto:user@example.com)
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "skips file with NLLB:EXEMPT marker" do
      md_path = Path.join(@tmp_dir, "exempt.md")

      content = """
      # NLLB:EXEMPT
      # Exempt File

      See [missing](nonexistent.md) file.
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "ignores anchor-only links" do
      md_path = Path.join(@tmp_dir, "anchors.md")

      content = """
      # Anchors

      See [section](#some-section) below.
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "ignores absolute path links (web routes)" do
      md_path = Path.join(@tmp_dir, "routes.md")

      content = """
      # Routes

      Visit [developers](/developers/) and [architecture](/architecture/).
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "resolves Zola section index (foo.md → foo/_index.md)" do
      # Set up: a section directory with _index.md, linked from sibling _index
      section_dir = Path.join(@tmp_dir, "medical-monitoring")
      File.mkdir_p!(section_dir)
      File.write!(Path.join(section_dir, "_index.md"), "# Medical Monitoring\n")

      md_path = Path.join(@tmp_dir, "_index.md")

      content = """
      # Applications

      See [medical](medical-monitoring.md) for details.
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "still flags genuine broken links (no .md, no section dir)" do
      md_path = Path.join(@tmp_dir, "_index.md")

      content = """
      # Index

      See [missing](nonexistent.md) for details.
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert length(violations) == 1
    end

    test "ignores Zola content-root @/ syntax (delegates to zola check)" do
      md_path = Path.join(@tmp_dir, "zola.md")

      content = """
      # Zola Promo Page

      See [glossary](@/glossary/epistemic-framework.md) and
      [arch](@/architecture/overview.md) for details.
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "strips anchor from link before resolving" do
      target_path = Path.join(@tmp_dir, "page.md")
      File.write!(target_path, "# Page\n\n## Section\n")

      md_path = Path.join(@tmp_dir, "linker.md")
      File.write!(md_path, "See [section](page.md#section) here.\n")

      violations = check_single_file(md_path)
      assert violations == []
    end

    test "flags multiple broken links in one file" do
      md_path = Path.join(@tmp_dir, "multi.md")

      content = """
      # Multi

      - [a](missing_a.md)
      - [b](missing_b.md)
      """

      File.write!(md_path, content)

      violations = check_single_file(md_path)
      assert length(violations) == 2
    end
  end

  describe "extract_internal_links/1" do
    test "extracts relative file links" do
      content = "[docs](./README.md) and [agents](AGENTS.md)"
      links = Nllb.extract_internal_links(content)

      assert length(links) == 2
      assert {1, "docs", "./README.md"} in links
      assert {1, "agents", "AGENTS.md"} in links
    end

    test "skips http/https/mailto links" do
      content = "[a](https://x.com) [b](http://y.com) [c](mailto:z@z.com)"
      links = Nllb.extract_internal_links(content)
      assert links == []
    end

    test "skips pure anchor links" do
      content = "[section](#heading)"
      links = Nllb.extract_internal_links(content)
      assert links == []
    end

    test "skips absolute paths (web routes)" do
      content = "[dev portal](/developers/) and [arch](/architecture/)"
      links = Nllb.extract_internal_links(content)
      assert links == []
    end

    test "skips Zola content-root paths (@/...)" do
      content = "[glossary](@/glossary/foo.md) and [arch](@/architecture/x.md)"
      links = Nllb.extract_internal_links(content)
      assert links == []
    end

    test "strips anchor from file path" do
      content = "[s](file.md#anchor)"
      links = Nllb.extract_internal_links(content)
      assert [{1, "s", "file.md"}] = links
    end

    test "returns correct line numbers" do
      content = "line1\n[a](a.md)\nline3\n[b](b.md)\n"
      links = Nllb.extract_internal_links(content)

      assert {2, "a", "a.md"} in links
      assert {4, "b", "b.md"} in links
    end
  end

  describe "collect_markdown_files/2" do
    test "excludes frozen-archive and runtime-state directories in full mode" do
      # Full-mode collection must not return any path under directories that
      # are frozen by policy or runtime-only (live during sessions). Adding
      # a path here is a deliberate choice; this guard prevents regressions.
      result = Nllb.collect_markdown_files([], [])

      excluded_prefixes = [
        ".aiad/agents/backups/",
        ".claude/archive/",
        ".claude/archives/",
        ".claude/backups/",
        ".claude/modernization-2025-10-30/",
        ".claude/session-context-archive/",
        ".claude/session-context/",
        ".claude/stack-conversation/"
      ]

      for prefix <- excluded_prefixes do
        offenders = Enum.filter(result, &String.starts_with?(&1, prefix))

        assert offenders == [],
               "expected no files under #{prefix} in full-mode collection, got: #{inspect(offenders)}"
      end
    end

    test "filters .md files in scanned locations from staged files" do
      staged = [
        "README.md",
        "CLAUDE.md",
        "docs/reports/foo.md",
        ".claude/modules/bar.md",
        ".aiad/agents/baz.md",
        "apps/prismatic/lib/some.ex",
        "random/other.md"
      ]

      result = Nllb.collect_markdown_files(staged, changed: true)

      assert "README.md" in result
      assert "CLAUDE.md" in result
      assert "docs/reports/foo.md" in result
      assert ".claude/modules/bar.md" in result
      assert ".aiad/agents/baz.md" in result
      refute "apps/prismatic/lib/some.ex" in result
      refute "random/other.md" in result
    end
  end

  # Helper: directly checks a single file by simulating what check/2 does
  # but bypasses the glob/staged file collection. Mirrors the Zola-section
  # resolution behaviour of check_file/1: a target `foo.md` resolves if
  # either the literal path OR `foo/_index.md` exists.
  defp check_single_file(path) do
    content = File.read!(path)
    base_dir = Path.dirname(path)

    if String.contains?(content, "# NLLB:EXEMPT") do
      []
    else
      content
      |> Nllb.extract_internal_links()
      |> Enum.flat_map(fn {line_number, _text, target} ->
        resolved = Path.expand(target, base_dir)

        if link_resolves?(resolved) do
          []
        else
          [
            %{
              file: path,
              check: "BROKEN_LINK",
              message: "Link target '#{target}' does not exist (resolved to #{resolved}).",
              pillar: :nllb,
              line: line_number
            }
          ]
        end
      end)
    end
  end

  defp link_resolves?(resolved) do
    File.exists?(resolved) or
      (String.ends_with?(resolved, ".md") and
         File.exists?(Path.join(Path.rootname(resolved), "_index.md")))
  end
end
