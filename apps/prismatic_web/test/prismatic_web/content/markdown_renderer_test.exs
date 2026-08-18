defmodule PrismaticWeb.Content.MarkdownRendererTest do
  @moduledoc """
  Coverage for the cached content markdown renderer after the
  earmark → mdex migration (process_markdown now goes through
  PrismaticWeb.Markdown with `render: [unsafe_: true]` preserved for the
  downstream sanitization pipeline).
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Content.MarkdownRenderer

  describe "render/2" do
    test "renders markdown into safe HTML with prose wrapper" do
      html =
        "# Anchor Title\n\nBody **bold** text"
        |> MarkdownRenderer.render()
        |> Phoenix.HTML.safe_to_string()

      assert html =~ "Anchor Title"
      assert html =~ "<strong>bold</strong>"
      assert html =~ "prose"
    end

    test "empty and nil input render to empty safe values" do
      assert MarkdownRenderer.render("") |> Phoenix.HTML.safe_to_string() == ""
      assert MarkdownRenderer.render(nil) |> Phoenix.HTML.safe_to_string() == ""
    end

    test "breaks option toggles hardbreak rendering" do
      soft = MarkdownRenderer.render("a\nb", breaks: false) |> Phoenix.HTML.safe_to_string()
      hard = MarkdownRenderer.render("a\nb", breaks: true) |> Phoenix.HTML.safe_to_string()

      refute soft =~ "<br"
      assert hard =~ "<br"
    end
  end

  describe "render_with_toc/2" do
    test "returns html and extracted headings" do
      {html, toc} = MarkdownRenderer.render_with_toc("## Section One\n\ntext")

      assert Phoenix.HTML.safe_to_string(html) =~ "Section One"
      assert is_list(toc)
    end
  end
end
