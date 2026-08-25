defmodule Knowledge.Extractor.MarkdownTest do
  use ExUnit.Case, async: false

  alias Knowledge.Extractor.Markdown

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp_dir} do
    File.mkdir_p!(Path.join(tmp_dir, "docs/adrs"))
    {:ok, root: tmp_dir}
  end

  defp write(root, relative_path, content) do
    full = Path.join(root, relative_path)
    File.mkdir_p!(Path.dirname(full))
    File.write!(full, content)
  end

  describe "extract/3" do
    test "extracts title, headings, status, links from a real-shaped ADR", %{root: root} do
      write(root, "docs/adrs/adr-0001-foo.md", """
      # ADR-0001: Foo Decision

      **Status:** Accepted
      **Supersedes:** ADR-0000

      ## Context

      See [Bar](../guides/bar.md) for background.

      ```elixir
      # [FakeLink](not-a-real-link.md) inside a fence must NOT be extracted
      ```
      """)

      assert {:ok, [node], edges} = Markdown.extract(root, "docs/adrs/adr-0001-foo.md", [])

      assert node.id == "doc:docs/adrs/adr-0001-foo.md"
      assert node.title == "ADR-0001: Foo Decision"
      assert node.kind == :adr
      assert node.status == :accepted
      assert node.outgoing_links == [{:md, "../guides/bar.md"}]
      assert {1, "ADR-0001: Foo Decision"} in node.headings

      assert [edge] = Enum.filter(edges, &(&1.type == :supersedes))
      assert edge.to == "adr:0000"
    end

    test "does not extract links from inside fenced code blocks", %{root: root} do
      write(root, "docs/x.md", """
      # X

      [Real](real.md)

      ```
      [Fake](fake.md)
      ```
      """)

      assert {:ok, [node], _edges} = Markdown.extract(root, "docs/x.md", [])
      assert node.outgoing_links == [{:md, "real.md"}]
    end

    test "records ADR filename/title number mismatch as metadata, not a fabricated fix", %{
      root: root
    } do
      write(root, "docs/adrs/ADR-0088-drift.md", """
      # ADR-0003: Drifted Title

      **Status:** Accepted
      """)

      assert {:ok, [node], _edges} = Markdown.extract(root, "docs/adrs/ADR-0088-drift.md", [])

      assert node.metadata.adr_filename_number == 88
      assert node.metadata.adr_title_number == 3
      assert node.metadata.adr_number_mismatch == true
    end

    test "malformed YAML frontmatter is surfaced in node metadata, not silently dropped", %{
      root: root
    } do
      write(root, "docs/malformed.md", """
      ---
      title: [unterminated
      ---
      # Fallback Title

      Body.
      """)

      assert {:ok, [node], _edges} = Markdown.extract(root, "docs/malformed.md", [])

      assert Map.has_key?(node.metadata, :frontmatter_parse_error)
      # Title still resolves via the H1 fallback — the parse failure
      # doesn't crash extraction, it's surfaced alongside a usable node.
      assert node.title == "Fallback Title"
    end

    test "falls back to filename-derived title when no H1 or frontmatter title exists", %{
      root: root
    } do
      write(root, "docs/no-heading-here.md", "Just prose, no heading.\n")

      assert {:ok, [node], _edges} = Markdown.extract(root, "docs/no-heading-here.md", [])
      assert node.title == "no heading here"
    end

    test "app README produces a belongs_to_application edge", %{root: root} do
      write(root, "apps/prismatic_web/README.md", "# Prismatic Web\n")

      assert {:ok, [node], edges} = Markdown.extract(root, "apps/prismatic_web/README.md", [])
      assert node.kind == :component_documentation

      assert [%{type: :belongs_to_application, to: "app:prismatic_web"}] = edges
    end

    test "returns an error tuple for an unreadable file instead of crashing", %{root: root} do
      assert {:error, {"docs/missing.md", :enoent}} =
               Markdown.extract(root, "docs/missing.md", [])
    end
  end
end
