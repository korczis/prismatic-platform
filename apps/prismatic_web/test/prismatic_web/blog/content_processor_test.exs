defmodule PrismaticWeb.Blog.ContentProcessorTest do
  @moduledoc """
  Tests for blog content processing: markdown rendering and glossary auto-linking.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.Blog.ContentProcessor

  describe "render/2 — escaping guarantees (earmark → mdex migration)" do
    test "raw HTML injection in markdown never reaches the output as live markup" do
      html = ContentProcessor.render("intro\n\n<script>alert(1)</script>\n\ntail", [])

      refute html =~ "<script>"
      assert html =~ "intro"
      assert html =~ "tail"
    end

    test "inline event handlers in raw HTML do not survive rendering" do
      html = ContentProcessor.render(~s|<img src=x onerror="evil()">|, [])

      refute html =~ ~r/\bonerror=/
    end
  end

  describe "auto_link_glossary_terms/2" do
    test "returns content unchanged when no glossary slugs provided" do
      content = "Learn about GenServer and OTP patterns."
      assert ContentProcessor.auto_link_glossary_terms(content, []) == content
    end

    test "links a single glossary term" do
      content = "Learn about Gen Server basics."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      assert result =~ "[Gen Server](/glossary/gen-server)"
    end

    test "links capitalized term variant" do
      content = "The Otp framework is powerful."
      result = ContentProcessor.auto_link_glossary_terms(content, ["otp"])
      assert result =~ "[Otp](/glossary/otp)"
    end

    test "links uppercase acronym terms" do
      content = "Use ETS for caching."
      result = ContentProcessor.auto_link_glossary_terms(content, ["ets"])
      assert result =~ "[ETS](/glossary/ets)"
    end

    test "links only the first occurrence of each term" do
      content = "Gen Server is great. Another Gen Server example."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      link_count = length(Regex.scan(~r{\[Gen Server\]\(/glossary/gen-server\)}, result))
      assert link_count == 1
    end

    test "does not link terms inside code blocks" do
      content = """
      Regular Gen Server text.

      ```elixir
      GenServer.start_link(__MODULE__, [])
      ```

      More text.
      """

      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      refute result =~ "```elixir\n[Gen Server]"
    end

    test "does not link terms inside headings" do
      content = "## Gen Server Overview\n\nGen Server is a behaviour."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      assert result =~ "## Gen Server Overview"
    end

    test "does not link terms already inside markdown links" do
      content = "See [Gen Server docs](https://example.com) for details."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      refute result =~ "[[Gen Server]"
    end

    test "does not link terms inside inline code" do
      content = "Use `Gen Server` for state management."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      assert result =~ "`Gen Server`"
    end

    test "handles multiple different glossary terms" do
      content = "Use Gen Server with a Supervisor tree."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server", "supervisor"])
      assert result =~ "[Gen Server](/glossary/gen-server)"
      assert result =~ "[Supervisor](/glossary/supervisor)"
    end

    test "handles empty content" do
      assert ContentProcessor.auto_link_glossary_terms("", ["otp"]) == ""
    end

    test "handles content with no matching terms" do
      content = "This has nothing to link."
      assert ContentProcessor.auto_link_glossary_terms(content, ["genserver"]) == content
    end

    test "preserves table separator lines" do
      content = "| Header |\n|--------|\n| Gen Server |"
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      assert result =~ "|--------|"
    end

    test "preserves horizontal rules" do
      content = "Before\n---\nAfter Gen Server."
      result = ContentProcessor.auto_link_glossary_terms(content, ["gen-server"])
      assert result =~ "\n---\n"
    end
  end

  describe "render/2" do
    test "renders headings to HTML" do
      html = ContentProcessor.render("## Hello World\n\nParagraph.", [])
      assert html =~ "<h2"
      assert html =~ "Hello World"
    end

    test "renders bold and italic" do
      html = ContentProcessor.render("This is **bold** and *italic* text.", [])
      assert html =~ "<strong>bold</strong>"
      assert html =~ "<em>italic</em>"
    end

    test "renders code blocks" do
      html = ContentProcessor.render("```elixir\ndefmodule Foo do\nend\n```", [])
      assert html =~ "defmodule"
      assert html =~ "elixir"
    end

    test "renders tables" do
      content = "| Name | Value |\n|------|-------|\n| foo  | bar   |"
      html = ContentProcessor.render(content, [])
      assert html =~ "<table"
      assert html =~ "foo"
      assert html =~ "bar"
    end

    test "renders links" do
      html = ContentProcessor.render("Visit [Example](https://example.com).", [])
      assert html =~ "href=\"https://example.com\""
      assert html =~ "Example"
    end

    test "renders blockquotes" do
      html = ContentProcessor.render("> This is a quote", [])
      assert html =~ "<blockquote"
      assert html =~ "This is a quote"
    end

    test "renders unordered lists" do
      html = ContentProcessor.render("- Item one\n- Item two", [])
      assert html =~ "<ul"
      assert html =~ "<li"
      assert html =~ "Item one"
    end

    test "renders ordered lists" do
      html = ContentProcessor.render("1. First\n2. Second", [])
      assert html =~ "<ol"
      assert html =~ "First"
    end

    test "renders inline code" do
      html = ContentProcessor.render("Use `GenServer.start_link/3` to start.", [])
      assert html =~ "<code"
      assert html =~ "GenServer.start_link/3"
    end

    test "renders images" do
      html = ContentProcessor.render("![Alt text](https://example.com/img.png)", [])
      assert html =~ "<img"
      assert html =~ "Alt text"
    end

    test "renders horizontal rules" do
      html = ContentProcessor.render("Before\n\n---\n\nAfter", [])
      assert html =~ "<hr"
    end

    test "adds heading IDs for anchors" do
      html = ContentProcessor.render("## Getting Started\n\nText.", [])
      assert html =~ ~s(id="getting-started")
    end

    test "renders with glossary auto-linking" do
      html = ContentProcessor.render("The Supervisor tree manages processes.", ["supervisor"])
      assert html =~ "href=\"/glossary/supervisor\""
      assert html =~ "Supervisor"
    end

    test "handles empty content" do
      html = ContentProcessor.render("", [])
      assert html == ""
    end
  end

  describe "render_with_toc/2" do
    test "extracts table of contents from headings" do
      content = "## Introduction\n\nSome text.\n\n## Architecture\n\nMore text."
      {html, toc} = ContentProcessor.render_with_toc(content)

      assert html =~ "Introduction"
      assert html =~ "Architecture"
      assert is_list(toc)
      assert length(toc) >= 2

      intro = Enum.find(toc, &(&1.text =~ "Introduction"))
      assert intro != nil
      assert intro.level == 2
      assert intro.id == "introduction"
    end

    test "extracts nested heading levels" do
      content = "## Section\n\n### Sub-section\n\nText."
      {_html, toc} = ContentProcessor.render_with_toc(content)

      levels = Enum.map(toc, & &1.level)
      assert 2 in levels
      assert 3 in levels
    end

    test "returns empty toc for content without headings" do
      {_html, toc} = ContentProcessor.render_with_toc("Just a paragraph.")
      assert toc == []
    end

    test "includes glossary links in rendered html" do
      {html, _toc} =
        ContentProcessor.render_with_toc("## About Supervisor\n\nSupervisor is a behaviour.", ["supervisor"])

      assert html =~ "/glossary/supervisor"
    end
  end

  describe "available_glossary_slugs/0" do
    test "returns a list" do
      result = ContentProcessor.available_glossary_slugs()
      assert is_list(result)
    end

    test "returns strings" do
      Enum.each(ContentProcessor.available_glossary_slugs(), fn slug ->
        assert is_binary(slug)
      end)
    end
  end
end
