defmodule PrismaticWeb.DD.Cases.Components.MarkdownTabTest do
  @moduledoc """
  Function-component coverage for the DD case markdown tab after the
  earmark → mdex migration.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DD.Cases.Components.MarkdownTab

  describe "markdown_tab/1" do
    test "renders markdown content with title and word count" do
      html =
        render_component(&MarkdownTab.markdown_tab/1,
          content: "# Readme\n\nHello **world**",
          title: "README",
          tab: "readme"
        )

      assert html =~ "README"
      assert html =~ "<strong>world</strong>"
      assert html =~ "4 words"
    end

    test "empty content renders the empty state" do
      html =
        render_component(&MarkdownTab.markdown_tab/1, content: "", title: "AGENTS", tab: "agents")

      assert html =~ "No content yet"
    end

    test "raw script tags in content do not reach the output" do
      html =
        render_component(&MarkdownTab.markdown_tab/1,
          content: "<script>alert(1)</script>",
          title: "README",
          tab: "readme"
        )

      refute html =~ "<script>alert"
    end
  end
end
