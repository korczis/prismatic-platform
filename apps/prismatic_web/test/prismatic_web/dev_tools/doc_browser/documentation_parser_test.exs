defmodule PrismaticWeb.DevTools.DocBrowser.DocumentationParserTest do
  @moduledoc """
  Regression coverage for markdown parsing in the documentation browser
  after the earmark → mdex migration (error tag renamed to `:markdown_error`).
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTools.DocBrowser.DocumentationParser

  describe "parse_markdown/1" do
    test "renders markdown to HTML" do
      assert {:ok, html} = DocumentationParser.parse_markdown("# Title\n\nSome *text*.")
      assert html =~ "<h1>"
      assert html =~ "<em>text</em>"
    end

    test "empty input yields empty HTML, not an error" do
      assert {:ok, html} = DocumentationParser.parse_markdown("")
      assert html == ""
    end

    test "raw script tags do not survive rendering" do
      assert {:ok, html} = DocumentationParser.parse_markdown("<script>alert(1)</script>")
      refute html =~ "<script>"
    end
  end
end
