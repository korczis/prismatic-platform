defmodule PrismaticWeb.DD.Cases.Helpers.MarkdownRendererTest do
  @moduledoc """
  XSS-safe markdown rendering. Locks down the security guarantees of
  `render_markdown_safe/1` so future refactors cannot weaken the
  sanitization layer without test failure.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Cases.Helpers.MarkdownRenderer

  describe "render_markdown/1 — pure HTML output" do
    test "nil → empty string" do
      assert MarkdownRenderer.render_markdown(nil) == ""
    end

    test "empty string → empty string" do
      assert MarkdownRenderer.render_markdown("") == ""
    end

    test "headings produce h1/h2 tags" do
      out1 = MarkdownRenderer.render_markdown("# Hello")
      assert out1 =~ "<h1>"
      assert out1 =~ "Hello"

      out2 = MarkdownRenderer.render_markdown("## Sub")
      assert out2 =~ "<h2>"
      assert out2 =~ "Sub"
    end

    test "code blocks produce <pre><code> with language- prefix" do
      out = MarkdownRenderer.render_markdown("```elixir\n:ok\n```")
      assert out =~ "<pre>"
      assert out =~ "language-elixir"
    end
  end

  describe "render_markdown_safe/1 — sanitization" do
    test "<script> blocks (in raw HTML markdown) are stripped after Earmark passes them through" do
      # When Earmark sees inline HTML it can pass it through; the second-pass
      # sanitizer removes the script tag entirely.
      input = "<div><script>alert(1)</script></div>"
      out = MarkdownRenderer.render_markdown_safe(input) |> Phoenix.HTML.safe_to_string()
      refute out =~ "<script"
    end

    test "<iframe> blocks are stripped" do
      input = "<div><iframe src=\"evil.com\"></iframe></div>"
      out = MarkdownRenderer.render_markdown_safe(input) |> Phoenix.HTML.safe_to_string()
      refute out =~ "<iframe"
    end

    test "<style> blocks are stripped" do
      input = "<div><style>body { display: none }</style></div>"
      out = MarkdownRenderer.render_markdown_safe(input) |> Phoenix.HTML.safe_to_string()
      refute out =~ "<style"
    end

    test "on*= attributes are neutralised to data-blocked=" do
      input = ~s|<a href="x" onclick="evil()">x</a>|
      out = MarkdownRenderer.render_markdown_safe(input) |> Phoenix.HTML.safe_to_string()
      refute out =~ ~r/\bonclick=/
      assert out =~ "data-blocked="
    end

    test "nil and empty input still return safe values" do
      assert {:safe, _} = MarkdownRenderer.render_markdown_safe(nil)
      assert {:safe, _} = MarkdownRenderer.render_markdown_safe("")
    end
  end
end
