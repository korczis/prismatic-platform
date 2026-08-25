defmodule Knowledge.Renderer.ObsidianTest do
  use ExUnit.Case, async: true

  alias Knowledge.{Node, Renderer.Obsidian}

  describe "build_frontmatter/1" do
    test "renders a valid YAML block with the expected fields" do
      node = %Node{
        id: "doc:docs/foo.md",
        kind: :guide,
        title: "Foo Guide",
        source: %{path: "docs/foo.md"},
        document_type: :guide,
        status: :active,
        topics: ["agents"],
        aliases: ["Foo"],
        tags: []
      }

      fm = Obsidian.build_frontmatter(node)

      assert String.starts_with?(fm, "---\n")
      assert String.ends_with?(fm, "---\n")
      assert fm =~ "title: Foo Guide"
      assert fm =~ "type: guide"
      assert fm =~ "status: active"
      assert fm =~ "source_path: docs/foo.md"
      assert fm =~ "generated_from_source: true"
    end

    test "quotes YAML scalars containing a colon" do
      node = %Node{
        id: "doc:x",
        kind: :guide,
        title: "ADR: Something",
        source: %{path: "x.md"},
        document_type: :guide,
        status: :unknown
      }

      fm = Obsidian.build_frontmatter(node)
      assert fm =~ ~s(title: "ADR: Something")
    end
  end

  describe "rewrite_links/3 — content preservation contract" do
    test "rewrites a resolved markdown link to a wikilink" do
      body = "See [Foo](docs/foo.md) for details."
      resolved = %{"docs/foo.md" => "doc:docs/foo.md"}
      titles = %{"doc:docs/foo.md" => "Foo"}

      assert Obsidian.rewrite_links(body, resolved, titles) == "See [[Foo]] for details."
    end

    test "uses the |alias form when link text differs from the target title" do
      body = "See [the foo doc](docs/foo.md) for details."
      resolved = %{"docs/foo.md" => "doc:docs/foo.md"}
      titles = %{"doc:docs/foo.md" => "Foo"}

      assert Obsidian.rewrite_links(body, resolved, titles) ==
               "See [[Foo|the foo doc]] for details."
    end

    test "never rewrites link-shaped text inside a fenced code block" do
      body = """
      [Foo](docs/foo.md)

      ```elixir
      # [Foo](docs/foo.md) must stay untouched here
      ```
      """

      resolved = %{"docs/foo.md" => "doc:docs/foo.md"}
      titles = %{"doc:docs/foo.md" => "Foo"}

      rendered = Obsidian.rewrite_links(body, resolved, titles)

      assert rendered =~ "[[Foo]]"
      assert rendered =~ "# [Foo](docs/foo.md) must stay untouched here"
    end

    test "is a byte-for-byte no-op when there are no resolved targets" do
      body = "Some prose with [a link](somewhere.md) that never resolved.\n\n```\ncode\n```\n"
      assert Obsidian.rewrite_links(body, %{}, %{}) == body
    end

    test "leaves Mermaid diagram blocks completely untouched" do
      body = """
      ```mermaid
      graph TD
        A[Foo](docs/foo.md) --> B
      ```
      """

      resolved = %{"docs/foo.md" => "doc:docs/foo.md"}
      titles = %{"doc:docs/foo.md" => "Foo"}

      assert Obsidian.rewrite_links(body, resolved, titles) == body
    end
  end
end
