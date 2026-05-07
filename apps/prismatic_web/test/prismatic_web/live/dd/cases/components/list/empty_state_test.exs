defmodule PrismaticWeb.DD.Cases.Components.List.EmptyStateTest do
  @moduledoc """
  Render-only tests for the Phase 12 / M5M Task 4 component
  `Components.List.EmptyState`. Locks down the headline,
  description, and the CTA link to /hub/dd/cases/new.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.List.EmptyState

  test "renders the No cases headline" do
    html = render_component(&EmptyState.cases_empty_state/1, %{})

    assert html =~ ~r/<h3[^>]*>\s*No cases\s*<\/h3>/
  end

  test "renders the descriptive paragraph" do
    html = render_component(&EmptyState.cases_empty_state/1, %{})

    assert html =~ "Create your first investigation case"
    assert html =~ "entities, relationships, and evidence"
  end

  test "renders the CTA link to /hub/dd/cases/new" do
    html = render_component(&EmptyState.cases_empty_state/1, %{})

    assert html =~ ~s(href="/hub/dd/cases/new")
    assert html =~ "Create First Case"
  end
end
