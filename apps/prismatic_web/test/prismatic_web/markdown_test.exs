defmodule PrismaticWeb.MarkdownTest do
  @moduledoc """
  Contract tests for the platform-wide MDEx wrapper introduced by the
  earmark → mdex migration. Locks the GFM defaults and the safe-by-default
  raw-HTML handling.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Markdown

  doctest PrismaticWeb.Markdown

  describe "to_html/2" do
    test "renders headings and emphasis" do
      assert {:ok, html} = Markdown.to_html("# Hello **world**")
      assert html =~ "<h1>"
      assert html =~ "<strong>world</strong>"
    end

    test "GFM tables render by default" do
      assert {:ok, html} = Markdown.to_html("| a | b |\n|---|---|\n| 1 | 2 |")
      assert html =~ "<table>"
      assert html =~ "<td>1</td>"
    end

    test "strikethrough and autolink extensions are on" do
      assert {:ok, html} = Markdown.to_html("~~gone~~ https://example.com")
      assert html =~ "<del>gone</del>"
      assert html =~ ~s(<a href="https://example.com")
    end

    test "raw HTML is escaped/omitted by default" do
      assert {:ok, html} = Markdown.to_html("<script>alert(1)</script>")
      refute html =~ "<script>"
    end

    test "footnotes render with backref section (Earmark parity)" do
      assert {:ok, html} = Markdown.to_html("note[^1]\n\n[^1]: the footnote")
      assert html =~ ~s(class="footnote-ref")
      assert html =~ "the footnote"
    end

    test "superscript and subscript render (Earmark sub_sup parity)" do
      assert {:ok, html} = Markdown.to_html("H~2~O and x^2^")
      assert html =~ "<sub>2</sub>"
      assert html =~ "<sup>2</sup>"
    end

    test "render overrides merge over defaults without dropping extensions" do
      assert {:ok, html} = Markdown.to_html("~~x~~ <b>raw</b>", render: [unsafe_: true])
      assert html =~ "<del>x</del>"
      assert html =~ "<b>raw</b>"
    end
  end

  describe "to_html_safe/2" do
    test "renders like to_html/2 on valid input" do
      assert Markdown.to_html_safe("# Hi") =~ "<h1>"
    end

    test "nil returns empty string instead of raising" do
      assert Markdown.to_html_safe(nil) == ""
    end

    test "HTML injection degrades safely for template render paths" do
      # The five DD case-detail fields and white_ops render this output via
      # raw/1 — inputs with hostile markup must come out inert.
      html = Markdown.to_html_safe("# T\n\n<script>alert(1)</script>")

      refute html =~ "<script>"
      assert html =~ "<h1>"
    end

    test "never raises on arbitrary binary input" do
      for input <- ["", "[", "~~~", "<x", String.duplicate("[^1]", 50)] do
        assert is_binary(Markdown.to_html_safe(input))
      end
    end
  end

  describe "to_html!/2" do
    test "returns a binary and trims the trailing newline" do
      html = Markdown.to_html!("plain")
      assert html == "<p>plain</p>"
    end

    test "code fences carry a language- class" do
      html = Markdown.to_html!("```elixir\n:ok\n```")
      assert html =~ "language-elixir"
    end
  end
end
