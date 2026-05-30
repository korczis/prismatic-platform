defmodule PrismaticWeb.BlogComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.BlogComponents

  describe "slugify/1" do
    test "lowercases, strips punctuation, joins with dashes" do
      assert BlogComponents.slugify("Hello, World!") == "hello-world"
      assert BlogComponents.slugify("Whats-Up?") == "whats-up"
      assert BlogComponents.slugify("Multiple   Spaces") == "multiple-spaces"
    end

    test "survives unicode and strips accents gracefully" do
      # We don't transliterate — accents get stripped because they don't match
      # [a-z0-9] in the regex. That's fine for English-heavy article titles.
      assert BlogComponents.slugify("Café") == "caf"
    end
  end

  describe "extract_headings/1" do
    test "returns h2 and h3 with slugified ids" do
      md = """
      ## First Section
      Some body.
      ### Subsection A
      ## Second Section
      """

      assert BlogComponents.extract_headings(md) == [
               %{level: 2, text: "First Section", id: "first-section"},
               %{level: 3, text: "Subsection A", id: "subsection-a"},
               %{level: 2, text: "Second Section", id: "second-section"}
             ]
    end

    test "skips code-fence lines" do
      md = """
      ```
      ## not a heading
      ```
      ## real heading
      """

      assert BlogComponents.extract_headings(md) == [
               %{level: 2, text: "real heading", id: "real-heading"}
             ]
    end

    test "returns [] for non-string input" do
      assert BlogComponents.extract_headings(nil) == []
    end
  end

  describe "inject_heading_ids/1" do
    test "adds id attribute matching the slugified text" do
      html = "<h2>Hello World</h2>"
      out = BlogComponents.inject_heading_ids(html)

      assert out =~ ~s(id="hello-world")
      assert out =~ "Hello World"
      # Anchor link hidden until hover
      assert out =~ ~s(href="#hello-world")
    end

    test "handles h3 too" do
      out = BlogComponents.inject_heading_ids("<h3>Sub Heading</h3>")
      assert out =~ ~s(id="sub-heading")
    end

    test "leaves non-heading markup alone" do
      out = BlogComponents.inject_heading_ids("<p>paragraph</p>")
      assert out == "<p>paragraph</p>"
    end

    test "non-binary input passes through unchanged" do
      assert BlogComponents.inject_heading_ids(nil) == nil
    end
  end

  describe "format_category/1 and category_color/1" do
    test "formats known atoms" do
      assert BlogComponents.format_category(:engineering) == "Engineering"
      assert BlogComponents.format_category(:deep_dive) == "Deep Dive"
    end

    test "capitalizes unknown atoms" do
      assert BlogComponents.format_category(:custom_thing) == "Custom_thing"
    end

    test "returns tailwind classes for known categories" do
      assert BlogComponents.category_color(:engineering) =~ "blue"
      assert BlogComponents.category_color(:security) =~ "red"
    end

    test "falls back to gray for unknown" do
      assert BlogComponents.category_color(:nope) =~ "gray"
    end
  end

  describe "article_card/1 href (regression)" do
    # Regression: `attr :href, default: nil` populated the assign with nil,
    # so `assign_new(:href, ...)` was skipped and the card rendered
    # `href="#"` (dead link) instead of `/blog/<slug>`. All cards on /blog
    # led nowhere. Guard the SEO-friendly slug URL is emitted when no href
    # override is passed.
    test "derives /blog/<slug> when no href override is given" do
      html =
        render_component(&BlogComponents.article_card/1, article: sample_article())

      assert html =~ ~s(href="/blog/my-test-article")
      refute html =~ ~s(href="#")
    end

    test "honors an explicit href override" do
      html =
        render_component(&BlogComponents.article_card/1,
          article: sample_article(),
          href: "/custom/path"
        )

      assert html =~ ~s(href="/custom/path")
    end
  end

  defp sample_article do
    %{
      slug: "my-test-article",
      title: "My Test Article",
      summary: "A short summary.",
      category: :engineering,
      tags: ["elixir", "phoenix"],
      featured: false,
      author: "Test Author",
      reading_time_min: 5,
      published_at: ~D[2026-05-30]
    }
  end
end
