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
    test "<script> blocks (in raw HTML markdown) never reach the output" do
      # MDEx omits raw HTML by default (render: [unsafe_: false]); the
      # second-pass sanitizer stays as defence in depth.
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

    test "on*= attributes never reach the output" do
      # MDEx omits the raw HTML entirely, so the onclick handler (and the
      # sanitizer's data-blocked= rewrite) must not appear in the output.
      input = ~s|<a href="x" onclick="evil()">x</a>|
      out = MarkdownRenderer.render_markdown_safe(input) |> Phoenix.HTML.safe_to_string()
      refute out =~ ~r/\bonclick=/
    end

    test "sanitize_html/1 neutralises dangerous markup directly (defence in depth)" do
      # Exercises the second-pass sanitizer on raw HTML input, since MDEx's
      # safe default means render_markdown/1 output never contains it.
      dirty = ~s|<script>alert(1)</script><iframe src="e"></iframe><a onclick="evil()">x</a>|
      out = MarkdownRenderer.sanitize_html(dirty)

      refute out =~ "<script"
      refute out =~ "<iframe"
      refute out =~ ~r/\bonclick=/
      assert out =~ "data-blocked="
    end

    test "sanitize_html/1 neutralises javascript:/data: URIs in href and src" do
      dirty = ~s|<a href="javascript:evil()">x</a><img src="data:text/html,evil">|
      out = MarkdownRenderer.sanitize_html(dirty)

      refute out =~ ~r/href="javascript:/i
      refute out =~ ~r/src="data:/i
      assert out =~ "blocked:"
    end

    test "nil and empty input still return safe values" do
      assert {:safe, _} = MarkdownRenderer.render_markdown_safe(nil)
      assert {:safe, _} = MarkdownRenderer.render_markdown_safe("")
    end
  end
end
