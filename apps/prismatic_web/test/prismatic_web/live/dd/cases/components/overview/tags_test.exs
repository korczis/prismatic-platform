defmodule PrismaticWeb.DD.Cases.Components.Overview.TagsTest do
  @moduledoc """
  Render-only tests for the Phase 12 / M5M Task 1 component
  `Components.Overview.Tags`. Locks the empty-state and the
  populated branch, plus the section header.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.Tags

  describe "Tags — empty state" do
    test "renders empty-state message when tags list is empty" do
      html = render_component(&Tags.tags/1, tags: [])

      assert html =~ "No tags assigned"
      refute html =~ ~r/<span[^>]*>\s*[a-z]+\s*<\/span>/
    end
  end

  describe "Tags — populated state" do
    test "renders one badge per tag" do
      html = render_component(&Tags.tags/1, tags: ["urgent", "review", "pep"])

      assert html =~ "urgent"
      assert html =~ "review"
      assert html =~ "pep"
      refute html =~ "No tags assigned"
    end
  end

  describe "Tags — section header" do
    test "always renders the section header in both states" do
      for tags <- [[], ["one"]] do
        html = render_component(&Tags.tags/1, tags: tags)

        assert html =~ ~r/<h3[^>]*>\s*Tags\s*<\/h3>/
      end
    end
  end
end
